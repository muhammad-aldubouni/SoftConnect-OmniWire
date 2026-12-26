package broker_test

import (
	"bytes"
	"encoding/binary"
	"io"
	"log"
	"net"
	"path/filepath"
	"testing"
	"time"

	"mqtts-broker/broker"
)

// secured starts a broker with two users and returns its address and their passwords.
func secured(t *testing.T) (string, map[string]string) {
	t.Helper()
	path := filepath.Join(t.TempDir(), "users.json")
	passwords := map[string]string{}
	for name, topics := range map[string][]string{"a": {"devices/a/+"}, "b": {"devices/b/#"}} {
		p, err := broker.AddUser(path, name, topics)
		if err != nil {
			t.Fatal(err)
		}
		passwords[name] = p
	}
	if _, err := broker.AddUser(path, "a", []string{"#"}); err == nil {
		t.Fatal("existing user was overwritten")
	}
	users, err := broker.LoadUsers(path)
	if err != nil {
		t.Fatal(err)
	}
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { ln.Close() })
	b := broker.New(broker.Config{Auth: users.Auth, Topics: users.Topics}, log.New(io.Discard, "", 0))
	go b.Serve(ln)
	return ln.Addr().String(), passwords
}

// login returns the connection and the CONNACK return code.
func login(t *testing.T, addr, clientID, user, password string) (net.Conn, byte) {
	t.Helper()
	conn, err := net.DialTimeout("tcp", addr, 2*time.Second)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { conn.Close() })
	var p bytes.Buffer
	writeStr(&p, "MQTT")
	p.WriteByte(4)
	flags := byte(0x02)
	if user != "" {
		flags |= 0xC0
	}
	p.WriteByte(flags)
	binary.Write(&p, binary.BigEndian, uint16(60))
	writeStr(&p, clientID)
	if user != "" {
		writeStr(&p, user)
		writeStr(&p, password)
	}
	conn.Write(buildMQTTPacket(1, 0, p.Bytes()))
	kind, payload, err := readPacket(conn, 2*time.Second)
	if err != nil || kind != 2 {
		t.Fatalf("CONNACK: type=%d err=%v", kind, err)
	}
	return conn, payload[1]
}

func subscribe(t *testing.T, conn net.Conn, filter string) byte {
	t.Helper()
	conn.Write(buildSubscribe(1, filter, 0))
	kind, payload, err := readPacket(conn, 2*time.Second)
	if err != nil || kind != 9 {
		t.Fatalf("SUBACK: type=%d err=%v", kind, err)
	}
	return payload[2]
}

func TestLogin(t *testing.T) {
	addr, pw := secured(t)
	for _, c := range []struct {
		user, password string
		want           byte
	}{
		{"", "", broker.ConnRefusedBadAuth},
		{"a", "wrong", broker.ConnRefusedBadAuth},
		{"a", pw["b"], broker.ConnRefusedBadAuth},
		{"nobody", "", broker.ConnRefusedBadAuth},
		{"a", pw["a"], broker.ConnAccepted},
	} {
		if _, got := login(t, addr, "c", c.user, c.password); got != c.want {
			t.Errorf("user %q: code %d, want %d", c.user, got, c.want)
		}
	}
}

func TestTopicPermissions(t *testing.T) {
	addr, pw := secured(t)
	a, _ := login(t, addr, "dev", "a", pw["a"])
	// Same client ID under another user must not disconnect the first one.
	b, _ := login(t, addr, "dev", "b", pw["b"])

	for _, filter := range []string{"#", "devices/#", "devices/+/x", "devices/a/#", "devices/b/x", "devices/a/x#"} {
		if got := subscribe(t, a, filter); got != 0x80 {
			t.Errorf("a subscribed to %q: code %d", filter, got)
		}
	}
	if got := subscribe(t, a, "devices/a/+"); got != 0 {
		t.Fatalf("a refused its own filter: %d", got)
	}

	// b may not publish into a's topics, live or retained. QoS 1 is still acknowledged.
	p := buildPublish("devices/a/x", []byte("evil"), 1, 7)
	p[0] |= 0x01 // retain
	b.Write(p)
	if kind, _, err := readPacket(b, 2*time.Second); err != nil || kind != 4 {
		t.Fatalf("PUBACK: type=%d err=%v", kind, err)
	}
	if _, _, err := readPacket(a, 300*time.Millisecond); err == nil {
		t.Fatal("a received a denied publish")
	}
	a2, _ := login(t, addr, "dev2", "a", pw["a"])
	subscribe(t, a2, "devices/a/+")
	if _, _, err := readPacket(a2, 300*time.Millisecond); err == nil {
		t.Fatal("denied publish was retained")
	}
}

func TestOversizedPacket(t *testing.T) {
	addr, _ := secured(t)
	conn, err := net.Dial("tcp", addr)
	if err != nil {
		t.Fatal(err)
	}
	defer conn.Close()
	conn.Write([]byte{0x10, 0xFF, 0xFF, 0xFF, 0x7F}) // claims 256 MB
	conn.SetReadDeadline(time.Now().Add(2 * time.Second))
	if _, err := conn.Read(make([]byte, 1)); err != io.EOF {
		t.Fatalf("want connection closed, got %v", err)
	}
}

// A device that reconnects and resubscribes at once must keep that subscription.
func TestReconnectKeepsSubscription(t *testing.T) {
	pub := connectClient(t, "race-pub")
	defer pub.Close()
	old := connectClient(t, "race-dev")
	defer func() { old.Close() }()
	for i := 0; i < 300; i++ {
		conn, err := net.Dial("tcp", testTCPAddr)
		if err != nil {
			t.Fatal(err)
		}
		conn.Write(append(buildConnect("race-dev"), buildSubscribe(1, "race/t", 0)...))
		readPacket(conn, 2*time.Second) // CONNACK
		readPacket(conn, 2*time.Second) // SUBACK
		old.SetReadDeadline(time.Now().Add(2 * time.Second))
		io.Copy(io.Discard, old)     // the broker has dropped the old connection
		time.Sleep(time.Millisecond) // let its cleanup run
		pub.Write(buildPublish("race/t", []byte("x"), 0, 0))
		if kind, _, err := readPacket(conn, 2*time.Second); err != nil || kind != 3 {
			t.Fatalf("round %d: subscription lost (type=%d err=%v)", i, kind, err)
		}
		old.Close()
		old = conn
	}
}
