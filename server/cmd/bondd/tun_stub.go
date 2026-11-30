//go:build !linux

package main

import "fmt"

// OpenLinuxTun is only supported on Linux containers/hosts with /dev/net/tun.
func OpenLinuxTun(_, _ string, _ int) (TunDevice, error) {
	return nil, fmt.Errorf("linux /dev/net/tun is not supported on this OS")
}
