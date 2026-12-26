package broker

import (
	"bytes"
	"encoding/binary"
	"fmt"
	"io"
)

// MQTT Packet Types
const (
	PacketConnect     = 1
	PacketConnAck     = 2
	PacketPublish     = 3
	PacketPubAck      = 4
	PacketPubRec      = 5
	PacketPubRel      = 6
	PacketPubComp     = 7
	PacketSubscribe   = 8
	PacketSubAck      = 9
	PacketUnsubscribe = 10
	PacketUnsubAck    = 11
	PacketPingReq     = 12
	PacketPingResp    = 13
	PacketDisconnect  = 14
)

// maxPacketSize bounds what one connection can make the broker allocate, even before login.
const maxPacketSize = 256 * 1024

// ConnAck Return Codes
const (
	ConnAccepted          = 0x00
	ConnRefusedProtocol   = 0x01
	ConnRefusedIDRejected = 0x02
	ConnRefusedUnavail    = 0x03
	ConnRefusedBadAuth    = 0x04
	ConnRefusedNotAuth    = 0x05
)

// subscribeFailed is the SUBACK return code for a refused subscription.
const subscribeFailed = 0x80

// FixedHeader represents the MQTT fixed header.
type FixedHeader struct {
	PacketType byte
	Flags      byte
	Remaining  int
}

// ConnectPacket holds parsed CONNECT fields.
type ConnectPacket struct {
	ProtocolName  string
	ProtocolLevel byte
	CleanSession  bool
	WillFlag      bool
	WillQoS       byte
	WillRetain    bool
	HasUsername   bool
	HasPassword   bool
	KeepAlive     uint16
	ClientID      string
	WillTopic     string
	WillMessage   []byte
	Username      string
	Password      []byte
}

// PublishPacket holds parsed PUBLISH fields.
type PublishPacket struct {
	DUP       bool
	QoS       byte
	Retain    bool
	TopicName string
	PacketID  uint16
	Payload   []byte
}

// SubscribePacket holds parsed SUBSCRIBE fields.
type SubscribePacket struct {
	PacketID      uint16
	Subscriptions []Subscription
}

// Subscription represents a single topic filter + QoS pair.
type Subscription struct {
	Topic string
	QoS   byte
}

// UnsubscribePacket holds parsed UNSUBSCRIBE fields.
type UnsubscribePacket struct {
	PacketID uint16
	Topics   []string
}

// ReadFixedHeader reads the fixed header from a reader.
func ReadFixedHeader(r io.Reader) (*FixedHeader, error) {
	var firstByte [1]byte
	if _, err := io.ReadFull(r, firstByte[:]); err != nil {
		return nil, err
	}

	pktType := (firstByte[0] >> 4) & 0x0F
	flags := firstByte[0] & 0x0F

	remaining, err := decodeRemainingLength(r)
	if err != nil {
		return nil, err
	}
	if remaining > maxPacketSize {
		return nil, fmt.Errorf("packet of %d bytes exceeds the %d byte limit", remaining, maxPacketSize)
	}

	return &FixedHeader{
		PacketType: pktType,
		Flags:      flags,
		Remaining:  remaining,
	}, nil
}

// decodeRemainingLength decodes the variable-length remaining length field.
func decodeRemainingLength(r io.Reader) (int, error) {
	var value int
	var multiplier = 1
	var b [1]byte

	for i := 0; i < 4; i++ {
		if _, err := io.ReadFull(r, b[:]); err != nil {
			return 0, err
		}
		value += int(b[0]&0x7F) * multiplier
		if b[0]&0x80 == 0 {
			return value, nil
		}
		multiplier *= 128
	}
	return 0, fmt.Errorf("malformed remaining length")
}

// encodeRemainingLength encodes an integer as MQTT remaining length bytes.
func encodeRemainingLength(length int) []byte {
	var encoded []byte
	for {
		digit := byte(length % 128)
		length /= 128
		if length > 0 {
			digit |= 0x80
		}
		encoded = append(encoded, digit)
		if length == 0 {
			break
		}
	}
	return encoded
}

