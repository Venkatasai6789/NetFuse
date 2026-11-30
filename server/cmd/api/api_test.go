package main

import (
	"bytes"
	"crypto/ecdh"
	"crypto/rand"
	"encoding/base64"
	"encoding/json"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/netfuse/server/internal/metrics"
	"github.com/netfuse/server/internal/proto"
	"github.com/netfuse/server/internal/session"
	"github.com/netfuse/server/internal/store"
)

func newTestAPI(devMode bool, quotaBytes int64) (*API, *store.MemoryStore, *session.Manager, *bytes.Buffer) {
	var logBuf bytes.Buffer
	logger := slog.New(slog.NewJSONHandler(&logBuf, nil))
	reg := &metrics.Registry{}
	st := store.NewMemoryStore(15 * time.Minute)
	mgr := session.NewManager(reg, nil)
	api := NewAPI(Config{DevMode: devMode, DefaultQuota: quotaBytes}, st, mgr, reg, logger)
	return api, st, mgr, &logBuf
}

func TestControlPlaneLifecycleKeyAgreementAndPrivacyLogs(t *testing.T) {
	api, st, mgr, logBuf := newTestAPI(true, 1024*1024)
	ts := httptest.NewServer(api.Handler())
	defer ts.Close()

	// 1. Register device (D1)
	resp, err := http.Post(ts.URL+"/v1/devices", "application/json", strings.NewReader(`{"platform":"android","appVersion":"0.1.0"}`))
	if err != nil || resp.StatusCode != http.StatusCreated {
		t.Fatalf("register failed: status=%v err=%v", resp.StatusCode, err)
	}
	var regBody struct {
		DeviceID     string `json:"deviceId"`
		AccessToken  string `json:"accessToken"`
		RefreshToken string `json:"refreshToken"`
	}
	_ = json.NewDecoder(resp.Body).Decode(&regBody)
	resp.Body.Close()

	// 2. Refresh token rotation & replay rejection (-> SRV-002)
	r1, _ := http.Post(ts.URL+"/v1/auth/refresh", "application/json", strings.NewReader(`{"refreshToken":"`+regBody.RefreshToken+`"}`))
	if r1.StatusCode != http.StatusOK {
		t.Fatalf("first refresh expected 200, got %d", r1.StatusCode)
	}
	var refBody struct {
		AccessToken  string `json:"accessToken"`
		RefreshToken string `json:"refreshToken"`
	}
	_ = json.NewDecoder(r1.Body).Decode(&refBody)
	r1.Body.Close()

	// Reusing old refresh token must fail with SRV-002
	r2, _ := http.Post(ts.URL+"/v1/auth/refresh", "application/json", strings.NewReader(`{"refreshToken":"`+regBody.RefreshToken+`"}`))
	if r2.StatusCode != http.StatusUnauthorized {
		t.Fatalf("replayed refresh expected 401, got %d", r2.StatusCode)
	}
	r2.Body.Close()

	// 3. Create session with X25519 key agreement and verify identical client/server keys
	clientPriv, _ := ecdh.X25519().GenerateKey(rand.Reader)
	clientPubB64 := base64.StdEncoding.EncodeToString(clientPriv.PublicKey().Bytes())

	req, _ := http.NewRequest("POST", ts.URL+"/v1/sessions", strings.NewReader(`{"serverId":"in-maa-1","clientPublicKey":"`+clientPubB64+`"}`))
	req.Header.Set("Authorization", "Bearer "+refBody.AccessToken)
	sResp, err := http.DefaultClient.Do(req)
	if err != nil || sResp.StatusCode != http.StatusCreated {
		t.Fatalf("create session failed: status=%v err=%v", sResp.StatusCode, err)
	}
	var sessResp struct {
		SessionID       string `json:"sessionId"`
		SessionIDUint64 uint64 `json:"sessionIdUint64"`
		ServerPublicKey string `json:"serverPublicKey"`
		MTU             int    `json:"mtu"`
	}
	_ = json.NewDecoder(sResp.Body).Decode(&sessResp)
	sResp.Body.Close()

	serverPubBytes, _ := base64.StdEncoding.DecodeString(sessResp.ServerPublicKey)
	serverPubObj, _ := ecdh.X25519().NewPublicKey(serverPubBytes)
	clientShared, _ := clientPriv.ECDH(serverPubObj)
	clientKeys, err := proto.DeriveFromSharedSecret(clientShared, clientPriv.PublicKey().Bytes(), serverPubBytes)
	if err != nil {
		t.Fatalf("client derive: %v", err)
	}
	liveSess := mgr.LookupByNum(sessResp.SessionIDUint64)
	if liveSess == nil || liveSess.CurrentKeys != clientKeys {
		t.Fatalf("client and server derived different session keys!")
	}

	// 4. Malformed public key returns SEC-001
	badReq, _ := http.NewRequest("POST", ts.URL+"/v1/sessions", strings.NewReader(`{"serverId":"in-maa-1","clientPublicKey":"bm90LTMyLWJ5dGVz"}`))
	badReq.Header.Set("Authorization", "Bearer "+refBody.AccessToken)
	badResp, _ := http.DefaultClient.Do(badReq)
	var errEnv struct{ Error apiError `json:"error"` }
	_ = json.NewDecoder(badResp.Body).Decode(&errEnv)
	badResp.Body.Close()
	if badResp.StatusCode != http.StatusBadRequest || errEnv.Error.Code != "SEC-001" {
		t.Fatalf("expected 400 SEC-001, got %d %s", badResp.StatusCode, errEnv.Error.Code)
	}

	// 5. Quota exceeded returns SRV-004 with quotaResetAt context
	_ = st.AddUsageBytes(regBody.DeviceID, 2*1024*1024)
	qReq, _ := http.NewRequest("POST", ts.URL+"/v1/sessions", strings.NewReader(`{"serverId":"in-maa-1","clientPublicKey":"`+clientPubB64+`"}`))
	qReq.Header.Set("Authorization", "Bearer "+refBody.AccessToken)
	qResp, _ := http.DefaultClient.Do(qReq)
	var qEnv struct{ Error apiError `json:"error"` }
	_ = json.NewDecoder(qResp.Body).Decode(&qEnv)
	qResp.Body.Close()
	if qResp.StatusCode != http.StatusTooManyRequests || qEnv.Error.Code != "SRV-004" || qEnv.Error.Context["quotaResetAt"] == "" {
		t.Fatalf("expected 429 SRV-004 with quotaResetAt, got %d %+v", qResp.StatusCode, qEnv.Error)
	}

	// 6. NF_DEV=1 X-NF-Force-Error injects every server code cleanly
	for _, code := range []string{"SRV-001", "SRV-002", "SRV-003", "SRV-004", "SEC-001", "GEN-000"} {
		fReq, _ := http.NewRequest("GET", ts.URL+"/v1/servers", nil)
		fReq.Header.Set("X-NF-Force-Error", code)
		fResp, _ := http.DefaultClient.Do(fReq)
		var fEnv struct{ Error apiError `json:"error"` }
		_ = json.NewDecoder(fResp.Body).Decode(&fEnv)
		fResp.Body.Close()
		if fEnv.Error.Code != code {
			t.Fatalf("expected forced %s, got %s", code, fEnv.Error.Code)
		}
	}

	// 7. Privacy log assertion: ZERO raw tokens, keys, or raw session IDs in server logs!
	logs := logBuf.String()
	for _, secret := range []string{regBody.AccessToken, regBody.RefreshToken, refBody.AccessToken, clientPubB64, sessResp.ServerPublicKey, sessResp.SessionID} {
		if strings.Contains(logs, secret) {
			t.Fatalf("PRIVACY VIOLATION: secret %q leaked into server logs!", secret)
		}
	}
}
