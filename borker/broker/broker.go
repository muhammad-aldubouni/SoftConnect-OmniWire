package broker

import (
	"crypto/tls"
	"errors"
	"fmt"
	"io"
	"log"
	"net"
	"strings"
	"sync"
	"time"
)

// Config holds the broker configuration.
type Config struct {
	// TCPAddr is the plain MQTT listen address (e.g. ":1883"). Leave empty to disable.
	TCPAddr string
	// TLSAddr is the MQTTS listen address (e.g. ":8883"). Leave empty to disable.
	TLSAddr string
	// WSAddr serves MQTT over plain WebSocket (e.g. ":8083"). Empty disables it.
	WSAddr string
	// WSSAddr serves MQTT over WebSocket with TLS (e.g. ":8884"). Empty disables it.
	WSSAddr string
	// TLSConfig is the TLS configuration. Required if TLSAddr or WSSAddr is set.
	TLSConfig *tls.Config
	// Auth is an optional username/password validator. Return true to accept.
	Auth func(username string, password []byte) bool
	// Topics returns the topic filters a user may publish and subscribe to.
	// Nil means no restriction.
	Topics func(username string) []string
}

// allowed reports whether the user may use this topic or filter.
func (b *Broker) allowed(username, topic string) bool {
	if b.cfg.Topics == nil {
		return true
	}
	for _, filter := range b.cfg.Topics(username) {
		if covers(filter, topic) {
			return true
		}
	}
	return false
}

// Broker is the core MQTT/MQTTS broker.
type Broker struct {
	cfg       Config
	topics    *TopicTree
	clients   map[string]*Client
	clientsMu sync.RWMutex
	logger    *log.Logger
}

// New creates a new Broker with the given configuration.
func New(cfg Config, logger *log.Logger) *Broker {
	if logger == nil {
		logger = log.Default()
	}
	return &Broker{
		cfg:     cfg,
		topics:  NewTopicTree(),
		clients: make(map[string]*Client),
		logger:  logger,
	}
}

// ListenAndServe starts all configured listeners (TCP and/or TLS) and blocks.
func (b *Broker) ListenAndServe() error {
	var wg sync.WaitGroup
	errc := make(chan error, 4)

	if b.cfg.TCPAddr != "" {
		wg.Add(1)
		go func() {
			defer wg.Done()
			ln, err := net.Listen("tcp", b.cfg.TCPAddr)
			if err != nil {
				errc <- fmt.Errorf("TCP listen: %w", err)
				return
			}
			b.logger.Printf("[MQTT]  Listening on %s (plain TCP)", b.cfg.TCPAddr)
			b.acceptLoop(ln)
		}()
	}

	if b.cfg.TLSAddr != "" {
		if b.cfg.TLSConfig == nil {
			return fmt.Errorf("TLSAddr set but TLSConfig is nil")
		}
		wg.Add(1)
		go func() {
			defer wg.Done()
			ln, err := tls.Listen("tcp", b.cfg.TLSAddr, b.cfg.TLSConfig)
			if err != nil {
				errc <- fmt.Errorf("TLS listen: %w", err)
				return
			}
			b.logger.Printf("[MQTTS] Listening on %s (TLS)", b.cfg.TLSAddr)
			b.acceptLoop(ln)
		}()
	}

	for _, web := range []struct {
		addr   string
		secure bool
	}{{b.cfg.WSAddr, false}, {b.cfg.WSSAddr, true}} {
		if web.addr == "" {
			continue
		}
		if web.secure && b.cfg.TLSConfig == nil {
			return fmt.Errorf("WSSAddr set but TLSConfig is nil")
		}
		wg.Add(1)
		go func() {
			defer wg.Done()
			ln, err := net.Listen("tcp", web.addr)
			if err != nil {
				errc <- fmt.Errorf("WebSocket listen: %w", err)
				return
			}
			if web.secure {
				ln = tls.NewListener(ln, b.cfg.TLSConfig)
			}
			b.logger.Printf("[WS]    Listening on %s (TLS: %v)", web.addr, web.secure)
			errc <- b.ServeWebSocket(ln)
		}()
	}

	// Wait for at least one error or forever.
	go func() {
		wg.Wait()
		close(errc)
	}()

	if err, ok := <-errc; ok {
		return err
	}
	return nil
}

// Serve accepts connections on the given listener. This is useful for tests
// that want to pass in a pre-bound listener.
func (b *Broker) Serve(ln net.Listener) {
	b.acceptLoop(ln)
}

func (b *Broker) acceptLoop(ln net.Listener) {
	defer ln.Close()
	for {
		conn, err := ln.Accept()
		if errors.Is(err, net.ErrClosed) {
			return
		}
		if err != nil {
			b.logger.Printf("accept error: %v", err)
			time.Sleep(100 * time.Millisecond) // e.g. out of file descriptors
			continue
		}
		go b.handleConnection(conn)
	}
}