// ParseConnect parses a CONNECT packet payload.
func ParseConnect(data []byte) (*ConnectPacket, error) {
	r := bytes.NewReader(data)

	// Protocol Name
	protoName, err := readUTF8String(r)
	if err != nil {
		return nil, fmt.Errorf("reading protocol name: %w", err)
	}

	// Protocol Level
	level, err := readByte(r)
	if err != nil {
		return nil, fmt.Errorf("reading protocol level: %w", err)
	}

	// Connect Flags
	flags, err := readByte(r)
	if err != nil {
		return nil, fmt.Errorf("reading connect flags: %w", err)
	}

	cleanSession := (flags & 0x02) != 0
	willFlag := (flags & 0x04) != 0
	willQoS := (flags >> 3) & 0x03
	willRetain := (flags & 0x20) != 0
	hasPassword := (flags & 0x40) != 0
	hasUsername := (flags & 0x80) != 0

	// Keep Alive
	keepAlive, err := readUint16(r)
	if err != nil {
		return nil, fmt.Errorf("reading keepalive: %w", err)
	}

	// Client ID
	clientID, err := readUTF8String(r)
	if err != nil {
		return nil, fmt.Errorf("reading client ID: %w", err)
	}

	if willFlag && willQoS > 2 {
		return nil, fmt.Errorf("invalid will QoS %d", willQoS)
	}

	pkt := &ConnectPacket{
		ProtocolName:  protoName,
		ProtocolLevel: level,
		CleanSession:  cleanSession,
		WillFlag:      willFlag,
		WillQoS:       willQoS,
		WillRetain:    willRetain,
		HasUsername:   hasUsername,
		HasPassword:   hasPassword,
		KeepAlive:     keepAlive,
		ClientID:      clientID,
	}

	// Will Topic + Will Message
	if willFlag {
		pkt.WillTopic, err = readUTF8String(r)
		if err != nil {
			return nil, fmt.Errorf("reading will topic: %w", err)
		}
		pkt.WillMessage, err = readBinaryData(r)
		if err != nil {
			return nil, fmt.Errorf("reading will message: %w", err)
		}
	}

	// Username
	if hasUsername {
		pkt.Username, err = readUTF8String(r)
		if err != nil {
			return nil, fmt.Errorf("reading username: %w", err)
		}
	}

	// Password
	if hasPassword {
		pkt.Password, err = readBinaryData(r)
		if err != nil {
			return nil, fmt.Errorf("reading password: %w", err)
		}
	}

	return pkt, nil
}

// ParsePublish parses a PUBLISH packet payload given the fixed header flags.
func ParsePublish(flags byte, data []byte) (*PublishPacket, error) {
	r := bytes.NewReader(data)

	dup := (flags & 0x08) != 0
	qos := (flags >> 1) & 0x03
	retain := (flags & 0x01) != 0

	topic, err := readUTF8String(r)
	if err != nil {
		return nil, fmt.Errorf("reading topic: %w", err)
	}

	var packetID uint16
	if qos > 0 {
		packetID, err = readUint16(r)
		if err != nil {
			return nil, fmt.Errorf("reading packet ID: %w", err)
		}
	}

	payload := make([]byte, r.Len())
	if _, err := io.ReadFull(r, payload); err != nil {
		return nil, fmt.Errorf("reading payload: %w", err)
	}

	return &PublishPacket{
		DUP:       dup,
		QoS:       qos,
		Retain:    retain,
		TopicName: topic,
		PacketID:  packetID,
		Payload:   payload,
	}, nil
}

// ParseSubscribe parses a SUBSCRIBE packet payload.
func ParseSubscribe(data []byte) (*SubscribePacket, error) {
	r := bytes.NewReader(data)

	packetID, err := readUint16(r)
	if err != nil {
		return nil, fmt.Errorf("reading packet ID: %w", err)
	}

	var subs []Subscription
	for r.Len() > 0 {
		topic, err := readUTF8String(r)
		if err != nil {
			return nil, fmt.Errorf("reading topic filter: %w", err)
		}
		qos, err := readByte(r)
		if err != nil {
			return nil, fmt.Errorf("reading QoS: %w", err)
		}
		subs = append(subs, Subscription{Topic: topic, QoS: qos & 0x03})
	}

	return &SubscribePacket{
		PacketID:      packetID,
		Subscriptions: subs,
	}, nil
}

