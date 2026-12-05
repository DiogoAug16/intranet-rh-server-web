#!/usr/bin/env bash
# Etapa 3.1: certificado do servidor (ECDSA P-256, 180 dias, SANs da Ficha 05).
set -euo pipefail
cd "$(dirname "$0")"
DESTINO=../servidor/certs
mkdir -p $DESTINO

openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out $DESTINO/servidor.key
chmod 600 $DESTINO/servidor.key

openssl req -config openssl.cnf -new -key $DESTINO/servidor.key -subj "/O=RH Vertice/CN=intranet.rh-vertice.lab" \
  -addext "subjectAltName=DNS:intranet.rh-vertice.lab,DNS:rh.vertice.lab,DNS:localhost" \
  -out intermediaria/servidor.csr

openssl ca -config openssl.cnf -name ca_intermediaria ${SENHA_INTERMEDIARIA:+-passin env:SENHA_INTERMEDIARIA} -batch -notext -days 180 -extensions ext_servidor \
  -in intermediaria/servidor.csr -out intermediaria/servidor.crt

# Cadeia enviada pelo nginx: servidor + intermediária (a raiz já está instalada no cliente)
cat intermediaria/servidor.crt intermediaria/intermediaria.crt > $DESTINO/cadeia.pem
