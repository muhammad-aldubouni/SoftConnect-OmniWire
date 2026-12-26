package broker_test

import (
	"bytes"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"crypto/x509/pkix"
	"encoding/binary"
	"encoding/pem"
	"fmt"
	"io"
	"log"
	"math/big"
	"net"
	"os"
	"testing"
	"time"

	"mqtts-broker/broker"
)

var (
	testTCPAddr string
	testTLSAddr string
	testTLSCfg  *tls.Config // client TLS config
)

func TestMain(m *testing.M) {
	// Generate in-memory self-signed cert for testing.
	certPEM, keyPEM := generateSelfSignedCert()

	cert, err := tls.X509KeyPair(certPEM, keyPEM)
	if err != nil {
		log.Fatalf("load test cert: %v", err)
	}

	serverTLSCfg := &tls.Config{
		Certificates: []tls.Certificate{cert},
		MinVersion:   tls.VersionTLS12,
	}
	testTLSCfg = &tls.Config{InsecureSkipVerify: true}

	// Pre-bind listeners to random free ports.
	tcpLn, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		log.Fatalf("bind TCP: %v", err)
	}
	testTCPAddr = tcpLn.Addr().String()

	rawTLSLn, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		log.Fatalf("bind TLS: %v", err)
	}
	tlsLn := tls.NewListener(rawTLSLn, serverTLSCfg)
	testTLSAddr = rawTLSLn.Addr().String()

	// Create broker without listen addresses — we'll feed it pre-bound listeners.
	cfg := broker.Config{}

	logger := log.New(os.Stderr, "[test-broker] ", log.LstdFlags|log.Lmsgprefix)
	b := broker.New(cfg, logger)

	// Serve on the pre-bound listeners in background goroutines.
	go b.Serve(tcpLn)
	go b.Serve(tlsLn)

	os.Exit(m.Run())
}

func buildConnect(clientID string) []byte {
	var payload bytes.Buffer
	writeStr(&payload, "MQTT")
	payload.WriteByte(4)    // Protocol Level 3.1.1
	payload.WriteByte(0x02) // Clean Session
	binary.Write(&payload, binary.BigEndian, uint16(60))
	writeStr(&payload, clientID)
	return buildMQTTPacket(1, 0, payload.Bytes())
}

func buildSubscribe(packetID uint16, topic string, qos byte) []byte {
	var payload bytes.Buffer
	binary.Write(&payload, binary.BigEndian, packetID)
	writeStr(&payload, topic)
	payload.WriteByte(qos)
	return buildMQTTPacket(8, 0x02, payload.Bytes())
}

func buildPublish(topic string, message []byte, qos byte, packetID uint16) []byte {
	var payload bytes.Buffer
	writeStr(&payload, topic)
	if qos > 0 {
		binary.Write(&payload, binary.BigEndian, packetID)
	}
	payload.Write(message)
	flags := (qos & 0x03) << 1
	return buildMQTTPacket(3, flags, payload.Bytes())
}

func buildDisconnect() []byte {
	return []byte{0xE0, 0x00}
}

func buildPingReq() []byte {
	return []byte{0xC0, 0x00}
}

func buildUnsubscribe(packetID uint16, topics ...string) []byte {
	var payload bytes.Buffer
	binary.Write(&payload, binary.BigEndian, packetID)
	for _, t := range topics {
		writeStr(&payload, t)
	}
	return buildMQTTPacket(10, 0x02, payload.Bytes())
}

func buildMQTTPacket(pktType byte, flags byte, payload []byte) []byte {
	var buf bytes.Buffer
	buf.WriteByte((pktType << 4) | (flags & 0x0F))
	length := len(payload)
	for {
		digit := byte(length % 128)
		length /= 128
		if length > 0 {
			digit |= 0x80
		}
		buf.WriteByte(digit)
		if length == 0 {
			break
		}
	}
	buf.Write(payload)
	return buf.Bytes()
}

func writeStr(w *bytes.Buffer, s string) {
	binary.Write(w, binary.BigEndian, uint16(len(s)))
	w.WriteString(s)
}

func readPacket(conn net.Conn, timeout time.Duration) (byte, []byte, error) {
	conn.SetReadDeadline(time.Now().Add(timeout))
	var firstByte [1]byte
	if _, err := io.ReadFull(conn, firstByte[:]); err != nil {
		return 0, nil, err
	}
	pktType := firstByte[0] >> 4

	var remaining int
	var multiplier = 1
	var b [1]byte
	for i := 0; i < 4; i++ {
		if _, err := io.ReadFull(conn, b[:]); err != nil {
			return 0, nil, err
		}
		remaining += int(b[0]&0x7F) * multiplier
		if b[0]&0x80 == 0 {
			break
		}
		multiplier *= 128
	}

	payload := make([]byte, remaining)
	if remaining > 0 {
		if _, err := io.ReadFull(conn, payload); err != nil {
			return 0, nil, err
		}
	}
	return pktType, payload, nil
}