// ParseUnsubscribe parses an UNSUBSCRIBE packet payload.
func ParseUnsubscribe(data []byte) (*UnsubscribePacket, error) {
	r := bytes.NewReader(data)

	packetID, err := readUint16(r)
	if err != nil {
		return nil, fmt.Errorf("reading packet ID: %w", err)
	}

	var topics []string
	for r.Len() > 0 {
		topic, err := readUTF8String(r)
		if err != nil {
			return nil, fmt.Errorf("reading topic: %w", err)
		}
		topics = append(topics, topic)
	}

	return &UnsubscribePacket{
		PacketID: packetID,
		Topics:   topics,
	}, nil
}

// EncodeConnAck builds a CONNACK packet.
func EncodeConnAck(sessionPresent bool, returnCode byte) []byte {
	var sp byte
	if sessionPresent {
		sp = 1
	}
	return buildPacket(PacketConnAck, 0, []byte{sp, returnCode})
}

// EncodePubAck builds a PUBACK packet.
func EncodePubAck(packetID uint16) []byte {
	payload := make([]byte, 2)
	binary.BigEndian.PutUint16(payload, packetID)
	return buildPacket(PacketPubAck, 0, payload)
}

// EncodeSubAck builds a SUBACK packet.
func EncodeSubAck(packetID uint16, grantedQoS []byte) []byte {
	var buf bytes.Buffer
	_ = binary.Write(&buf, binary.BigEndian, packetID)
	buf.Write(grantedQoS)
	return buildPacket(PacketSubAck, 0, buf.Bytes())
}

// EncodeUnsubAck builds an UNSUBACK packet.
func EncodeUnsubAck(packetID uint16) []byte {
	payload := make([]byte, 2)
	binary.BigEndian.PutUint16(payload, packetID)
	return buildPacket(PacketUnsubAck, 0, payload)
}

// EncodePingResp builds a PINGRESP packet.
func EncodePingResp() []byte {
	return []byte{PacketPingResp << 4, 0}
}

// EncodePublish builds a PUBLISH packet for forwarding to subscribers.
func EncodePublish(topic string, payload []byte, qos byte, packetID uint16, retain bool) []byte {
	var buf bytes.Buffer
	writeUTF8String(&buf, topic)
	if qos > 0 {
		_ = binary.Write(&buf, binary.BigEndian, packetID)
	}
	buf.Write(payload)

	flags := (qos & 0x03) << 1
	if retain {
		flags |= 0x01
	}
	return buildPacket(PacketPublish, flags, buf.Bytes())
}

// buildPacket constructs a full MQTT packet from type, flags, and variable payload.
func buildPacket(pktType byte, flags byte, payload []byte) []byte {
	var buf bytes.Buffer
	buf.WriteByte((pktType << 4) | (flags & 0x0F))
	buf.Write(encodeRemainingLength(len(payload)))
	buf.Write(payload)
	return buf.Bytes()
}

// --- helpers for reading binary MQTT fields ---

func readByte(r io.Reader) (byte, error) {
	var b [1]byte
	_, err := io.ReadFull(r, b[:])
	return b[0], err
}

func readUint16(r io.Reader) (uint16, error) {
	var b [2]byte
	if _, err := io.ReadFull(r, b[:]); err != nil {
		return 0, err
	}
	return binary.BigEndian.Uint16(b[:]), nil
}

func readUTF8String(r io.Reader) (string, error) {
	length, err := readUint16(r)
	if err != nil {
		return "", err
	}
	buf := make([]byte, length)
	if _, err := io.ReadFull(r, buf); err != nil {
		return "", err
	}
	return string(buf), nil
}

func readBinaryData(r io.Reader) ([]byte, error) {
	length, err := readUint16(r)
	if err != nil {
		return nil, err
	}
	buf := make([]byte, length)
	if _, err := io.ReadFull(r, buf); err != nil {
		return nil, err
	}
	return buf, nil
}

func writeUTF8String(w *bytes.Buffer, s string) {
	_ = binary.Write(w, binary.BigEndian, uint16(len(s)))
	w.WriteString(s)
}
