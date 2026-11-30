#!/usr/bin/env python3
"""Localhost diagnostics receiver for NetFuse.

Run on the development host alongside `adb reverse tcp:8787 tcp:8787`:
    python tools/diag_receiver.py

Receives POST /v1/diagnostics bundles from the Android app whenever
"Share anonymous diagnostics" is enabled or errors occur, prints all
device info (name, IP addresses), app errors, and device/logcat logs
to stdout, and serves a live status view at http://127.0.0.1:8787/.
"""

from __future__ import annotations

import argparse
from collections import deque
from datetime import datetime, timezone
import html
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import threading
from typing import Any

MAX_REPORTS = 200
_lock = threading.Lock()
_reports: deque[dict[str, Any]] = deque(maxlen=MAX_REPORTS)
_log_file: Path | None = None


def _utc_now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")


def _print_report(report: dict[str, Any]) -> None:
    device = report.get("device") or {}
    tunnel = report.get("tunnel") or {}
    errors = report.get("appErrors") or []
    native_logs = report.get("nativeLogs") or []
    logcat = report.get("logcatLines") or []
    ips = device.get("ipAddresses") or []

    print("=" * 72, flush=True)
    print(
        f"[{_utc_now()}] DIAGNOSTICS ({report.get('eventType', 'sync')}) "
        f"code={report.get('supportCode', '-')}",
        flush=True,
    )
    print(
        f"  Device : {device.get('deviceName', 'Unknown')} "
        f"(brand={device.get('brand', '-')}, sdk={device.get('androidSdk', '-')}, "
        f"flavor={device.get('flavor', '-')})",
        flush=True,
    )
    print(f"  IPs    : {', '.join(ips) if ips else 'none reported'}", flush=True)
    print(
        f"  Tunnel : phase={tunnel.get('phase', '-')} strategy={tunnel.get('strategy', '-')} "
        f"server={tunnel.get('activeServerName', '-')} ({tunnel.get('activeServerRttMs', '-')} ms) "
        f"down={tunnel.get('bondedDownMbps', 0)} Mbps rtt={tunnel.get('bondedRttMs', 0)} ms",
        flush=True,
    )
    if errors:
        print(f"  App Errors ({len(errors)}):", flush=True)
        for err in errors[-10:]:
            print(
                f"    - [{err.get('timestamp', '-')}] {err.get('code', 'ERR')}: "
                f"{err.get('message', '')}",
                flush=True,
            )
    if native_logs:
        print(f"  Native Service Logs ({len(native_logs)}):", flush=True)
        for line in native_logs[-15:]:
            print(f"    {line}", flush=True)
    if logcat:
        print(f"  Device Logcat ({len(logcat)} lines, tail 10):", flush=True)
        for line in logcat[-10:]:
            print(f"    {line}", flush=True)
    print("=" * 72, flush=True)


