// Package proto implements NetFuse Wire Protocol v1 framing, X25519+HKDF-SHA256
// directional key derivation, ChaCha20-Poly1305 AEAD, and 64-packet anti-replay.
// Matches proto/PROTOCOL.md and Kotlin ProtocolCodec byte-for-byte.
package proto

import (
	"crypto/ecdh"
	"crypto/rand"
	"crypto/sha256"
	"encoding/binary"
	"errors"
	"io"
	"sync"

	"golang.org/x/crypto/chacha20poly1305"
	"golang.org/x/crypto/hkdf"
)

const (
	Version   byte = 1
	HeaderLen int  = 20
	TagLen    int  = chacha20poly1305.Overhead // 16
	NonceLen  int  = chacha20poly1305.NonceSize // 12
	KeyLen    int  = chacha20poly1305.KeySize // 32

	TypeData     byte = 1
	TypeProbe    byte = 2
	TypeProbeAck byte = 3
	TypeControl  byte = 4
	TypeClose    byte = 5

	HKDFInfo = "netfuse v1 keys"
)

var (
	ErrMalformedFrame = errors.New("malformed netfuse frame")
	ErrBadVersion     = errors.New("unsupported netfuse protocol version")
	ErrBadKeyLen      = errors.New("invalid key length")
	ErrBadPacketNum   = errors.New("packet number must be >= 1")
	ErrAuthFailed     = errors.New("aead authentication failed")
	ErrInvalidPubKey  = errors.New("invalid x25519 public key")
)

// Header is the 20-byte big-endian outer header used verbatim as AEAD AAD.
type Header struct {
	Version      byte
	Type         byte
	PathID       byte
	Reserved     byte // Key epoch (0 initial, increments on rekey)
	SessionID    uint64
	PacketNumber uint64
}

// SessionKeys holds directional 32-byte ChaCha20-Poly1305 keys.
type SessionKeys struct {
	ClientToServer [KeyLen]byte
	ServerToClient [KeyLen]byte
}

// GenerateX25519Key generates an ephemeral X25519 private key.
func GenerateX25519Key() (*ecdh.PrivateKey, error) {
	return ecdh.X25519().GenerateKey(rand.Reader)
}

// DeriveServerSessionKeys performs X25519 ECDH(serverPriv, clientPub) and HKDF-SHA256
// with salt = clientPub || serverPub and info = "netfuse v1 keys".
func DeriveServerSessionKeys(serverPriv *ecdh.PrivateKey, clientPubBytes []byte) (SessionKeys, error) {
	if len(clientPubBytes) != 32 {
		return SessionKeys{}, ErrInvalidPubKey
	}
	clientPub, err := ecdh.X25519().NewPublicKey(clientPubBytes)
	if err != nil {
		return SessionKeys{}, ErrInvalidPubKey
	}
	shared, err := serverPriv.ECDH(clientPub)
	if err != nil {
		return SessionKeys{}, ErrInvalidPubKey
	}
	return DeriveFromSharedSecret(shared, clientPubBytes, serverPriv.PublicKey().Bytes())
}

// DeriveFromSharedSecret runs HKDF-SHA256 over shared secret and directional pubkey salt.
func DeriveFromSharedSecret(shared, clientPub, serverPub []byte) (SessionKeys, error) {
	if len(shared) != 32 || len(clientPub) != 32 || len(serverPub) != 32 {
		return SessionKeys{}, ErrBadKeyLen
	}
	salt := make([]byte, 64)
	copy(salt[0:32], clientPub)
	copy(salt[32:64], serverPub)

	r := hkdf.New(sha256.New, shared, salt, []byte(HKDFInfo))
	var okm [64]byte
	if _, err := io.ReadFull(r, okm[:]); err != nil {
		return SessionKeys{}, err
	}
	var keys SessionKeys
	copy(keys.ClientToServer[:], okm[0:32])
	copy(keys.ServerToClient[:], okm[32:64])
	return keys, nil
}

// EncodeHeader serializes h into a 20-byte big-endian array.
func EncodeHeader(h Header) [HeaderLen]byte {
	var out [HeaderLen]byte
	out[0] = Version
	out[1] = h.Type
	out[2] = h.PathID
	out[3] = h.Reserved
	binary.BigEndian.PutUint64(out[4:12], h.SessionID)
	binary.BigEndian.PutUint64(out[12:20], h.PacketNumber)
	return out
}

// ParseHeader decodes the 20-byte big-endian outer header without decrypting.
func ParseHeader(frame []byte) (Header, error) {
	if len(frame) < HeaderLen+TagLen {
		return Header{}, ErrMalformedFrame
	}
	if frame[0] != Version {
		return Header{}, ErrBadVersion
	}
	return Header{
		Version:      frame[0],
		Type:         frame[1],
		PathID:       frame[2],
		Reserved:     frame[3],
		SessionID:    binary.BigEndian.Uint64(frame[4:12]),
		PacketNumber: binary.BigEndian.Uint64(frame[12:20]),
	}, nil
}

