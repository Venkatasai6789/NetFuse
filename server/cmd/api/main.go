// Command api implements the NetFuse Control Plane HTTP server (ARCH §8.2, Prompt 17).
package main

import (
	"bytes"
	"context"
	"encoding/base64"
	"encoding/json"
	"errors"
	"log/slog"
	"net"
	"net/http"
	"os"
	"os/signal"
	"strconv"
	"strings"
	"syscall"
	"time"

	"github.com/netfuse/server/internal/metrics"
	"github.com/netfuse/server/internal/proto"
	"github.com/netfuse/server/internal/session"
	"github.com/netfuse/server/internal/store"
)

type apiError struct {
	Code       string            `json:"code"`
	Retryable  bool              `json:"retryable"`
	RetryAfter *int              `json:"retryAfterSec,omitempty"`
	Context    map[string]string `json:"context,omitempty"`
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeErr(w http.ResponseWriter, status int, e apiError) {
	writeJSON(w, status, map[string]any{"error": e})
}

type ServerInfo struct {
	ID          string `json:"id"`
	Name        string `json:"name"`
	Region      string `json:"region"`
	ProbeURL    string `json:"probeUrl"`
	UDPEndpoint string `json:"udpEndpoint"`
	TCPEndpoint string `json:"tcpEndpoint"`
	RTTHintMs   int    `json:"rttHintMs"`
	LoadPercent int    `json:"loadPercent"`
	Status      string `json:"status"`
}

type Config struct {
	ListenAddr      string
	DevMode         bool
	DefaultQuota    int64
	PublicHost      string
	TCPPort         string
	BonddControlURL string
}

type API struct {
	cfg        Config
	store      store.Store
	sessions   *session.Manager
	metrics    *metrics.Registry
	logger     *slog.Logger
	servers    []ServerInfo
	httpClient *http.Client
}

func NewAPI(cfg Config, st store.Store, mgr *session.Manager, reg *metrics.Registry, logger *slog.Logger) *API {
	host := cfg.PublicHost
	if host == "" {
		host = "127.0.0.1"
	}
	tcpPort := cfg.TCPPort
	if tcpPort == "" {
		tcpPort = "443"
	}
	if logger == nil {
		logger = slog.New(slog.NewJSONHandler(os.Stdout, nil))
	}
	return &API{
		cfg:        cfg,
		store:      st,
		sessions:   mgr,
		metrics:    reg,
		logger:     logger,
		httpClient: &http.Client{Timeout: 5 * time.Second},
		servers: []ServerInfo{
			{
				ID:          "in-maa-1",
				Name:        "Chennai",
				Region:      "India · South",
				ProbeURL:    "/healthz",
				UDPEndpoint: host + ":51820",
				TCPEndpoint: host + ":" + tcpPort,
				RTTHintMs:   18,
				LoadPercent: 24,
				Status:      "healthy",
			},
			{
				ID:          "in-bom-1",
				Name:        "Mumbai",
				Region:      "India · West",
				ProbeURL:    "/healthz",
				UDPEndpoint: host + ":51820",
				TCPEndpoint: host + ":" + tcpPort,
				RTTHintMs:   25,
				LoadPercent: 38,
				Status:      "healthy",
			},
			{
				ID:          "in-blr-1",
				Name:        "Bengaluru",
				Region:      "India · South",
				ProbeURL:    "/healthz",
				UDPEndpoint: host + ":51820",
				TCPEndpoint: host + ":" + tcpPort,
				RTTHintMs:   21,
				LoadPercent: 29,
				Status:      "healthy",
			},
			{
				ID:          "in-hyd-1",
				Name:        "Hyderabad",
				Region:      "India · South-Central",
				ProbeURL:    "/healthz",
				UDPEndpoint: host + ":51820",
				TCPEndpoint: host + ":" + tcpPort,
				RTTHintMs:   27,
				LoadPercent: 22,
				Status:      "healthy",
			},
			{
				ID:          "in-del-1",
				Name:        "New Delhi",
				Region:      "India · North",
				ProbeURL:    "/healthz",
				UDPEndpoint: host + ":51820",
				TCPEndpoint: host + ":" + tcpPort,
				RTTHintMs:   42,
				LoadPercent: 34,
				Status:      "healthy",
			},
			{
				ID:          "sg-sin-1",
				Name:        "Singapore",
				Region:      "Asia Pacific",
				ProbeURL:    "/healthz",
				UDPEndpoint: host + ":51820",
				TCPEndpoint: host + ":" + tcpPort,
				RTTHintMs:   49,
				LoadPercent: 19,
				Status:      "healthy",
			},
		},
	}
}

func (a *API) Handler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /healthz", a.handleHealthz)
	mux.Handle("GET /metrics", a.metrics)
	mux.HandleFunc("POST /v1/devices", a.handleRegisterDevice)
	mux.HandleFunc("POST /v1/auth/refresh", a.handleRefresh)
	mux.HandleFunc("GET /v1/servers", a.requireAuth(a.handleListServers))
	mux.HandleFunc("POST /v1/sessions", a.requireAuth(a.handleCreateSession))
	mux.HandleFunc("POST /v1/sessions/{id}/rekey", a.requireAuth(a.handleRekeySession))
	mux.HandleFunc("DELETE /v1/sessions/{id}", a.requireAuth(a.handleDeleteSession))
	mux.HandleFunc("GET /v1/config", a.requireAuth(a.handleConfig))
	mux.HandleFunc("POST /v1/telemetry", a.requireAuth(a.handleTelemetry))
	mux.HandleFunc("POST /v1/diagnostics", a.handleDiagnostics)
	if a.cfg.DevMode {
		mux.HandleFunc("GET /v1/bondd/stats", a.handleBonddStats)
	}

	return a.devErrorMiddleware(mux)
}

