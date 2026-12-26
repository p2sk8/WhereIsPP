#!/usr/bin/env bash
# Makes one self-signed certificate in your login keychain, used only to sign WhereIsPP on this Mac.
# With the same certificate, macOS can see that a new build is still the same app, so a permission
# such as Accessibility should not have to be given again after every build.
# The private key is made here, moved into the keychain, and never kept as a file.
set -euo pipefail

NAME="WhereIsPP Local Signing"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-certificate -c "$NAME" "$KEYCHAIN" >/dev/null 2>&1; then
    echo "\"$NAME\" is already in your login keychain. Nothing was changed."
    exit 0
fi

umask 077
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

cat > "$WORK_DIR/cert.conf" <<EOF
[req]
distinguished_name = name
x509_extensions = extensions
prompt = no
[name]
CN = $NAME
[extensions]
basicConstraints = critical, CA:FALSE
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
EOF

# The password only protects the file for the moment between these commands.
/usr/bin/openssl rand -hex 24 > "$WORK_DIR/password"
/usr/bin/openssl req -x509 -newkey rsa:2048 -sha256 -nodes -days 3650 -config "$WORK_DIR/cert.conf" \
    -keyout "$WORK_DIR/key.pem" -out "$WORK_DIR/cert.pem" 2>/dev/null
/usr/bin/openssl pkcs12 -export -name "$NAME" -inkey "$WORK_DIR/key.pem" -in "$WORK_DIR/cert.pem" \
    -out "$WORK_DIR/identity.p12" -passout "file:$WORK_DIR/password"

# -x: the key cannot be taken out of the keychain again. -T: only codesign may ask to use it.
security import "$WORK_DIR/identity.p12" -k "$KEYCHAIN" -f pkcs12 -x \
    -P "$(cat "$WORK_DIR/password")" -T /usr/bin/codesign >/dev/null

echo "Made \"$NAME\" in your login keychain."
echo "The first time it signs, macOS asks for your Mac password. Choose Always Allow."
