package main

import (
	"encoding/base64"
	"encoding/json"
	"log/slog"
	"net/http"
	"strings"
	"time"

	"github.com/netfuse/server/internal/session"
)

func writeControlJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

// NewInternalControlMux exposes an internal-only Docker-network HTTP API
// so cmd/api can create, rekey, and delete sessions directly inside bondd's Manager.
func NewInternalControlMux(mgr *session.Manager, logger *slog.Logger) http.Handler {
	mux := http.NewServeMux()

	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, _ *http.Request) {
		writeControlJSON(w, http.StatusOK, map[string]any{
			"status":   "ok",
			"draining": mgr.IsDraining(),
		})
	})

	mux.HandleFunc("GET /internal/stats", func(w http.ResponseWriter, _ *http.Request) {
		writeControlJSON(w, http.StatusOK, map[string]any{
			"sessions": mgr.StatsSnapshot(time.Now()),
		})
	})

	mux.HandleFunc("POST /internal/sessions", func(w http.ResponseWriter, r *http.Request) {
		var req struct {
			DeviceID        string `json:"deviceId"`
			ServerID        string `json:"serverId"`
			ClientPublicKey string `json:"clientPublicKey"`
		}
		if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&req); err != nil {
			writeControlJSON(w, http.StatusBadRequest, map[string]any{"code": "SEC-001", "error": "invalid_json"})
			return
		}
		clientPub, err := base64.StdEncoding.DecodeString(req.ClientPublicKey)
		if err != nil || len(clientPub) != 32 {
			writeControlJSON(w, http.StatusBadRequest, map[string]any{"code": "SEC-001", "error": "invalid_public_key"})
			return
		}
		sess, serverPub, err := mgr.Create(req.DeviceID, req.ServerID, clientPub)
		if err != nil {
			status := http.StatusServiceUnavailable
			if strings.Contains(err.Error(), "draining") {
				status = http.StatusServiceUnavailable
			}
			writeControlJSON(w, status, map[string]any{"code": "SRV-002", "error": err.Error()})
			return
		}
		logger.Info("bondd_session_synced_create",
			"session_id", sess.ID,
			"session_num", sess.SessionID,
			"inner_ip", sess.InnerIP.String(),
			"server_id", req.ServerID,
		)
		writeControlJSON(w, http.StatusCreated, map[string]any{
			"sessionId":       sess.ID,
			"sessionIdUint64": sess.SessionID,
			"serverPublicKey": base64.StdEncoding.EncodeToString(serverPub),
			"innerIp":         sess.InnerIP.String(),
			"mtu":             sess.MTU,
			"expiresAt":       sess.ExpiresAt.Format(time.RFC3339),
		})
	})

	mux.HandleFunc("POST /internal/sessions/{id}/rekey", func(w http.ResponseWriter, r *http.Request) {
		id := r.PathValue("id")
		var req struct {
			ClientPublicKey string `json:"clientPublicKey"`
		}
		if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&req); err != nil {
			writeControlJSON(w, http.StatusBadRequest, map[string]any{"code": "SEC-001", "error": "invalid_json"})
			return
		}
		clientPub, err := base64.StdEncoding.DecodeString(req.ClientPublicKey)
		if err != nil || len(clientPub) != 32 {
			writeControlJSON(w, http.StatusBadRequest, map[string]any{"code": "SEC-001", "error": "invalid_public_key"})
			return
		}
		epoch, serverPub, err := mgr.Rekey(id, clientPub)
		if err != nil {
			status := http.StatusConflict
			if strings.Contains(err.Error(), "not found") {
				status = http.StatusNotFound
			}
			writeControlJSON(w, status, map[string]any{"code": "SRV-001", "error": err.Error()})
			return
		}
		logger.Info("bondd_session_synced_rekey", "session_id", id, "epoch", epoch)
		writeControlJSON(w, http.StatusOK, map[string]any{
			"sessionId":       id,
			"epoch":           epoch,
			"serverPublicKey": base64.StdEncoding.EncodeToString(serverPub),
			"gracePeriodSec":  30,
		})
	})

	mux.HandleFunc("DELETE /internal/sessions/{id}", func(w http.ResponseWriter, r *http.Request) {
		id := r.PathValue("id")
		mgr.Delete(id)
		logger.Info("bondd_session_synced_delete", "session_id", id)
		w.WriteHeader(http.StatusNoContent)
	})

	return mux
}
