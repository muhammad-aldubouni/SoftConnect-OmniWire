package broker

import (
	"net"
	"sync"
	"sync/atomic"
	"time"
)

// Client represents a connected MQTT client session.
type Client struct {
	ID           string
	Username     string
	conn         net.Conn
	mu           sync.Mutex
	closed       atomic.Bool
	keepAlive    time.Duration
	nextPacketID atomic.Uint32
	willMu       sync.Mutex
	will         *PublishPacket // nil once published or discarded
}

// NewClient creates a new Client wrapping the given connection.
func NewClient(id string, conn net.Conn, keepAlive time.Duration) *Client {
	c := &Client{
		ID:        id,
		conn:      conn,
		keepAlive: keepAlive,
	}
	c.nextPacketID.Store(1)
	return c
}

// Send writes raw bytes to the client's connection (thread-safe).
func (c *Client) Send(data []byte) error {
	if c.closed.Load() {
		return net.ErrClosed
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	// A stalled device must not block publishers forever.
	c.conn.SetWriteDeadline(time.Now().Add(10 * time.Second))
	_, err := c.conn.Write(data)
	if err != nil {
		c.Close() // a TLS connection is unusable after a write timeout
	}
	return err
}

// Close closes the underlying connection.
func (c *Client) Close() {
	if c.closed.CompareAndSwap(false, true) {
		c.conn.Close()
	}
}

// IsClosed returns whether the client is closed.
func (c *Client) IsClosed() bool {
	return c.closed.Load()
}

// ResetDeadline resets the read deadline based on keep-alive.
func (c *Client) ResetDeadline() {
	var deadline time.Time // keepalive 0 means no timeout
	if c.keepAlive > 0 {
		// MQTT spec: broker should allow 1.5x the keep-alive interval.
		deadline = time.Now().Add(c.keepAlive * 3 / 2)
	}
	c.conn.SetReadDeadline(deadline)
}

// NextPacketID returns the next available packet identifier (1–65535).
func (c *Client) NextPacketID() uint16 {
	for {
		id := c.nextPacketID.Add(1)
		if id16 := uint16(id); id16 != 0 {
			return id16
		}
	}
}
