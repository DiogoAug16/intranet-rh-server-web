#!/usr/bin/env bash
# Etapa 4: gera a CRL da intermediária e copia as CRLs para o servidor.
# Rodar depois de cada revogação e antes de a CRL vencer (7 dias, ver openssl.cnf).
set -euo pipefail
cd "$(dirname "$0")"
DESTINO=../servidor/certs
mkdir -p $DESTINO/crl

openssl ca -config openssl.cnf -name ca_intermediaria ${SENHA_INTERMEDIARIA:+-passin env:SENHA_INTERMEDIARIA} -gencrl -out intermediaria/crl.pem

# O nginx precisa das duas CRLs para validar a cadeia inteira do cliente
cat intermediaria/crl.pem raiz/crl.pem > $DESTINO/crl.pem

# Cópia em DER servida por HTTP nas URLs do CRL Distribution Points
openssl crl -in raiz/crl.pem -outform DER -out $DESTINO/crl/raiz.crl
openssl crl -in intermediaria/crl.pem -outform DER -out $DESTINO/crl/intermediaria.crl