// NonceForPacketNumber builds the 12-byte ChaCha20-Poly1305 nonce: 4 zero bytes + BE64(pn).
func NonceForPacketNumber(pn uint64) [NonceLen]byte {
	var nonce [NonceLen]byte
	binary.BigEndian.PutUint64(nonce[4:12], pn)
	return nonce
}

// Seal encrypts plaintext with the 20-byte header bound as AEAD AAD.
func Seal(key []byte, h Header, plaintext []byte) ([]byte, error) {
	if len(key) != KeyLen {
		return nil, ErrBadKeyLen
	}
	if h.PacketNumber == 0 {
		return nil, ErrBadPacketNum
	}
	aead, err := chacha20poly1305.New(key)
	if err != nil {
		return nil, err
	}
	hdr := EncodeHeader(h)
	nonce := NonceForPacketNumber(h.PacketNumber)

	out := make([]byte, HeaderLen, HeaderLen+len(plaintext)+TagLen)
	copy(out[:HeaderLen], hdr[:])
	out = aead.Seal(out, nonce[:], plaintext, hdr[:])
	return out, nil
}

// Open authenticates the header AAD and Poly1305 tag and decrypts the payload.
func Open(key []byte, frame []byte) (Header, []byte, error) {
	if len(key) != KeyLen {
		return Header{}, nil, ErrBadKeyLen
	}
	h, err := ParseHeader(frame)
	if err != nil {
		return Header{}, nil, err
	}
	if h.PacketNumber == 0 {
		return Header{}, nil, ErrBadPacketNum
	}
	aead, err := chacha20poly1305.New(key)
	if err != nil {
		return Header{}, nil, err
	}
	nonce := NonceForPacketNumber(h.PacketNumber)
	pt, err := aead.Open(nil, nonce[:], frame[HeaderLen:], frame[:HeaderLen])
	if err != nil {
		return Header{}, nil, ErrAuthFailed
	}
	return h, pt, nil
}

// ReplayWindow implements a sliding anti-replay window shared across all paths.
// A zero-value ReplayWindow defaults to 64 packets; NewReplayWindow(4096) scales
// smoothly for asymmetric Wi-Fi + 5G RTT skew without dropping slow-link packets.
// Always call Seen read-only BEFORE AEAD Open, and Mark ONLY after authentication succeeds.
type ReplayWindow struct {
	mu         sync.Mutex
	max        uint64
	bits       uint64
	words      []uint64
	windowSize uint64
}

func NewReplayWindow(windowSize uint64) ReplayWindow {
	if windowSize <= 64 {
		return ReplayWindow{}
	}
	numWords := int((windowSize + 63) / 64)
	return ReplayWindow{
		words:      make([]uint64, numWords),
		windowSize: windowSize,
	}
}

func (w *ReplayWindow) effectiveSize() uint64 {
	if len(w.words) == 0 || w.windowSize <= 64 {
		return 64
	}
	return w.windowSize
}

func (w *ReplayWindow) Seen(pn uint64) bool {
	w.mu.Lock()
	defer w.mu.Unlock()
	if pn == 0 {
		return true
	}
	if pn > w.max {
		return false
	}
	win := w.effectiveSize()
	off := w.max - pn
	if off >= win {
		return true
	}
	if len(w.words) == 0 {
		return (w.bits & (1 << off)) != 0
	}
	maskBits := uint64(len(w.words)) * 64
	slot := pn % maskBits
	return (w.words[slot>>6] & (uint64(1) << (slot & 63))) != 0
}

func (w *ReplayWindow) Mark(pn uint64) {
	w.mu.Lock()
	defer w.mu.Unlock()
	if pn == 0 {
		return
	}
	win := w.effectiveSize()
	if len(w.words) == 0 {
		if pn > w.max {
			if shift := pn - w.max; shift >= 64 {
				w.bits = 0
			} else {
				w.bits <<= shift
			}
			w.max = pn
		}
		if off := w.max - pn; off < 64 {
			w.bits |= 1 << off
		}
		return
	}
	maskBits := uint64(len(w.words)) * 64
	if pn > w.max {
		shift := pn - w.max
		if shift >= maskBits {
			clear(w.words)
		} else {
			for cur := w.max + 1; cur <= pn; cur++ {
				slot := cur % maskBits
				w.words[slot>>6] &^= uint64(1) << (slot & 63)
			}
		}
		w.max = pn
	}
	if off := w.max - pn; off < win {
		slot := pn % maskBits
		w.words[slot>>6] |= uint64(1) << (slot & 63)
	}
}
