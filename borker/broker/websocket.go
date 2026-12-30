package broker

import (
	"context"
	"net"
	"net/http"
	"time"

	"github.com/coder/websocket"
)

// wsConn carries MQTT over a WebSocket. Browsers cannot open plain TCP.
type wsConn struct {
	net.Conn
	ws     *websocket.Conn
	remote net.Addr
}

// Close drops the connection at once. A WebSocket goodbye would wait seconds
// for a dead device, holding up its reconnect.
func (c wsConn) Close() error { return c.ws.CloseNow() }

// RemoteAddr keeps the caller's address in the log.
func (c wsConn) RemoteAddr() net.Addr { return c.remote }

type wsAddr string

func (a wsAddr) Network() string { return "websocket" }
func (a wsAddr) String() string  { return string(a) }

// ServeWebSocket accepts MQTT over WebSocket on the listener. Pass a TLS
// listener for wss.
func (b *Broker) ServeWebSocket(ln net.Listener) error {
	server := &http.Server{
		ReadHeaderTimeout: 10 * time.Second,
		ErrorLog:          b.logger,
		Handler:           http.HandlerFunc(b.handleWebSocket),
	}
	return server.Serve(ln)
}

func (b *Broker) handleWebSocket(w http.ResponseWriter, r *http.Request) {
	ws, err := websocket.Accept(w, r, &websocket.AcceptOptions{
		Subprotocols: []string{"mqtt"},
		// The app may be served from anywhere. Access is by MQTT password, not
		// by cookies a foreign page could borrow.
		InsecureSkipVerify: true,
	})
	if err != nil {
		b.logger.Printf("websocket from %s: %v", r.RemoteAddr, err)
		return
	}
	conn := websocket.NetConn(context.Background(), ws, websocket.MessageBinary)
	b.handleConnection(wsConn{Conn: conn, ws: ws, remote: wsAddr(r.RemoteAddr)})
}
