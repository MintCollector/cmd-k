#!/bin/bash
# Creates the "CmdK Release Signing" identity, once, on the Mac that publishes releases.
# Users' Accessibility grant is keyed to this certificate: every release must be signed with it,
# or each user has to grant Accessibility again. Back up the keychain file and its password.
#
# The identity lives in its own keychain (cmdk-release.keychain-db) with a random password, kept in
# the login keychain, so release.sh can unlock it and codesign can use the key without a prompt
# (which a remote or headless session can't answer).
# Run via: make release-cert
set -euo pipefail

NAME="CmdK Release Signing"
KEYCHAIN="$HOME/Library/Keychains/cmdk-release.keychain-db"
SERVICE="cmdk-release-keychain"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

if [ -e "$KEYCHAIN" ]; then
    echo "$KEYCHAIN already exists. Nothing to do."
    exit 0
fi

PASS="$(openssl rand -hex 24)"
security add-generic-password -U -a "$USER" -s "$SERVICE" -w "$PASS" -T /usr/bin/security
security create-keychain -p "$PASS" "$KEYCHAIN"
security set-keychain-settings "$KEYCHAIN"   # no auto-lock timeout
security unlock-keychain -p "$PASS" "$KEYCHAIN"

cat > "$WORK/openssl.cnf" <<CNF
[ req ]
distinguished_name = dn
x509_extensions    = ext
prompt             = no
[ dn ]
CN = $NAME
[ ext ]
basicConstraints       = critical,CA:false
keyUsage               = critical,digitalSignature
extendedKeyUsage       = critical,codeSigning
subjectKeyIdentifier   = hash
CNF

openssl req -x509 -newkey rsa:2048 -sha256 -days 3650 -nodes \
    -keyout "$WORK/key.pem" -out "$WORK/cert.pem" -config "$WORK/openssl.cnf" 2>/dev/null
# -legacy: Apple's Security framework can't read OpenSSL 3's default PKCS#12 encoding.
openssl pkcs12 -export -legacy -out "$WORK/identity.p12" -inkey "$WORK/key.pem" -in "$WORK/cert.pem" \
    -name "$NAME" -passout pass:temp 2>/dev/null
security import "$WORK/identity.p12" -k "$KEYCHAIN" -P temp -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$PASS" "$KEYCHAIN" >/dev/null

security find-identity -p codesigning "$KEYCHAIN" | grep -qF "\"$NAME\"" && echo "Ready: $NAME in $KEYCHAIN"
