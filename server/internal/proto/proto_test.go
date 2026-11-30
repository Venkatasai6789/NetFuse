package proto

import (
	"bytes"
	"crypto/ecdh"
	"encoding/hex"
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
)

type vectorFile struct {
	KeyAgreement struct {
		ClientPrivateKey     string `json:"client_private_key"`
		ClientPublicKey      string `json:"client_public_key"`
		ServerPrivateKey     string `json:"server_private_key"`
		ServerPublicKey      string `json:"server_public_key"`
		ExpectedSharedSecret string `json:"expected_shared_secret"`
		ExpectedC2SKey       string `json:"expected_c2s_key"`
		ExpectedS2CKey       string `json:"expected_s2c_key"`
	} `json:"key_agreement"`
	Packets []struct {
		Name           string `json:"name"`
		Key            string `json:"key"`
		Type           byte   `json:"type"`
		PathID         byte   `json:"path_id"`
		Reserved       byte   `json:"reserved"`
		SessionID      uint64 `json:"session_id"`
		PacketNumber   uint64 `json:"packet_number"`
		Plaintext      string `json:"plaintext"`
		ExpectedHeader string `json:"expected_header"`
		ExpectedFrame  string `json:"expected_frame"`
	} `json:"packets"`
}

func mustHex(t *testing.T, s string) []byte {
	t.Helper()
	b, err := hex.DecodeString(s)
	if err != nil {
		t.Fatalf("bad hex %q: %v", s, err)
	}
	return b
}

func TestSharedProtocolVectors(t *testing.T) {
	raw, err := os.ReadFile(filepath.Join("..", "..", "..", "proto", "vectors.json"))
	if err != nil {
		t.Fatalf("read vectors.json: %v", err)
	}
	var vf vectorFile
	if err := json.Unmarshal(raw, &vf); err != nil {
		t.Fatalf("unmarshal vectors.json: %v", err)
	}

	serverPriv, err := ecdh.X25519().NewPrivateKey(mustHex(t, vf.KeyAgreement.ServerPrivateKey))
	if err != nil {
		t.Fatalf("parse server priv: %v", err)
	}
	keys, err := DeriveServerSessionKeys(serverPriv, mustHex(t, vf.KeyAgreement.ClientPublicKey))
	if err != nil {
		t.Fatalf("DeriveServerSessionKeys: %v", err)
	}
	if !bytes.Equal(keys.ClientToServer[:], mustHex(t, vf.KeyAgreement.ExpectedC2SKey)) {
		t.Fatalf("c2s key mismatch")
	}
	if !bytes.Equal(keys.ServerToClient[:], mustHex(t, vf.KeyAgreement.ExpectedS2CKey)) {
		t.Fatalf("s2c key mismatch")
	}

	// Malformed public key rejected with ErrInvalidPubKey (-> SEC-001)
	if _, err := DeriveServerSessionKeys(serverPriv, []byte("short")); err == nil {
		t.Fatalf("expected error on malformed client public key")
	}

	for _, p := range vf.Packets {
		key := mustHex(t, p.Key)
		pt := mustHex(t, p.Plaintext)
		expHdr := mustHex(t, p.ExpectedHeader)
		expFrame := mustHex(t, p.ExpectedFrame)

		h := Header{
			Version:      Version,
			Type:         p.Type,
			PathID:       p.PathID,
			Reserved:     p.Reserved,
			SessionID:    p.SessionID,
			PacketNumber: p.PacketNumber,
		}
		gotHdr := EncodeHeader(h)
		if !bytes.Equal(gotHdr[:], expHdr) {
			t.Fatalf("%s: header mismatch", p.Name)
		}
		sealed, err := Seal(key, h, pt)
		if err != nil {
			t.Fatalf("%s: seal failed: %v", p.Name, err)
		}
		if !bytes.Equal(sealed, expFrame) {
			t.Fatalf("%s: sealed frame mismatch", p.Name)
		}
		gotH, gotPt, err := Open(key, sealed)
		if err != nil {
			t.Fatalf("%s: open failed: %v", p.Name, err)
		}
		if gotH != h || !bytes.Equal(gotPt, pt) {
			t.Fatalf("%s: decoded content mismatch", p.Name)
		}
	}
}

func TestTamperAndReplay(t *testing.T) {
	key := make([]byte, KeyLen)
	for i := range key {
		key[i] = byte(i*3 + 1)
	}
	h := Header{Version: Version, Type: TypeData, PathID: 1, SessionID: 42, PacketNumber: 7}
	frame, err := Seal(key, h, []byte("hello netfuse"))
	if err != nil {
		t.Fatalf("seal: %v", err)
	}
	for i := range frame {
		tampered := append([]byte(nil), frame...)
		tampered[i] ^= 0x01
		if _, _, err := Open(key, tampered); err == nil {
			t.Fatalf("tampered byte %d was accepted", i)
		}
	}

	var rw ReplayWindow
	if !rw.Seen(0) || rw.Seen(1) {
		t.Fatalf("unexpected initial replay window state")
	}
	rw.Mark(1)
	if !rw.Seen(1) {
		t.Fatalf("duplicate packet 1 not detected")
	}
	rw.Mark(100)
	if !rw.Seen(36) || rw.Seen(37) {
		t.Fatalf("window boundary mismatch")
	}

	mp := NewReplayWindow(4096)
	mp.Mark(2000)
	if mp.Seen(1500) {
		t.Fatalf("multipath delayed packet inside 4096 window was falsely rejected")
	}
	mp.Mark(1500)
	if !mp.Seen(1500) {
		t.Fatalf("multipath duplicate packet was not rejected")
	}
	mp.Mark(6000)
	if !mp.Seen(1904) || mp.Seen(1905) {
		t.Fatalf("4096-window boundary mismatch")
	}
}

func FuzzParseAndOpen(f *testing.F) {
	key := make([]byte, KeyLen)
	h := Header{Version: Version, Type: TypeData, PathID: 1, SessionID: 1, PacketNumber: 1}
	valid, _ := Seal(key, h, []byte("seed"))
	f.Add(valid)
	f.Add([]byte{})
	f.Add([]byte{1, 1, 0, 0})
	f.Fuzz(func(t *testing.T, data []byte) {
		_, _ = ParseHeader(data)
		_, _, _ = Open(key, data)
	})
}
