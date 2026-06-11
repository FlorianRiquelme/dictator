#!/bin/bash
# Forges the Royal Seal: a personal, self-signed code-signing certificate
# named "Dictator Dev" in your login keychain.
#
# Why this exists: macOS ties Microphone/Accessibility grants to the app's
# code signature. Ad-hoc signatures change on every rebuild, so the grants
# break each time. A stable local identity makes them survive rebuilds.
#
# What this does NOT do — read and verify, this script is meant to be audited:
#   - Nothing is downloaded and nothing leaves your machine.
#   - No sudo. Only your login keychain is touched.
#   - The certificate is self-signed and trusted for CODE SIGNING ONLY,
#     on this machine only. It cannot impersonate websites or other apps.
#   - The private key is generated here, imported, and the temp files deleted.
#
# Expect up to two system prompts:
#   1. Your login password when trust is granted (add-trusted-cert).
#   2. "codesign wants to sign using key..." on first build — click Always Allow.
set -euo pipefail

IDENTITY="Dictator Dev"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-identity -v -p codesigning | grep -q "$IDENTITY"; then
    echo "The Royal Seal already exists. Nothing to forge."
    exit 0
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

echo "Forging the Royal Seal (self-signed code-signing certificate '$IDENTITY')..."

# Config-file form instead of -addext: works on both Apple's LibreSSL
# and Homebrew's OpenSSL 3.
/usr/bin/openssl req -x509 -newkey rsa:2048 -days 3650 -nodes \
    -keyout "$TMP/key.pem" -out "$TMP/cert.pem" \
    -subj "/CN=$IDENTITY" \
    -config <(printf '[req]\ndistinguished_name=dn\nx509_extensions=ext\n[dn]\n[ext]\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=critical,codeSigning\n') \
    2>/dev/null

# Bundle key + cert as p12 for keychain import. OpenSSL 3 needs -legacy or
# `security import` fails with "MAC verification failed"; LibreSSL doesn't
# know the flag but uses the legacy algorithms by default. Try, then fall back.
PASS="dictator-seal"
if ! /usr/bin/openssl pkcs12 -export -legacy -out "$TMP/seal.p12" \
        -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -passout "pass:$PASS" 2>/dev/null; then
    /usr/bin/openssl pkcs12 -export -out "$TMP/seal.p12" \
        -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -passout "pass:$PASS"
fi

# Import the key+cert and allow codesign to use the key.
security import "$TMP/seal.p12" -k "$KEYCHAIN" -P "$PASS" -T /usr/bin/codesign

# Trust the certificate for code signing (login-keychain scope, no sudo).
# macOS asks for your login password here — that is expected.
echo "macOS will now ask for your login password to trust the seal."
security add-trusted-cert -p codeSign -k "$KEYCHAIN" "$TMP/cert.pem"

echo "The Royal Seal is forged. Builds will be signed as '$IDENTITY'."