func (a *API) devErrorMiddleware(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if a.cfg.DevMode {
			if code := strings.TrimSpace(r.Header.Get("X-NF-Force-Error")); code != "" {
				status := http.StatusServiceUnavailable
				retryable := true
				ctx := map[string]string{}
				switch code {
				case "SRV-002":
					status = http.StatusUnauthorized
					retryable = false
				case "SRV-004":
					status = http.StatusTooManyRequests
					retryable = false
					ctx["quotaResetAt"] = "1st of next month"
				case "SEC-001":
					status = http.StatusBadRequest
					retryable = false
				case "GEN-000":
					status = http.StatusInternalServerError
					retryable = true
				}
				writeErr(w, status, apiError{Code: code, Retryable: retryable, Context: ctx})
				return
			}
		}
		next.ServeHTTP(w, r)
	})
}

type authedHandler func(http.ResponseWriter, *http.Request, store.Device)

func (a *API) requireAuth(fn authedHandler) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		raw := strings.TrimPrefix(r.Header.Get("Authorization"), "Bearer ")
		raw = strings.TrimSpace(raw)
		if raw == "" {
			a.metrics.AuthFailures.Add(1)
			writeErr(w, http.StatusUnauthorized, apiError{Code: "SRV-002", Retryable: false})
			return
		}
		dev, err := a.store.ValidateAccessToken(raw, time.Now().UTC())
		if err != nil {
			a.metrics.AuthFailures.Add(1)
			writeErr(w, http.StatusUnauthorized, apiError{Code: "SRV-002", Retryable: false})
			return
		}
		fn(w, r, dev)
	}
}

func (a *API) handleHealthz(w http.ResponseWriter, _ *http.Request) {
	draining := a.sessions.IsDraining()
	status := "ok"
	if draining {
		status = "draining"
	}
	writeJSON(w, http.StatusOK, map[string]any{"status": status, "draining": draining})
}

