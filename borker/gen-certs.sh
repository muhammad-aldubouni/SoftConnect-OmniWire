#!/bin/bash
# Generate self-signed TLS certificates for the MQTTS broker.
# These are suitable for development and testing.

set -e

HOST="${1:?usage: ./gen-certs.sh <server IP or domain> [days for the server certificate]}"
DAYS="${2:-3650}"
if [[ "$HOST" =~ ^[0-9.]+$ || "$HOST" == *:* ]]; then
    # Listed as a name too: some boards (Pico W) read only the names.
    SAN=$'IP.3 = '"$HOST"$'\nDNS.3'
else
    SAN="DNS.3"
fi

CERT_DIR="certs"
mkdir -p "$CERT_DIR"

echo "Generating self-signed CA and server certificates..."

# Keep an existing CA: devices already hold its ca.crt.
if [[ ! -e "$CERT_DIR/ca.key" && ! -e "$CERT_DIR/ca.crt" ]]; then
    openssl genrsa -out "$CERT_DIR/ca.key" 4096
    openssl req -new -x509 -days 3650 -key "$CERT_DIR/ca.key" \
        -out "$CERT_DIR/ca.crt" \
        -addext "keyUsage=critical,keyCertSign,cRLSign" \
        -subj "/C=US/ST=Dev/L=Dev/O=MQTTS-Broker/CN=MQTTS-CA"
elif [[ ! -e "$CERT_DIR/ca.key" || ! -e "$CERT_DIR/ca.crt" ]]; then
    echo "Only one of ca.key and ca.crt is in $CERT_DIR/. Restore the other first." >&2
    exit 1
else
    echo "Reusing the existing CA."
fi

# Generate server key
openssl genrsa -out "$CERT_DIR/server.key" 2048

# Generate server CSR with SANs
cat > "$CERT_DIR/server-ext.cnf" <<EOF
[req]
distinguished_name = req_dn
req_extensions = v3_req
prompt = no

[req_dn]
C = US
ST = Dev
L = Dev
O = MQTTS-Broker
CN = localhost

[v3_req]
subjectAltName = @alt_names

[server_cert]
subjectAltName = @alt_names
basicConstraints = CA:FALSE
keyUsage = critical,digitalSignature,keyEncipherment
extendedKeyUsage = serverAuth
authorityKeyIdentifier = keyid

[alt_names]
DNS.1 = localhost
DNS.2 = *.local
IP.1 = 127.0.0.1
IP.2 = ::1
$SAN = $HOST
EOF

openssl req -new -key "$CERT_DIR/server.key" \
    -out "$CERT_DIR/server.csr" \
    -config "$CERT_DIR/server-ext.cnf"

# Sign server certificate with CA
openssl x509 -req -days "$DAYS" \
    -in "$CERT_DIR/server.csr" \
    -CA "$CERT_DIR/ca.crt" -CAkey "$CERT_DIR/ca.key" \
    -CAcreateserial \
    -out "$CERT_DIR/server.crt" \
    -extfile "$CERT_DIR/server-ext.cnf" \
    -extensions server_cert

chmod 600 "$CERT_DIR/ca.key" "$CERT_DIR/server.key"

# Cleanup CSR
rm -f "$CERT_DIR/server.csr" "$CERT_DIR/server-ext.cnf" "$CERT_DIR/ca.srl"

echo ""
echo "✅ Certificates generated in ./$CERT_DIR/"
echo "   CA cert:     $CERT_DIR/ca.crt"
echo "   Server cert: $CERT_DIR/server.crt"
echo "   Server key:  $CERT_DIR/server.key"
echo ""
echo "Use ca.crt on clients to verify the server certificate."

