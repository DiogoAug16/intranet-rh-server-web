#!/usr/bin/env bash
# Etapa 2: cria a raiz e a intermediária (Ficha 05: RSA 4096, raiz 12 anos, intermediária 6 anos).
# O OpenSSL pede as senhas das chaves no terminal, a não ser que SENHA_RAIZ e SENHA_INTERMEDIARIA
# já estejam no ambiente (os scripts de scripts/etapas/ pedem antes e exportam).
set -euo pipefail
cd "$(dirname "$0")"

if [ -e raiz/raiz.key ]; then
  echo "A CA já existe. Para recriar, apague ca/raiz e ca/intermediaria."
  exit 1
fi

for ca in raiz intermediaria; do
  mkdir -p $ca/emitidos
  touch $ca/index.txt
  openssl rand -hex 16 > $ca/serial
  echo 1000 > $ca/crlnumber
done

# Raiz: chave com senha e certificado autoassinado (12 anos = 4383 dias)
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:4096 -aes-256-cbc -out raiz/raiz.key ${SENHA_RAIZ:+-pass env:SENHA_RAIZ}
openssl req -config openssl.cnf -new -x509 -key raiz/raiz.key ${SENHA_RAIZ:+-passin env:SENHA_RAIZ} -sha256 -days 4383 \
  -subj "/O=RH Vertice/CN=RH Vertice Raiz" -extensions ext_raiz -out raiz/raiz.crt

# Intermediária: chave com senha, CSR e assinatura da raiz (6 anos = 2191 dias)
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:4096 -aes-256-cbc -out intermediaria/intermediaria.key \
  ${SENHA_INTERMEDIARIA:+-pass env:SENHA_INTERMEDIARIA}
openssl req -config openssl.cnf -new -key intermediaria/intermediaria.key ${SENHA_INTERMEDIARIA:+-passin env:SENHA_INTERMEDIARIA} \
  -subj "/O=RH Vertice/CN=RH Vertice Intermediaria" -out intermediaria/intermediaria.csr
openssl ca -config openssl.cnf -name ca_raiz ${SENHA_RAIZ:+-passin env:SENHA_RAIZ} -batch -notext -days 2191 -extensions ext_intermediaria \
  -in intermediaria/intermediaria.csr -out intermediaria/intermediaria.crt

# CRL da raiz: só muda se a intermediária for revogada
openssl ca -config openssl.cnf -name ca_raiz ${SENHA_RAIZ:+-passin env:SENHA_RAIZ} -gencrl -out raiz/crl.pem

# CAs em que o nginx confia para validar o certificado do administrador
mkdir -p ../servidor/certs
cat intermediaria/intermediaria.crt raiz/raiz.crt > ../servidor/certs/cas.pem

./gerar_crl.sh