func (a *API) handleRegisterDevice(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Platform   string `json:"platform"`
		AppVersion string `json:"appVersion"`
	}
	_ = json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&req)
	dev, pair, err := a.store.RegisterDevice(req.Platform, req.AppVersion, a.cfg.DefaultQuota)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, apiError{Code: "GEN-000", Retryable: true})
		return
	}
	a.metrics.DevicesRegistered.Add(1)
	a.logger.Info("device_registered", "device_hash", store.HashID(dev.ID), "platform", dev.Platform)
	writeJSON(w, http.StatusCreated, map[string]any{
		"deviceId":     dev.ID,
		"accessToken":  pair.AccessToken,
		"refreshToken": pair.RefreshToken,
		"expiresInSec": int(time.Until(pair.ExpiresAt).Seconds()),
	})
}

func (a *API) handleRefresh(w http.ResponseWriter, r *http.Request) {
	var req struct {
		RefreshToken string `json:"refreshToken"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&req); err != nil || req.RefreshToken == "" {
		writeErr(w, http.StatusUnauthorized, apiError{Code: "SRV-002", Retryable: false})
		return
	}
	pair, err := a.store.RotateRefreshToken(req.RefreshToken, time.Now().UTC())
	if err != nil {
		a.metrics.AuthFailures.Add(1)
		writeErr(w, http.StatusUnauthorized, apiError{Code: "SRV-002", Retryable: false})
		return
	}
	a.logger.Info("token_refreshed", "device_hash", store.HashID(pair.DeviceID))
	writeJSON(w, http.StatusOK, map[string]any{
		"accessToken":  pair.AccessToken,
		"refreshToken": pair.RefreshToken,
		"expiresInSec": int(time.Until(pair.ExpiresAt).Seconds()),
	})
}

func (a *API) handleListServers(w http.ResponseWriter, _ *http.Request, _ store.Device) {
	writeJSON(w, http.StatusOK, map[string]any{"servers": a.servers})
}

func (a *API) handleCreateSession(w http.ResponseWriter, r *http.Request, dev store.Device) {
	resetAt, err := a.store.CheckQuota(dev.ID, time.Now().UTC())
	if errors.Is(err, store.ErrQuotaExceeded) {
		a.metrics.QuotaRejections.Add(1)
		writeErr(w, http.StatusTooManyRequests, apiError{
			Code:      "SRV-004",
			Retryable: false,
			Context:   map[string]string{"quotaResetAt": resetAt.Format("2 Jan")},
		})
		return
	}

	var req struct {
		ServerID        string `json:"serverId"`
		ClientPublicKey string `json:"clientPublicKey"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, apiError{Code: "SEC-001", Retryable: false})
		return
	}
	clientPub, err := base64.StdEncoding.DecodeString(req.ClientPublicKey)
	if err != nil || len(clientPub) != 32 {
		writeErr(w, http.StatusBadRequest, apiError{Code: "SEC-001", Retryable: false})
		return
	}
	if req.ServerID == "" || req.ServerID == "auto" {
		req.ServerID = a.servers[0].ID
	}

	srv := a.servers[0]
	for _, s := range a.servers {
		if s.ID == req.ServerID {
			srv = s
			break
		}
	}
	udpEndpoint := srv.UDPEndpoint
	tcpEndpoint := srv.TCPEndpoint
	if a.cfg.PublicHost == "" && r.Host != "" {
		reqHost := strings.Trim(r.Host, "[]")
		if h, _, splitErr := net.SplitHostPort(r.Host); splitErr == nil && h != "" {
			reqHost = strings.Trim(h, "[]")
		}
		tcpPort := a.cfg.TCPPort
		if tcpPort == "" {
			tcpPort = "443"
		}
		udpEndpoint = net.JoinHostPort(reqHost, "51820")
		tcpEndpoint = net.JoinHostPort(reqHost, tcpPort)
	}

	if ctrlURL := strings.TrimRight(a.cfg.BonddControlURL, "/"); ctrlURL != "" {
		payload, _ := json.Marshal(map[string]string{
			"deviceId":        dev.ID,
			"serverId":        req.ServerID,
			"clientPublicKey": req.ClientPublicKey,
		})
		ctrlReq, reqErr := http.NewRequestWithContext(r.Context(), http.MethodPost, ctrlURL+"/internal/sessions", bytes.NewReader(payload))
		if reqErr != nil {
			writeErr(w, http.StatusInternalServerError, apiError{Code: "GEN-000", Retryable: true})
			return
		}
		ctrlReq.Header.Set("Content-Type", "application/json")
		resp, doErr := a.httpClient.Do(ctrlReq)
		if doErr != nil {
			retryAfter := 3
			writeErr(w, http.StatusServiceUnavailable, apiError{Code: "SRV-002", Retryable: true, RetryAfter: &retryAfter})
			return
		}
		defer resp.Body.Close()
		var created struct {
			SessionID       string `json:"sessionId"`
			SessionIDUint64 uint64 `json:"sessionIdUint64"`
			ServerPublicKey string `json:"serverPublicKey"`
			InnerIP         string `json:"innerIp"`
			MTU             int    `json:"mtu"`
			ExpiresAt       string `json:"expiresAt"`
		}
		if resp.StatusCode != http.StatusCreated || json.NewDecoder(resp.Body).Decode(&created) != nil {
			retryAfter := 3
			writeErr(w, http.StatusServiceUnavailable, apiError{Code: "SRV-002", Retryable: true, RetryAfter: &retryAfter})
			return
		}
		a.logger.Info("session_created",
			"session_hash", store.HashID(created.SessionID),
			"device_hash", store.HashID(dev.ID),
			"server_id", srv.ID,
		)
		writeJSON(w, http.StatusCreated, map[string]any{
			"sessionId":       created.SessionID,
			"sessionIdUint64": created.SessionIDUint64,
			"serverPublicKey": created.ServerPublicKey,
			"innerIp":         created.InnerIP,
			"mtu":             created.MTU,
			"dns":             "10.8.0.1",
			"udpEndpoint":     udpEndpoint,
			"tcpEndpoint":     tcpEndpoint,
			"expiresAt":       created.ExpiresAt,
		})
		return
	}

	sess, serverPub, err := a.sessions.Create(dev.ID, req.ServerID, clientPub)
	if errors.Is(err, session.ErrDraining) {
		retryAfter := 10
		writeErr(w, http.StatusServiceUnavailable, apiError{Code: "SRV-003", Retryable: true, RetryAfter: &retryAfter})
		return
	}
	if errors.Is(err, proto.ErrInvalidPubKey) {
		writeErr(w, http.StatusBadRequest, apiError{Code: "SEC-001", Retryable: false})
		return
	}
	if err != nil {
		writeErr(w, http.StatusInternalServerError, apiError{Code: "GEN-000", Retryable: true})
		return
	}

	// Privacy rule: log ONLY hashed session/device IDs; never log keys or inner/outer IPs.
	a.logger.Info("session_created",
		"session_hash", store.HashID(sess.ID),
		"device_hash", store.HashID(dev.ID),
		"server_id", srv.ID,
	)

	writeJSON(w, http.StatusCreated, map[string]any{
		"sessionId":       sess.ID,
		"sessionIdUint64": sess.SessionID,
		"serverPublicKey": base64.StdEncoding.EncodeToString(serverPub),
		"innerIp":         sess.InnerIP.String(),
		"mtu":             sess.MTU,
		"dns":             "10.8.0.1",
		"udpEndpoint":     udpEndpoint,
		"tcpEndpoint":     tcpEndpoint,
		"expiresAt":       sess.ExpiresAt.Format(time.RFC3339),
	})
}

