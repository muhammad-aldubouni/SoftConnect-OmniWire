package broker_test

import (
	"bytes"
	"encoding/binary"
	"net"
	"testing"
	"time"
)

// loginWill connects user "a" with a retained last will.
func loginWill(t *testing.T, addr, password, clientID, topic string, keepAlive uint16) net.Conn {
	t.Helper()
	conn, err := net.DialTimeout("tcp", addr, 2*time.Second)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { conn.Close() })
	var p bytes.Buffer
	writeStr(&p, "MQTT")
	p.WriteByte(4)
	p.WriteByte(0x02 | 0x04 | 0x20 | 0xC0) // clean, will, will retain, username, password
	binary.Write(&p, binary.BigEndian, keepAlive)
	for _, s := range []string{clientID, topic, "offline", "a", password} {
		writeStr(&p, s)
	}
	conn.Write(buildMQTTPacket(1, 0, p.Bytes()))
	if kind, ack, err := readPacket(conn, 2*time.Second); err != nil || kind != 2 || ack[1] != 0 {
		t.Fatalf("CONNACK: type=%d err=%v", kind, err)
	}
	return conn
}

// message returns the payload of the next PUBLISH, or "" if none arrives.
func message(conn net.Conn, wait time.Duration) string {
	kind, p, err := readPacket(conn, wait)
	if err != nil || kind != 3 {
		return ""
	}
	return string(p[2+binary.BigEndian.Uint16(p):])
}

func TestLastWill(t *testing.T) {
	addr, pw := secured(t)
	watcher, _ := login(t, addr, "watcher", "a", pw["a"])
	subscribe(t, watcher, "devices/a/+")

	// A clean DISCONNECT discards the will.
	c := loginWill(t, addr, pw["a"], "clean", "devices/a/s", 60)
	c.Write(buildDisconnect())
	if got := message(watcher, 300*time.Millisecond); got != "" {
		t.Fatalf("will sent after DISCONNECT: %q", got)
	}

	// A will into someone else's topics is dropped.
	loginWill(t, addr, pw["a"], "intruder", "devices/b/s", 60).Close()
	other, _ := login(t, addr, "other", "b", pw["b"])
	subscribe(t, other, "devices/b/s")
	if got := message(other, 300*time.Millisecond); got != "" {
		t.Fatalf("denied will delivered: %q", got)
	}

	// A dropped connection publishes it.
	loginWill(t, addr, pw["a"], "dropped", "devices/a/s", 60).Close()
	if got := message(watcher, 2*time.Second); got != "offline" {
		t.Fatalf("after drop: %q", got)
	}

	// So does a silent one, after 1.5 times the keepalive.
	loginWill(t, addr, pw["a"], "silent", "devices/a/s", 1)
	if got := message(watcher, 3*time.Second); got != "offline" {
		t.Fatalf("after keepalive timeout: %q", got)
	}
}

// On reconnect the old will must arrive before the new connection can say it is online.
func TestWillPrecedesReconnect(t *testing.T) {
	addr, pw := secured(t)
	watcher, _ := login(t, addr, "watcher", "a", pw["a"])
	subscribe(t, watcher, "devices/a/+")
	loginWill(t, addr, pw["a"], "dev", "devices/a/s", 60)
	for i := 0; i < 200; i++ {
		dev := loginWill(t, addr, pw["a"], "dev", "devices/a/s", 60)
		dev.Write(buildPublish("devices/a/s", []byte("online"), 0, 0))
		for _, want := range []string{"offline", "online"} {
			if got := message(watcher, 2*time.Second); got != want {
				t.Fatalf("round %d: got %q, want %q", i, got, want)
			}
		}
	}
}
