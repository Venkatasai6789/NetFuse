// Package metrics exposes privacy-safe Prometheus counters for NetFuse servers (ARCH §15).
// Strictly counts and histograms only — never records IP addresses, session keys, or payloads.
package metrics

import (
	"fmt"
	"net/http"
	"sync/atomic"
)

type Registry struct {
	ActiveSessions     atomic.Int64
	SessionsCreated    atomic.Uint64
	SessionsRekeyed    atomic.Uint64
	DevicesRegistered  atomic.Uint64
	AuthFailures       atomic.Uint64
	QuotaRejections    atomic.Uint64
	PacketsIn          atomic.Uint64
	PacketsOut         atomic.Uint64
	PacketsAuthDropped atomic.Uint64
	PacketsReplayDrop  atomic.Uint64
	ReorderLateDrops   atomic.Uint64
	TCPFallbackFrames  atomic.Uint64
}

func (r *Registry) ServeHTTP(w http.ResponseWriter, _ *http.Request) {
	w.Header().Set("Content-Type", "text/plain; version=0.0.4; charset=utf-8")
	fmt.Fprintf(w, "# TYPE netfuse_active_sessions gauge\nnetfuse_active_sessions %d\n", r.ActiveSessions.Load())
	fmt.Fprintf(w, "# TYPE netfuse_sessions_created_total counter\nnetfuse_sessions_created_total %d\n", r.SessionsCreated.Load())
	fmt.Fprintf(w, "# TYPE netfuse_sessions_rekeyed_total counter\nnetfuse_sessions_rekeyed_total %d\n", r.SessionsRekeyed.Load())
	fmt.Fprintf(w, "# TYPE netfuse_devices_registered_total counter\nnetfuse_devices_registered_total %d\n", r.DevicesRegistered.Load())
	fmt.Fprintf(w, "# TYPE netfuse_auth_failures_total counter\nnetfuse_auth_failures_total %d\n", r.AuthFailures.Load())
	fmt.Fprintf(w, "# TYPE netfuse_quota_rejections_total counter\nnetfuse_quota_rejections_total %d\n", r.QuotaRejections.Load())
	fmt.Fprintf(w, "# TYPE netfuse_packets_in_total counter\nnetfuse_packets_in_total %d\n", r.PacketsIn.Load())
	fmt.Fprintf(w, "# TYPE netfuse_packets_out_total counter\nnetfuse_packets_out_total %d\n", r.PacketsOut.Load())
	fmt.Fprintf(w, "# TYPE netfuse_packets_auth_dropped_total counter\nnetfuse_packets_auth_dropped_total %d\n", r.PacketsAuthDropped.Load())
	fmt.Fprintf(w, "# TYPE netfuse_packets_replay_dropped_total counter\nnetfuse_packets_replay_dropped_total %d\n", r.PacketsReplayDrop.Load())
	fmt.Fprintf(w, "# TYPE netfuse_reorder_late_drops_total counter\nnetfuse_reorder_late_drops_total %d\n", r.ReorderLateDrops.Load())
	fmt.Fprintf(w, "# TYPE netfuse_tcp_fallback_frames_total counter\nnetfuse_tcp_fallback_frames_total %d\n", r.TCPFallbackFrames.Load())
}