func (a *API) handleRekeySession(w http.ResponseWriter, r *http.Request, dev store.Device) {
	id := r.PathValue("id")
	var req struct {
		ClientPublicKey string `json:"clientPublicKey"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, apiError{Code: "SEC-001", Retryable: false})
		return
	}
	clientPub, err := base64.StdEncoding.DecodeString(req.ClientPublicKey)
	if err != nil || len(clientPub) != 32 {
		writeErr(w, http.StatusBadRequest, apiError{Code: "SEC-001", Retryable: false})
		return
	}
	if ctrlURL := strings.TrimRight(a.cfg.BonddControlURL, "/"); ctrlURL != "" {
		payload, _ := json.Marshal(map[string]string{"clientPublicKey": req.ClientPublicKey})
		ctrlReq, reqErr := http.NewRequestWithContext(r.Context(), http.MethodPost, ctrlURL+"/internal/sessions/"+id+"/rekey", bytes.NewReader(payload))
		if reqErr != nil {
			writeErr(w, http.StatusInternalServerError, apiError{Code: "GEN-000", Retryable: true})
			return
		}
		ctrlReq.Header.Set("Content-Type", "application/json")
		resp, doErr := a.httpClient.Do(ctrlReq)
		if doErr != nil {
			writeErr(w, http.StatusServiceUnavailable, apiError{Code: "SRV-002", Retryable: true})
			return
		}
		defer resp.Body.Close()
		var rekeyed map[string]any
		if resp.StatusCode == http.StatusNotFound {
			writeErr(w, http.StatusNotFound, apiError{Code: "SRV-001", Retryable: true})
			return
		}
		if resp.StatusCode != http.StatusOK || json.NewDecoder(resp.Body).Decode(&rekeyed) != nil {
			writeErr(w, http.StatusBadRequest, apiError{Code: "SEC-001", Retryable: false})
			return
		}
		writeJSON(w, http.StatusOK, rekeyed)
		return
	}
	epoch, serverPub, err := a.sessions.Rekey(id, clientPub)
	if errors.Is(err, session.ErrSessionNotFound) {
		writeErr(w, http.StatusNotFound, apiError{Code: "SRV-001", Retryable: true})
		return
	}
	if err != nil {
		writeErr(w, http.StatusBadRequest, apiError{Code: "SEC-001", Retryable: false})
		return
	}
	a.logger.Info("session_rekeyed",
		"session_hash", store.HashID(id),
		"device_hash", store.HashID(dev.ID),
		"epoch", epoch,
	)
	writeJSON(w, http.StatusOK, map[string]any{
		"sessionId":       id,
		"epoch":           epoch,
		"serverPublicKey": base64.StdEncoding.EncodeToString(serverPub),
		"gracePeriodSec":  30,
	})
}

func (a *API) handleDeleteSession(w http.ResponseWriter, r *http.Request, dev store.Device) {
	id := r.PathValue("id")
	if ctrlURL := strings.TrimRight(a.cfg.BonddControlURL, "/"); ctrlURL != "" {
		ctrlReq, err := http.NewRequestWithContext(r.Context(), http.MethodDelete, ctrlURL+"/internal/sessions/"+id, nil)
		if err == nil {
			if resp, doErr := a.httpClient.Do(ctrlReq); doErr == nil {
				_ = resp.Body.Close()
			}
		}
	}
	a.sessions.Delete(id)
	a.logger.Info("session_deleted",
		"session_hash", store.HashID(id),
		"device_hash", store.HashID(dev.ID),
	)
	w.WriteHeader(http.StatusNoContent)
}

func (a *API) handleConfig(w http.ResponseWriter, _ *http.Request, _ store.Device) {
	writeJSON(w, http.StatusOK, map[string]any{
		"schedulerVersion": "v2_ecf",
		"rekeyMinutes":     60,
		"rekeyBytes":       10 * 1024 * 1024 * 1024,
		"probeIntervalMs":  300,
		"reorderCapMs":     280,
	})
}

func (a *API) handleTelemetry(w http.ResponseWriter, r *http.Request, _ store.Device) {
	var req struct {
		SupportCode string            `json:"supportCode"`
		EventType   string            `json:"eventType"`
		AppVersion  string            `json:"appVersion"`
		Metrics     map[string]string `json:"metrics"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 8192)).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, apiError{Code: "GEN-000", Retryable: false})
		return
	}
	_ = a.store.RecordTelemetry(store.TelemetryRecord{
		SupportCode: req.SupportCode,
		EventType:   req.EventType,
		AppVersion:  req.AppVersion,
		Metrics:     req.Metrics,
		ReceivedAt:  time.Now().UTC(),
	})
	w.WriteHeader(http.StatusAccepted)
}

