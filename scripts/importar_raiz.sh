#!/usr/bin/env bash
# Troca a "RH Vertice Raiz" do chaveiro do sistema do macOS pela ca/raiz/raiz.crt atual. Depois de
# recriar a CA (limpar.sh e a etapa 2), o navegador com a raiz antiga recusa o site com
# NET::ERR_CERT_AUTHORITY_INVALID. Pede a senha do macOS.
# Uso: ./scripts/importar_raiz.sh
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v security > /dev/null; then
  echo "Este script é só para macOS. No Linux e no Windows, veja docs/instalacao_e_uso.md, Instalar a raiz pelo terminal."
  exit 1
fi

SISTEMA=/Library/Keychains/System.keychain
atual=$(openssl x509 -in ca/raiz/raiz.crt -noout -fingerprint -sha256 | cut -d= -f2 | tr -d :)

# 1. Tira as raízes antigas com o mesmo nome; a atual fica, se já estiver lá
for hash in $(security find-certificate -a -Z -c "RH Vertice Raiz" "$SISTEMA" | awk '/SHA-256/ {print $NF}'); do
  if [ "$hash" != "$atual" ]; then
    sudo security delete-certificate -Z "$hash" "$SISTEMA"
    echo "Removida do chaveiro: RH Vertice Raiz $hash"
  fi
done

# 2. Instala a atual como raiz confiável, se ainda não estiver
if security find-certificate -a -Z -c "RH Vertice Raiz" "$SISTEMA" | grep -q "SHA-256 hash: $atual"; then
  echo "A raiz atual já estava instalada: $atual"
else
  sudo security add-trusted-cert -d -r trustRoot -k "$SISTEMA" ca/raiz/raiz.crt
  echo "Instalada: RH Vertice Raiz $atual"
fi

# 3. Confere que o macOS confia na raiz do arquivo
security verify-cert -c ca/raiz/raiz.crt > /dev/null
echo "Feche o navegador por completo (Cmd+Q) e abra https://intranet.rh-vertice.lab."
