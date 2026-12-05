#!/usr/bin/env bash
# Revoga um certificado emitido pela intermediária, publica a CRL nova e recarrega o nginx.
# Uso: ./revogar.sh clientes/admin.crt
set -euo pipefail
cd "$(dirname "$0")"
CERT=${1:?informe o certificado, ex.: ./revogar.sh clientes/admin.crt}

openssl ca -config openssl.cnf -name ca_intermediaria ${SENHA_INTERMEDIARIA:+-passin env:SENHA_INTERMEDIARIA} -revoke "$CERT"
./gerar_crl.sh
echo "CRL publicada às $(date '+%H:%M:%S')"

docker compose exec nginx nginx -s reload \
  && echo "nginx recarregado às $(date '+%H:%M:%S')" \
  || echo "nginx não está rodando; a CRL nova vale na próxima subida"