func (a *API) handleDiagnostics(w http.ResponseWriter, r *http.Request) {
	var payload map[string]any
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 512*1024)).Decode(&payload); err != nil {
		writeErr(w, http.StatusBadRequest, apiError{Code: "GEN-000", Retryable: false})
		return
	}
	a.logger.Info("diagnostics_received",
		"event_type", payload["eventType"],
		"support_code", payload["supportCode"],
		"device", payload["device"],
		"app_errors", payload["appErrors"],
	)
	writeJSON(w, http.StatusAccepted, map[string]any{"accepted": true})
}

func (a *API) handleBonddStats(w http.ResponseWriter, r *http.Request) {
	if ctrlURL := strings.TrimRight(a.cfg.BonddControlURL, "/"); ctrlURL != "" {
		req, err := http.NewRequestWithContext(r.Context(), http.MethodGet, ctrlURL+"/internal/stats", nil)
		if err != nil {
			writeErr(w, http.StatusInternalServerError, apiError{Code: "GEN-000", Retryable: true})
			return
		}
		resp, err := a.httpClient.Do(req)
		if err != nil {
			writeErr(w, http.StatusServiceUnavailable, apiError{Code: "SRV-002", Retryable: true})
			return
		}
		defer resp.Body.Close()
		var body map[string]any
		if json.NewDecoder(resp.Body).Decode(&body) != nil {
			writeErr(w, http.StatusBadGateway, apiError{Code: "SRV-002", Retryable: true})
			return
		}
		writeJSON(w, http.StatusOK, body)
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"sessions": a.sessions.StatsSnapshot(time.Now())})
}

