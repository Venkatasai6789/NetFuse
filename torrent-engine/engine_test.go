package torrentengine

import (
	"bytes"
	"encoding/json"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestComputeMoovPriorityPiecesSmallAndLargeFiles(t *testing.T) {
	// 100 MB file with 1 MB pieces -> 100 pieces
	head, tail := computeMoovPriorityPieces(0, 100, 1024*1024)
	if len(head) == 0 || head[0] != 0 {
		t.Fatalf("expected head piece 0, got %v", head)
	}
	if len(tail) == 0 || tail[len(tail)-1] != 99 {
		t.Fatalf("expected tail ending at piece 99, got %v", tail)
	}
	// Last ~4 MB of 100 MB with 1 MB pieces -> 96..99
	if tail[0] != 96 {
		t.Fatalf("expected tail start 96, got %v", tail)
	}
}

func TestStreamRangeServerServes206PartialContent(t *testing.T) {
	payload := bytes.Repeat([]byte("ABCDEFGH"), 1024) // 8192 bytes
	srv := newRangeStreamHandler(func(jobID string, fileIndex int) (io.ReadSeeker, int64, string, bool) {
		if jobID == "j1" && fileIndex == 0 {
			return bytes.NewReader(payload), int64(len(payload)), "video/mp4", true
		}
		return nil, 0, "", false
	})

	req := httptest.NewRequest(http.MethodGet, "/stream/j1/0", nil)
	req.Header.Set("Range", "bytes=100-199")
	rr := httptest.NewRecorder()
	srv.ServeHTTP(rr, req)

	if rr.Code != http.StatusPartialContent {
		t.Fatalf("expected 206, got %d", rr.Code)
	}
	if rr.Body.Len() != 100 {
		t.Fatalf("expected 100 bytes, got %d", rr.Body.Len())
	}
	if !bytes.Equal(rr.Body.Bytes(), payload[100:200]) {
		t.Fatalf("range body mismatch")
	}
}

func TestSerializeFileListJson(t *testing.T) {
	entries := []FileEntry{
		{Index: 0, Path: "Movie.mkv", SizeBytes: 123456, Selected: true, IsVideo: true},
		{Index: 1, Path: "Notes.txt", SizeBytes: 42, Selected: false, IsVideo: false},
	}
	raw, err := json.Marshal(entries)
	if err != nil {
		t.Fatalf("marshal error: %v", err)
	}
	var decoded []FileEntry
	if err := json.Unmarshal(raw, &decoded); err != nil {
		t.Fatalf("unmarshal error: %v", err)
	}
	if len(decoded) != 2 || !decoded[0].IsVideo || decoded[1].IsVideo {
		t.Fatalf("unexpected decoded entries: %+v", decoded)
	}
}

func TestOrderLinksLeastLoadedAndTrackedConnLifecycle(t *testing.T) {
	reserveLink("test-cell")
	reserveLink("test-cell")
	reserveLink("test-wifi")
	defer func() {
		releaseLink("test-cell")
		releaseLink("test-cell")
		releaseLink("test-wifi")
	}()

	d := &boundDialer{}
	ordered := d.orderLinksLeastLoaded([]string{"test-cell", "test-wifi"})
	if len(ordered) != 2 || ordered[0] != "test-wifi" || ordered[1] != "test-cell" {
		t.Fatalf("expected least-loaded link test-wifi first, got %v", ordered)
	}

	c1, c2 := net.Pipe()
	defer c2.Close()
	reserveLink("test-link-rx")
	tc := &trackedConn{Conn: c1, linkID: "test-link-rx", tracked: true}
	go func() {
		_, _ = c2.Write([]byte("hello world"))
	}()
	buf := make([]byte, 32)
	n, err := tc.Read(buf)
	if err != nil || n != 11 {
		t.Fatalf("expected 11 bytes read, got %d (%v)", n, err)
	}
	if getLinkLoad("test-link-rx") != 1 {
		t.Fatalf("expected load 1 while open, got %d", getLinkLoad("test-link-rx"))
	}
	_ = tc.Close()
	_ = tc.Close() // idempotent release
	if getLinkLoad("test-link-rx") != 0 {
		t.Fatalf("expected load 0 after close, got %d", getLinkLoad("test-link-rx"))
	}
}
