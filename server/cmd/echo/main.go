// Command echo is the Phase 0 UDP echo server (Prompt 16).
// It replies with "<src-addr> <payload>" so the Android device spike can confirm
// simultaneous Wi-Fi and Cellular sockets exit via distinct public source addresses.
package main

import (
	"log"
	"net"
	"os"
)

func main() {
	addr := os.Getenv("NF_ECHO_ADDR")
	if addr == "" {
		addr = ":9000"
	}
	pc, err := net.ListenPacket("udp", addr)
	if err != nil {
		log.Fatalf("echo listen %s: %v", addr, err)
	}
	defer pc.Close()
	log.Printf("netfuse-echo listening on udp %s", pc.LocalAddr())

	buf := make([]byte, 1500)
	for {
		n, src, err := pc.ReadFrom(buf)
		if err != nil {
			continue
		}
		reply := append([]byte(src.String()+" "), buf[:n]...)
		_, _ = pc.WriteTo(reply, src)
	}
}
