package torrentengine

import (
	"fmt"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"
)

type streamLookupFn func(jobID string, fileIndex int) (io.ReadSeeker, int64, string, bool)

func newRangeStreamHandler(lookup streamLookupFn) http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("/stream/", func(w http.ResponseWriter, r *http.Request) {
		trimmed := strings.TrimPrefix(r.URL.Path, "/stream/")
		parts := strings.Split(strings.Trim(trimmed, "/"), "/")
		if len(parts) < 2 {
			http.Error(w, "bad stream path", http.StatusBadRequest)
			return
		}
		jobID := parts[0]
		fileIdx, err := strconv.Atoi(parts[1])
		if err != nil || fileIdx < 0 {
			http.Error(w, "bad file index", http.StatusBadRequest)
			return
		}
		rs, size, contentType, ok := lookup(jobID, fileIdx)
		if !ok || rs == nil {
			http.Error(w, "stream not found", http.StatusNotFound)
			return
		}
		if closer, ok := rs.(io.Closer); ok {
			defer closer.Close()
		}
		if contentType != "" {
			w.Header().Set("Content-Type", contentType)
		}
		w.Header().Set("Accept-Ranges", "bytes")
		http.ServeContent(w, r, fmt.Sprintf("%s_%d", jobID, fileIdx), time.Unix(0, 0), rs)
		_ = size
	})
	return mux
}

// computeMoovPriorityPieces returns head piece indices and tail (~4 MB) piece indices
// so MP4/MOV playback can parse ftyp + trailing moov atoms immediately on stream start.
func computeMoovPriorityPieces(beginPiece, endPiece int, pieceLength int64) (head []int, tail []int) {
	if endPiece <= beginPiece || pieceLength <= 0 {
		return nil, nil
	}
	headCount := 2
	if endPiece-beginPiece < headCount {
		headCount = endPiece - beginPiece
	}
	for i := 0; i < headCount; i++ {
		head = append(head, beginPiece+i)
	}

	const moovTailBytes = int64(4 * 1024 * 1024)
	tailCount := int((moovTailBytes + pieceLength - 1) / pieceLength)
	if tailCount < 1 {
		tailCount = 1
	}
	tailStart := endPiece - tailCount
	if tailStart < beginPiece+headCount {
		tailStart = beginPiece + headCount
	}
	for p := tailStart; p < endPiece; p++ {
		tail = append(tail, p)
	}
	return head, tail
}