class DiagnosticsHandler(BaseHTTPRequestHandler):
    server_version = "NetFuseDiagReceiver/1.0"

    def _send_cors_headers(self) -> None:
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization")

    def do_OPTIONS(self) -> None:
        self.send_response(204)
        self._send_cors_headers()
        self.end_headers()

    def do_GET(self) -> None:
        if self.path == "/healthz":
            body = json.dumps({"status": "ok"}).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self._send_cors_headers()
            self.end_headers()
            self.wfile.write(body)
            return

        if self.path == "/v1/diagnostics":
            with _lock:
                payload = {"count": len(_reports), "reports": list(_reports)}
            body = json.dumps(payload, indent=2).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self._send_cors_headers()
            self.end_headers()
            self.wfile.write(body)
            return

        with _lock:
            items = list(_reports)

        rows = []
        for r in reversed(items):
            dev = r.get("device") or {}
            tun = r.get("tunnel") or {}
            errs = r.get("appErrors") or []
            nlogs = r.get("nativeLogs") or []
            lcat = r.get("logcatLines") or []
            ips = ", ".join(dev.get("ipAddresses") or []) or "none"
            rows.append(
                "<section class='card'>"
                f"<h3>{html.escape(str(dev.get('deviceName', 'Device')))} · "
                f"<span>{html.escape(str(r.get('eventType', 'sync')))}</span></h3>"
                f"<p><strong>Received:</strong> {html.escape(str(r.get('receivedAtUtc', '')))} | "
                f"<strong>IPs:</strong> {html.escape(ips)} | "
                f"<strong>Phase:</strong> {html.escape(str(tun.get('phase', '-')))} | "
                f"<strong>Server:</strong> {html.escape(str(tun.get('activeServerName', '-')))} "
                f"({html.escape(str(tun.get('activeServerRttMs', '-')))} ms)</p>"
                f"<pre>{html.escape(json.dumps({'appErrors': errs[-10:], 'nativeLogs': nlogs[-15:], 'logcatTail': lcat[-15:]}, indent=2))}</pre>"
                "</section>"
            )

        page = (
            "<!doctype html><html><head><meta charset='utf-8'>"
            "<meta http-equiv='refresh' content='5'>"
            "<title>NetFuse Localhost Diagnostics</title>"
            "<style>body{background:#0E0E0F;color:#F5F5F6;font-family:system-ui,sans-serif;padding:24px;max-width:960px;margin:auto;}"
            ".card{background:#141415;border:1px solid rgba(255,255,255,.12);border-radius:16px;padding:16px;margin:12px 0;}"
            "pre{background:#1B1B1C;padding:12px;border-radius:8px;overflow:auto;font-size:12px;}"
            "span{color:#7EFFD1;font-size:13px;}</style></head><body>"
            f"<h1>NetFuse Diagnostics Receiver</h1><p>Reports captured: {len(items)} · JSON at <a href='/v1/diagnostics' style='color:#7B93FF'>/v1/diagnostics</a></p>"
            + ("".join(rows) if rows else "<p>Waiting for diagnostic reports from Android app…</p>")
            + "</body></html>"
        ).encode("utf-8")

        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.end_headers()
        self.wfile.write(page)

    def do_POST(self) -> None:
        if self.path not in ("/v1/diagnostics", "/v1/telemetry"):
            self.send_response(404)
            self.end_headers()
            return

        length = int(self.headers.get("Content-Length", "0"))
        if length <= 0 or length > 2 * 1024 * 1024:
            self.send_response(400)
            self.end_headers()
            return

        raw = self.rfile.read(length)
        try:
            data = json.loads(raw.decode("utf-8"))
        except Exception:
            self.send_response(400)
            self.end_headers()
            return

        data["receivedAtUtc"] = _utc_now()
        data["remoteAddr"] = self.client_address[0]
        with _lock:
            _reports.append(data)
            if _log_file is not None:
                _log_file.parent.mkdir(parents=True, exist_ok=True)
                with _log_file.open("a", encoding="utf-8") as fh:
                    fh.write(json.dumps(data) + "\n")

        _print_report(data)

        resp = json.dumps(
            {"accepted": True, "receivedAtUtc": data["receivedAtUtc"]}
        ).encode("utf-8")
        self.send_response(202)
        self.send_header("Content-Type", "application/json")
        self._send_cors_headers()
        self.end_headers()
        self.wfile.write(resp)

    def log_message(self, format: str, *args: Any) -> None:
        # Keep stdout focused on structured diagnostic bundles.
        return


def main() -> None:
    global _log_file
    parser = argparse.ArgumentParser(description="NetFuse localhost diagnostics receiver")
    parser.add_argument("--host", default="0.0.0.0")
    parser.add_argument("--port", type=int, default=8787)
    parser.add_argument(
        "--out",
        default="docs/evidence/diagnostics-live.jsonl",
        help="Optional JSONL file to append received diagnostic bundles",
    )
    args = parser.parse_args()
    _log_file = Path(args.out)

    server = ThreadingHTTPServer((args.host, args.port), DiagnosticsHandler)
    print(f"NetFuse diagnostics receiver listening on http://{args.host}:{args.port}/", flush=True)
    print("Tip: run `adb reverse tcp:8787 tcp:8787` so the phone reaches http://127.0.0.1:8787/", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nShutting down diagnostics receiver.", flush=True)
        server.shutdown()


if __name__ == "__main__":
    main()
