#!/usr/bin/env bash
# Importa o ca/clientes/admin.p12 atual no chaveiro de login do macOS, para o navegador abrir o
# /admin. Tira antes todo "admin" que já esteja lá (o revogado da falha 3, o de uma CA antiga).
# Uso: ./scripts/importar_admin.sh
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v security > /dev/null; then
  echo "Este script é só para macOS. No Windows e no Linux, importe o ca/clientes/admin.p12 pelo gerenciador de certificados."
  exit 1
fi

CHAVEIRO=~/Library/Keychains/login.keychain-db
EDGE="/Applications/Microsoft Edge.app"

# 1. Tira os admin antigos (pela impressão digital, só os que se chamam exatamente "admin")
for hash in $(security find-identity "$CHAVEIRO" | awk '$3 == "\"admin\"" {print $2}' | sort -u); do
  security delete-identity -Z "$hash" "$CHAVEIRO"
  echo "Removido do chaveiro: admin $hash"
done

# 2. O Acesso às Chaves não abre o .p12 do OpenSSL 3: gera uma cópia no formato antigo, com uma senha
#    sorteada só para esta importação, e apaga a cópia no fim
COPIA=$(mktemp -t admin-macos).p12
trap 'rm -f "$COPIA"' EXIT
export SENHA_COPIA=$(openssl rand -hex 16)
openssl pkcs12 -export -inkey ca/clientes/admin.key -in ca/clientes/admin.crt \
  -certfile ca/intermediaria/intermediaria.crt -name admin -passout env:SENHA_COPIA \
  -certpbe PBE-SHA1-3DES -keypbe PBE-SHA1-3DES -macalg sha1 -out "$COPIA"

# 3. Importa; o -T libera o Edge para usar a chave sem perguntar
if [ -d "$EDGE" ]; then
  security import "$COPIA" -k "$CHAVEIRO" -P "$SENHA_COPIA" -T "$EDGE" > /dev/null
else
  security import "$COPIA" -k "$CHAVEIRO" -P "$SENHA_COPIA" > /dev/null
fi

# 4. Confere: o admin do chaveiro tem de ser o do arquivo
esperado=$(openssl x509 -in ca/clientes/admin.crt -noout -fingerprint -sha1 | cut -d= -f2 | tr -d :)
if security find-identity -v "$CHAVEIRO" | grep -q "$esperado \"admin\""; then
  echo "Importado: admin $esperado"
  echo "Feche o navegador por completo (Cmd+Q), abra https://intranet.rh-vertice.lab/admin e escolha admin."
else
  echo "O admin $esperado não apareceu entre as identidades válidas do chaveiro."
  exit 1
fi