func connectClient(t *testing.T, clientID string) net.Conn {
	t.Helper()
	conn, err := net.DialTimeout("tcp", testTCPAddr, 2*time.Second)
	if err != nil {
		t.Fatalf("connect %s: %v", clientID, err)
	}
	conn.Write(buildConnect(clientID))
	pktType, payload, err := readPacket(conn, 2*time.Second)
	if err != nil || pktType != 2 {
		t.Fatalf("%s CONNACK: type=%d err=%v", clientID, pktType, err)
	}
	if len(payload) >= 2 && payload[1] != 0 {
		t.Fatalf("%s CONNACK rejected: code=%d", clientID, payload[1])
	}
	return conn
}

func generateSelfSignedCert() (certPEM, keyPEM []byte) {
	key, _ := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	tmpl := &x509.Certificate{
		SerialNumber: big.NewInt(1),
		Subject:      pkix.Name{CommonName: "test-broker"},
		NotBefore:    time.Now().Add(-time.Hour),
		NotAfter:     time.Now().Add(24 * time.Hour),
		KeyUsage:     x509.KeyUsageDigitalSignature | x509.KeyUsageKeyEncipherment,
		ExtKeyUsage:  []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth},
		IPAddresses:  []net.IP{net.ParseIP("127.0.0.1")},
	}
	certDER, _ := x509.CreateCertificate(rand.Reader, tmpl, tmpl, &key.PublicKey, key)

	certPEM = pem.EncodeToMemory(&pem.Block{Type: "CERTIFICATE", Bytes: certDER})
	keyDER, _ := x509.MarshalECPrivateKey(key)
	keyPEM = pem.EncodeToMemory(&pem.Block{Type: "EC PRIVATE KEY", Bytes: keyDER})
	return
}

// --- Tests ---

func TestPlainMQTTPubSub(t *testing.T) {
	sub := connectClient(t, "test-sub")
	defer sub.Close()

	sub.Write(buildSubscribe(1, "test/topic", 0))
	pktType, _, err := readPacket(sub, 2*time.Second)
	if err != nil || pktType != 9 {
		t.Fatalf("SUBACK: type=%d err=%v", pktType, err)
	}
	t.Log("Subscriber subscribed (SUBACK received)")

	pub := connectClient(t, "test-pub")
	defer pub.Close()

	msg := []byte("hello from test!")
	pub.Write(buildPublish("test/topic", msg, 0, 0))
	t.Log("Published message to test/topic")

	pktType, payload, err := readPacket(sub, 3*time.Second)
	if err != nil {
		t.Fatalf("subscriber read: %v", err)
	}
	if pktType != 3 {
		t.Fatalf("expected PUBLISH (3), got %d", pktType)
	}

	topicLen := binary.BigEndian.Uint16(payload[:2])
	receivedTopic := string(payload[2 : 2+topicLen])
	receivedMsg := payload[2+topicLen:]

	if receivedTopic != "test/topic" {
		t.Fatalf("topic mismatch: got %q", receivedTopic)
	}
	if !bytes.Equal(receivedMsg, msg) {
		t.Fatalf("payload mismatch: got %q", receivedMsg)
	}
	t.Logf("✅ Subscriber received: topic=%q payload=%q", receivedTopic, string(receivedMsg))

	pub.Write(buildDisconnect())
	sub.Write(buildDisconnect())
}

func TestMQTTSConnection(t *testing.T) {
	conn, err := tls.DialWithDialer(
		&net.Dialer{Timeout: 2 * time.Second},
		"tcp", testTLSAddr, testTLSCfg,
	)
	if err != nil {
		t.Fatalf("TLS connect: %v", err)
	}
	defer conn.Close()
	t.Logf("TLS handshake: version=0x%04x cipher=0x%04x",
		conn.ConnectionState().Version, conn.ConnectionState().CipherSuite)

	conn.Write(buildConnect("test-tls"))
	pktType, payload, err := readPacket(conn, 2*time.Second)
	if err != nil || pktType != 2 {
		t.Fatalf("CONNACK: type=%d err=%v", pktType, err)
	}
	if len(payload) >= 2 && payload[1] != 0 {
		t.Fatalf("CONNACK rejected: code=%d", payload[1])
	}
	t.Log("✅ MQTTS connection successful (CONNACK accepted)")
	conn.Write(buildDisconnect())
}

