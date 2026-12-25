#!/bin/zsh
# Makes a free certificate for signing Gilbert on this Mac, and puts it in your login
# keychain. macOS then sees every build as the same app, so its permissions are kept.
#
# It's only for this Mac: it doesn't make the app trusted anywhere else.
# To remove it, open Keychain Access and delete "Gilbert Local Signing".
set -euo pipefail

name="Gilbert Local Signing"
if security find-certificate -c "$name" >/dev/null 2>&1; then
    echo "The certificate already exists."
    exit
fi

folder=$(mktemp -d)
trap 'rm -rf "$folder"' EXIT
umask 077
password=$(/usr/bin/openssl rand -hex 16)
cat > "$folder/request.cnf" <<END
[req]
distinguished_name = name
x509_extensions = signing
prompt = no
[name]
CN = $name
[signing]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
END
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$folder/request.cnf" \
    -keyout "$folder/key.pem" -out "$folder/certificate.pem" 2>/dev/null
/usr/bin/openssl pkcs12 -export -name "$name" -inkey "$folder/key.pem" \
    -in "$folder/certificate.pem" -out "$folder/both.p12" -passout "pass:$password"
# -x: the key can't be copied out again. -T: only codesign may use it without asking.
security import "$folder/both.p12" -P "$password" -x -T /usr/bin/codesign >/dev/null
echo "Made the certificate \"$name\"."