func (b *Broker) handleConnection(conn net.Conn) {
	defer conn.Close()

	// 30 seconds to finish the TLS handshake and send CONNECT.
	conn.SetDeadline(time.Now().Add(30 * time.Second))

	// First packet must be CONNECT.
	fh, err := ReadFixedHeader(conn)
	if err != nil {
		b.logger.Printf("read header: %v", err)
		return
	}
	if fh.PacketType != PacketConnect {
		b.logger.Printf("expected CONNECT, got type %d", fh.PacketType)
		return
	}

	payload := make([]byte, fh.Remaining)
	if _, err := io.ReadFull(conn, payload); err != nil {
		b.logger.Printf("read CONNECT payload: %v", err)
		return
	}

	connPkt, err := ParseConnect(payload)
	if err != nil {
		b.logger.Printf("parse CONNECT: %v", err)
		conn.Write(EncodeConnAck(false, ConnRefusedProtocol))
		return
	}

	// Validate protocol
	if connPkt.ProtocolName != "MQTT" || connPkt.ProtocolLevel != 4 {
		conn.Write(EncodeConnAck(false, ConnRefusedProtocol))
		return
	}

	// Validate authentication
	if b.cfg.Auth != nil {
		if !connPkt.HasUsername || !b.cfg.Auth(connPkt.Username, connPkt.Password) {
			b.logger.Printf("login failed for %q from %s", connPkt.Username, conn.RemoteAddr())
			conn.Write(EncodeConnAck(false, ConnRefusedBadAuth))
			return
		}
	}

	clientID := connPkt.ClientID
	if clientID == "" {
		clientID = fmt.Sprintf("auto-%d", time.Now().UnixNano())
	}

	keepAlive := time.Duration(connPkt.KeepAlive) * time.Second
	client := NewClient(clientID, conn, keepAlive)

	client.Username = connPkt.Username
	if connPkt.WillFlag {
		client.will = &PublishPacket{TopicName: connPkt.WillTopic, Payload: connPkt.WillMessage, QoS: connPkt.WillQoS, Retain: connPkt.WillRetain}
	}

	// Session takeover is per user, so one user cannot disconnect another's device.
	key := connPkt.Username + "/" + clientID
	b.clientsMu.Lock()
	existing := b.clients[key]
	b.clients[key] = client
	b.clientsMu.Unlock()
	if existing != nil {
		existing.Close()
		b.topics.UnsubscribeAll(existing)
		// Before CONNACK, so an old "offline" cannot overwrite the new connection's "online".
		b.publishWill(existing)
	}

	defer func() {
		client.Close()
		b.topics.UnsubscribeAll(client)
		// Before leaving the map, so a reconnect finds this client and waits for its will.
		b.publishWill(client)
		b.clientsMu.Lock()
		if b.clients[key] == client {
			delete(b.clients, key)
		}
		b.clientsMu.Unlock()
		b.logger.Printf("Client disconnected: %s", clientID)
	}()

	b.logger.Printf("Client connected: %s (keepalive=%ds)", clientID, connPkt.KeepAlive)

	// Send CONNACK
	if err := client.Send(EncodeConnAck(false, ConnAccepted)); err != nil {
		b.logger.Printf("send CONNACK to %s: %v", clientID, err)
		return
	}

	client.ResetDeadline()

	// Main packet processing loop
	b.clientLoop(client)
}

func (b *Broker) clientLoop(client *Client) {
	for {
		fh, err := ReadFixedHeader(client.conn)
		if err != nil {
			if !client.IsClosed() {
				b.logger.Printf("client %s read error: %v", client.ID, err)
			}
			return
		}

		payload := make([]byte, fh.Remaining)
		if fh.Remaining > 0 {
			if _, err := io.ReadFull(client.conn, payload); err != nil {
				b.logger.Printf("client %s payload read: %v", client.ID, err)
				return
			}
		}

		client.ResetDeadline()

		switch fh.PacketType {
		case PacketPublish:
			b.handlePublish(client, fh.Flags, payload)
		case PacketSubscribe:
			b.handleSubscribe(client, payload)
		case PacketUnsubscribe:
			b.handleUnsubscribe(client, payload)
		case PacketPingReq:
			if err := client.Send(EncodePingResp()); err != nil {
				b.logger.Printf("client %s ping: %v", client.ID, err)
				return
			}
		case PacketDisconnect:
			// A clean goodbye discards the will.
			client.willMu.Lock()
			client.will = nil
			client.willMu.Unlock()
			return
		case PacketPubAck:
			// QoS 1 acknowledged — in a full implementation we'd clear the outbound queue.
		default:
			b.logger.Printf("client %s: unhandled packet type %d", client.ID, fh.PacketType)
		}
	}
}

