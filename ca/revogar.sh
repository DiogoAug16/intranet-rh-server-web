#!/usr/bin/env bash
# Revoga um certificado emitido pela intermediária, publica a CRL nova e recarrega o nginx.
# Uso: ./revogar.sh clientes/admin.crt
set -euo pipefail
cd "$(dirname "$0")"
CERT=${1:?informe o certificado, ex.: ./revogar.sh clientes/admin.crt}

openssl ca -config openssl.cnf -name ca_intermediaria ${SENHA_INTERMEDIARIA:+-passin env:SENHA_INTERMEDIARIA} -revoke "$CERT"
./gerar_crl.sh
echo "CRL publicada às $(date '+%H:%M:%S')"

# No macOS e no Windows, o contêiner leva um instante para ver a CRL nova; até lá, o reload falha
for _ in 1 2 3 4 5; do
  if docker compose exec -T nginx nginx -s reload 2>/dev/null; then
    echo "nginx recarregado às $(date '+%H:%M:%S')"
    exit 0
  fi
  sleep 1
done
echo "O reload do nginx falhou. Se ele estiver no ar, rode: docker compose exec nginx nginx -s reload"