func main() {
	addr := os.Getenv("NF_API_ADDR")
	if addr == "" {
		addr = ":8080"
	}
	devMode := os.Getenv("NF_DEV") == "1"
	var quotaBytes int64
	if qStr := os.Getenv("NF_QUOTA_MB"); qStr != "" {
		if mb, err := strconv.ParseInt(qStr, 10, 64); err == nil && mb > 0 {
			quotaBytes = mb * 1024 * 1024
		}
	}

	logger := slog.New(slog.NewJSONHandler(os.Stdout, nil))
	reg := &metrics.Registry{}
	st := store.NewMemoryStore(15 * time.Minute)
	mgr := session.NewManager(reg, nil)
	api := NewAPI(Config{
		ListenAddr:      addr,
		DevMode:         devMode,
		DefaultQuota:    quotaBytes,
		PublicHost:      os.Getenv("NF_PUBLIC_HOST"),
		TCPPort:         os.Getenv("NF_TCP_PORT"),
		BonddControlURL: os.Getenv("NF_BONDD_CONTROL_URL"),
	}, st, mgr, reg, logger)

	srv := &http.Server{
		Addr:              addr,
		Handler:           api.Handler(),
		ReadHeaderTimeout: 5 * time.Second,
	}

	go func() {
		sigCh := make(chan os.Signal, 1)
		signal.Notify(sigCh, syscall.SIGINT, syscall.SIGTERM)
		<-sigCh
		logger.Info("draining_api_server")
		mgr.SetDraining(true)
		ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		_ = srv.Shutdown(ctx)
	}()

	logger.Info("netfuse_api_started", "addr", addr, "dev_mode", devMode)
	if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
		logger.Error("api_server_failed", "err", err.Error())
		os.Exit(1)
	}
}