func (b *Broker) handlePublish(sender *Client, flags byte, data []byte) {
	pub, err := ParsePublish(flags, data)
	if err != nil {
		b.logger.Printf("client %s bad PUBLISH: %v", sender.ID, err)
		return
	}

	b.logger.Printf("PUBLISH from %s: topic=%q qos=%d retain=%v len=%d",
		sender.ID, pub.TopicName, pub.QoS, pub.Retain, len(pub.Payload))

	// QoS 1: send PUBACK back to the publisher.
	if pub.QoS == 1 {
		if err := sender.Send(EncodePubAck(pub.PacketID)); err != nil {
			b.logger.Printf("PUBACK to %s: %v", sender.ID, err)
		}
	}

	b.publish(sender, pub)
}

// publishWill publishes the client's last will, once. A second caller waits for the first.
func (b *Broker) publishWill(client *Client) {
	client.willMu.Lock()
	defer client.willMu.Unlock()
	if client.will != nil {
		b.logger.Printf("WILL of %s: topic=%q", client.ID, client.will.TopicName)
		b.publish(client, client.will)
		client.will = nil
	}
}

// publish checks permission, stores a retained message and fans out to subscribers.
func (b *Broker) publish(sender *Client, pub *PublishPacket) {
	// MQTT 3.1.1 cannot refuse a publish, so it is acknowledged above and dropped here.
	if pub.TopicName == "" || strings.ContainsAny(pub.TopicName, "#+") || !b.allowed(sender.Username, pub.TopicName) {
		b.logger.Printf("DENIED PUBLISH %s (user %q): topic=%q", sender.ID, sender.Username, pub.TopicName)
		return
	}

	// Handle retained messages.
	if pub.Retain {
		b.topics.SetRetained(pub.TopicName, pub.Payload, pub.QoS)
	}

	// Fan out to matching subscribers.
	subscribers := b.topics.Subscribers(pub.TopicName)
	for _, sub := range subscribers {
		if sub.client == sender {
			continue // Don't echo back to the publisher.
		}
		deliverQoS := pub.QoS
		if sub.qos < deliverQoS {
			deliverQoS = sub.qos // Downgrade to subscriber's max QoS.
		}
		var pktID uint16
		if deliverQoS > 0 {
			pktID = sub.client.NextPacketID()
		}
		outPkt := EncodePublish(pub.TopicName, pub.Payload, deliverQoS, pktID, false)
		if err := sub.client.Send(outPkt); err != nil {
			b.logger.Printf("forward to %s: %v", sub.client.ID, err)
		}
	}
}

func (b *Broker) handleSubscribe(client *Client, data []byte) {
	subPkt, err := ParseSubscribe(data)
	if err != nil {
		b.logger.Printf("client %s bad SUBSCRIBE: %v", client.ID, err)
		return
	}

	var grantedQoS []byte
	for _, s := range subPkt.Subscriptions {
		if !validFilter(s.Topic) || !b.allowed(client.Username, s.Topic) {
			grantedQoS = append(grantedQoS, subscribeFailed)
			b.logger.Printf("DENIED SUBSCRIBE %s (user %q): %q", client.ID, client.Username, s.Topic)
			continue
		}
		// Grant up to QoS 1.
		granted := s.QoS
		if granted > 1 {
			granted = 1
		}
		b.topics.Subscribe(client, s.Topic, granted)
		grantedQoS = append(grantedQoS, granted)
		b.logger.Printf("SUBSCRIBE %s -> %q (qos=%d)", client.ID, s.Topic, granted)

		// Deliver retained messages matching this filter.
		for _, rm := range b.topics.GetRetained(s.Topic) {
			deliverQoS := rm.QoS
			if granted < deliverQoS {
				deliverQoS = granted
			}
			var pktID uint16
			if deliverQoS > 0 {
				pktID = client.NextPacketID()
			}
			outPkt := EncodePublish(rm.Topic, rm.Payload, deliverQoS, pktID, true)
			_ = client.Send(outPkt)
		}
	}

	if err := client.Send(EncodeSubAck(subPkt.PacketID, grantedQoS)); err != nil {
		b.logger.Printf("SUBACK to %s: %v", client.ID, err)
	}
}

func (b *Broker) handleUnsubscribe(client *Client, data []byte) {
	unsubPkt, err := ParseUnsubscribe(data)
	if err != nil {
		b.logger.Printf("client %s bad UNSUBSCRIBE: %v", client.ID, err)
		return
	}

	for _, topic := range unsubPkt.Topics {
		b.topics.Unsubscribe(client, topic)
		b.logger.Printf("UNSUBSCRIBE %s -> %q", client.ID, topic)
	}

	if err := client.Send(EncodeUnsubAck(unsubPkt.PacketID)); err != nil {
		b.logger.Printf("UNSUBACK to %s: %v", client.ID, err)
	}
}