func TestWildcardPlusSub(t *testing.T) {
	sub := connectClient(t, "wild-sub")
	defer sub.Close()

	sub.Write(buildSubscribe(1, "sensors/+/temp", 0))
	readPacket(sub, 2*time.Second) // SUBACK

	pub := connectClient(t, "wild-pub")
	defer pub.Close()

	msg := []byte("22.5")
	pub.Write(buildPublish("sensors/kitchen/temp", msg, 0, 0))

	pktType, payload, err := readPacket(sub, 3*time.Second)
	if err != nil || pktType != 3 {
		t.Fatalf("expected PUBLISH, got type=%d err=%v", pktType, err)
	}

	topicLen := binary.BigEndian.Uint16(payload[:2])
	receivedTopic := string(payload[2 : 2+topicLen])
	receivedMsg := payload[2+topicLen:]

	if receivedTopic != "sensors/kitchen/temp" {
		t.Fatalf("topic mismatch: got %q", receivedTopic)
	}
	if !bytes.Equal(receivedMsg, msg) {
		t.Fatalf("payload mismatch: got %q", receivedMsg)
	}
	t.Logf("✅ Wildcard '+' works: %q -> %q", receivedTopic, string(receivedMsg))
}

func TestWildcardHashSub(t *testing.T) {
	sub := connectClient(t, "hash-sub")
	defer sub.Close()

	sub.Write(buildSubscribe(1, "home/#", 0))
	readPacket(sub, 2*time.Second) // SUBACK

	pub := connectClient(t, "hash-pub")
	defer pub.Close()

	pub.Write(buildPublish("home/living/light/1", []byte("on"), 0, 0))

	pktType, _, err := readPacket(sub, 3*time.Second)
	if err != nil || pktType != 3 {
		t.Fatalf("expected PUBLISH, got type=%d err=%v", pktType, err)
	}
	t.Log("✅ Wildcard '#' works for deep topic")
}

func TestQoS1PubAck(t *testing.T) {
	conn := connectClient(t, "qos1-client")
	defer conn.Close()

	conn.Write(buildPublish("qos/test", []byte("qos1-msg"), 1, 42))

	pktType, payload, err := readPacket(conn, 2*time.Second)
	if err != nil || pktType != 4 {
		t.Fatalf("expected PUBACK (4), got type=%d err=%v", pktType, err)
	}
	packetID := binary.BigEndian.Uint16(payload[:2])
	if packetID != 42 {
		t.Fatalf("PUBACK packet ID mismatch: got %d", packetID)
	}
	t.Logf("✅ QoS 1 PUBACK with correct packet ID=%d", packetID)
}

func TestPingPong(t *testing.T) {
	conn := connectClient(t, "ping-client")
	defer conn.Close()

	conn.Write(buildPingReq())

	pktType, _, err := readPacket(conn, 2*time.Second)
	if err != nil || pktType != 13 {
		t.Fatalf("expected PINGRESP (13), got type=%d err=%v", pktType, err)
	}
	t.Log("✅ PINGREQ/PINGRESP works")
}

func TestUnsubscribe(t *testing.T) {
	sub := connectClient(t, "unsub-client")
	defer sub.Close()

	// Subscribe
	sub.Write(buildSubscribe(1, "unsub/topic", 0))
	readPacket(sub, 2*time.Second) // SUBACK

	// Unsubscribe
	sub.Write(buildUnsubscribe(2, "unsub/topic"))
	pktType, _, err := readPacket(sub, 2*time.Second)
	if err != nil || pktType != 11 {
		t.Fatalf("expected UNSUBACK (11), got type=%d err=%v", pktType, err)
	}
	t.Log("✅ UNSUBACK received")

	// Publish - subscriber should NOT receive it
	pub := connectClient(t, "unsub-pub")
	defer pub.Close()
	pub.Write(buildPublish("unsub/topic", []byte("should not receive"), 0, 0))

	_, _, err = readPacket(sub, 1*time.Second)
	if err == nil {
		t.Fatal("subscriber should not have received message after unsubscribe")
	}
	t.Log("✅ No message received after unsubscribe")
}

func TestMultipleSubscribers(t *testing.T) {
	const numSubs = 5

	subs := make([]net.Conn, numSubs)
	for i := 0; i < numSubs; i++ {
		conn := connectClient(t, fmt.Sprintf("multi-sub-%d", i))
		defer conn.Close()
		subs[i] = conn

		conn.Write(buildSubscribe(uint16(i+1), "broadcast", 0))
		readPacket(conn, 2*time.Second) // SUBACK
	}

	pub := connectClient(t, "multi-pub")
	defer pub.Close()
	pub.Write(buildPublish("broadcast", []byte("hello all"), 0, 0))

	for i, sub := range subs {
		pktType, _, err := readPacket(sub, 3*time.Second)
		if err != nil || pktType != 3 {
			t.Fatalf("sub %d: expected PUBLISH, got type=%d err=%v", i, pktType, err)
		}
	}
	t.Logf("✅ All %d subscribers received the broadcast", numSubs)
}

func TestSessionTakeover(t *testing.T) {
	// Connect first client
	conn1 := connectClient(t, "takeover-client")
	defer conn1.Close()

	// Connect second client with same ID — should take over
	conn2 := connectClient(t, "takeover-client")
	defer conn2.Close()

	// First connection should be dead
	_, _, err := readPacket(conn1, 1*time.Second)
	if err == nil {
		t.Fatal("old connection should have been closed")
	}
	t.Log("✅ Session takeover works: old connection closed")
}
