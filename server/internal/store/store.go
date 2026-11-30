// Package store defines the persistence seam (ARCH §5) for devices, tokens,
// quotas, and telemetry counters. MemoryStore is the zero-CGO reference store;
// SQLite / PostgreSQL implementations satisfy the identical Store interface.
package store

import (
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"errors"
	"sync"
	"time"
)

var (
	ErrUnauthorized  = errors.New("unauthorized token")
	ErrTokenRevoked  = errors.New("refresh token revoked or rotated")
	ErrQuotaExceeded = errors.New("plan quota exceeded")
)

type Device struct {
	ID            string
	CreatedAt     time.Time
	Platform      string
	AppVersion    string
	BytesUsed     int64
	QuotaBytes    int64
	QuotaResetAt  time.Time
	Revoked       bool
}

type TokenPair struct {
	DeviceID     string
	AccessToken  string
	RefreshToken string
	ExpiresAt    time.Time
}

type TelemetryRecord struct {
	SupportCode string
	EventType   string
	AppVersion  string
	Metrics     map[string]string
	ReceivedAt  time.Time
}

// Store is the persistence contract behind cmd/api.
type Store interface {
	RegisterDevice(platform, appVersion string, defaultQuotaBytes int64) (Device, TokenPair, error)
	ValidateAccessToken(token string, now time.Time) (Device, error)
	RotateRefreshToken(refreshToken string, now time.Time) (TokenPair, error)
	RevokeDevice(deviceID string) error
	CheckQuota(deviceID string, now time.Time) (resetAt time.Time, err error)
	AddUsageBytes(deviceID string, bytes int64) error
	RecordTelemetry(rec TelemetryRecord) error
}

// HashID returns a short 12-hex-char SHA-256 prefix safe for structured server logs.
func HashID(raw string) string {
	sum := sha256.Sum256([]byte(raw))
	return hex.EncodeToString(sum[:6])
}

func randomToken(n int) (string, error) {
	b := make([]byte, n)
	if _, err := rand.Read(b); err != nil {
		return "", err
	}
	return base64.RawURLEncoding.EncodeToString(b), nil
}

type accessEntry struct {
	deviceID  string
	expiresAt time.Time
}

type refreshEntry struct {
	deviceID string
	used     bool
	revoked  bool
}

type MemoryStore struct {
	mu          sync.RWMutex
	accessTTL   time.Duration
	devices     map[string]*Device
	access      map[string]accessEntry
	refresh     map[string]*refreshEntry
	telemetry   []TelemetryRecord
}

func NewMemoryStore(accessTTL time.Duration) *MemoryStore {
	if accessTTL <= 0 {
		accessTTL = 15 * time.Minute
	}
	return &MemoryStore{
		accessTTL: accessTTL,
		devices:   make(map[string]*Device),
		access:    make(map[string]accessEntry),
		refresh:   make(map[string]*refreshEntry),
	}
}

func (s *MemoryStore) RegisterDevice(platform, appVersion string, defaultQuotaBytes int64) (Device, TokenPair, error) {
	id, err := randomToken(16)
	if err != nil {
		return Device{}, TokenPair{}, err
	}
	at, err := randomToken(32)
	if err != nil {
		return Device{}, TokenPair{}, err
	}
	rt, err := randomToken(32)
	if err != nil {
		return Device{}, TokenPair{}, err
	}

	now := time.Now().UTC()
	nextMonth := time.Date(now.Year(), now.Month()+1, 1, 0, 0, 0, 0, time.UTC)
	dev := &Device{
		ID:           "dev_" + id,
		CreatedAt:    now,
		Platform:     platform,
		AppVersion:   appVersion,
		QuotaBytes:   defaultQuotaBytes,
		QuotaResetAt: nextMonth,
	}
	exp := now.Add(s.accessTTL)

	s.mu.Lock()
	s.devices[dev.ID] = dev
	s.access[at] = accessEntry{deviceID: dev.ID, expiresAt: exp}
	s.refresh[rt] = &refreshEntry{deviceID: dev.ID}
	s.mu.Unlock()

	return *dev, TokenPair{
		DeviceID:     dev.ID,
		AccessToken:  at,
		RefreshToken: rt,
		ExpiresAt:    exp,
	}, nil
}

func (s *MemoryStore) ValidateAccessToken(token string, now time.Time) (Device, error) {
	s.mu.RLock()
	defer s.mu.RUnlock()
	entry, ok := s.access[token]
	if !ok || !now.Before(entry.expiresAt) {
		return Device{}, ErrUnauthorized
	}
	dev, ok := s.devices[entry.deviceID]
	if !ok || dev.Revoked {
		return Device{}, ErrUnauthorized
	}
	return *dev, nil
}

func (s *MemoryStore) RotateRefreshToken(refreshToken string, now time.Time) (TokenPair, error) {
	at, err := randomToken(32)
	if err != nil {
		return TokenPair{}, err
	}
	rt, err := randomToken(32)
	if err != nil {
		return TokenPair{}, err
	}

	s.mu.Lock()
	defer s.mu.Unlock()
	entry, ok := s.refresh[refreshToken]
	if !ok || entry.revoked || entry.used {
		return TokenPair{}, ErrTokenRevoked
	}
	dev, ok := s.devices[entry.deviceID]
	if !ok || dev.Revoked {
		return TokenPair{}, ErrTokenRevoked
	}
	entry.used = true
	exp := now.Add(s.accessTTL)
	s.access[at] = accessEntry{deviceID: dev.ID, expiresAt: exp}
	s.refresh[rt] = &refreshEntry{deviceID: dev.ID}
	return TokenPair{
		DeviceID:     dev.ID,
		AccessToken:  at,
		RefreshToken: rt,
		ExpiresAt:    exp,
	}, nil
}

func (s *MemoryStore) RevokeDevice(deviceID string) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	if dev, ok := s.devices[deviceID]; ok {
		dev.Revoked = true
	}
	for _, r := range s.refresh {
		if r.deviceID == deviceID {
			r.revoked = true
		}
	}
	for k, a := range s.access {
		if a.deviceID == deviceID {
			delete(s.access, k)
		}
	}
	return nil
}

func (s *MemoryStore) CheckQuota(deviceID string, _ time.Time) (time.Time, error) {
	s.mu.RLock()
	defer s.mu.RUnlock()
	dev, ok := s.devices[deviceID]
	if !ok || dev.Revoked {
		return time.Time{}, ErrUnauthorized
	}
	if dev.QuotaBytes > 0 && dev.BytesUsed >= dev.QuotaBytes {
		return dev.QuotaResetAt, ErrQuotaExceeded
	}
	return dev.QuotaResetAt, nil
}

func (s *MemoryStore) AddUsageBytes(deviceID string, bytes int64) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	if dev, ok := s.devices[deviceID]; ok {
		dev.BytesUsed += bytes
	}
	return nil
}

func (s *MemoryStore) RecordTelemetry(rec TelemetryRecord) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	if len(s.telemetry) >= 1000 {
		s.telemetry = s.telemetry[1:]
	}
	s.telemetry = append(s.telemetry, rec)
	return nil
}
