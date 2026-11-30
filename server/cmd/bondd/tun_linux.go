//go:build linux

package main

import (
	"fmt"
	"os"
	"os/exec"
	"strconv"
	"strings"
	"syscall"
	"unsafe"
)

const (
	tunSetIff uintptr = 0x400454ca // _IOW('T', 202, 4)
	iffTun    uint16  = 0x0001
	iffNoPi   uint16  = 0x1000
)

type ifreqFlags struct {
	name  [16]byte
	flags uint16
	pad   [22]byte
}

// LinuxTun implements TunDevice backed by a Linux /dev/net/tun character device.
type LinuxTun struct {
	name string
	file *os.File
}

// OpenLinuxTun opens or creates a kernel TUN interface (default nf-tun0),
// assigns cidr (default 10.8.0.1/16) and mtu (default 1280), and brings it UP.
func OpenLinuxTun(name, cidr string, mtu int) (TunDevice, error) {
	if name == "" {
		name = "nf-tun0"
	}
	if len(name) > 15 {
		return nil, fmt.Errorf("tun interface name %q exceeds 15 bytes", name)
	}
	if cidr == "" {
		cidr = "10.8.0.1/16"
	}
	if mtu <= 0 {
		mtu = 1280
	}

	f, err := os.OpenFile("/dev/net/tun", os.O_RDWR, 0)
	if err != nil {
		return nil, fmt.Errorf("open /dev/net/tun: %w", err)
	}

	var ifr ifreqFlags
	copy(ifr.name[:], name)
	ifr.flags = iffTun | iffNoPi

	_, _, errno := syscall.Syscall(
		syscall.SYS_IOCTL,
		f.Fd(),
		tunSetIff,
		uintptr(unsafe.Pointer(&ifr)),
	)
	if errno != 0 {
		_ = f.Close()
		return nil, fmt.Errorf("ioctl TUNSETIFF(%s): %w", name, errno)
	}

	actualName := strings.TrimRight(string(ifr.name[:]), "\x00")
	if out, err := exec.Command("ip", "addr", "replace", cidr, "dev", actualName).CombinedOutput(); err != nil {
		_ = f.Close()
		return nil, fmt.Errorf("ip addr replace %s on %s: %w (%s)", cidr, actualName, err, strings.TrimSpace(string(out)))
	}
	if out, err := exec.Command("ip", "link", "set", "dev", actualName, "mtu", strconv.Itoa(mtu), "up").CombinedOutput(); err != nil {
		_ = f.Close()
		return nil, fmt.Errorf("ip link set %s up: %w (%s)", actualName, err, strings.TrimSpace(string(out)))
	}

	return &LinuxTun{name: actualName, file: f}, nil
}

func (t *LinuxTun) ReadPacket(buf []byte) (int, error) {
	return t.file.Read(buf)
}

func (t *LinuxTun) WritePacket(pkt []byte) error {
	if len(pkt) < 20 {
		return nil
	}
	_, err := t.file.Write(pkt)
	return err
}

func (t *LinuxTun) Close() error {
	return t.file.Close()
}
