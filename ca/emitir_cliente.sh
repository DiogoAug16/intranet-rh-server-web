#!/usr/bin/env bash
# Etapa 3.2: certificado de cliente para o mTLS do /admin (ECDSA P-256, 60 dias).
# Uso: ./emitir_cliente.sh admin
set -euo pipefail
cd "$(dirname "$0")"
NOME=${1:?informe o nome do cliente, ex.: ./emitir_cliente.sh admin}
mkdir -p clientes

# Máquina do usuário: a chave é gerada aqui e só a CSR vai para a CA
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out clientes/$NOME.key
chmod 600 clientes/$NOME.key
openssl req -config openssl.cnf -new -key clientes/$NOME.key -subj "/O=RH Vertice/CN=$NOME" -out clientes/$NOME.csr

# CA: assina a CSR como clientAuth
openssl ca -config openssl.cnf -name ca_intermediaria ${SENHA_INTERMEDIARIA:+-passin env:SENHA_INTERMEDIARIA} -batch -notext -days 60 -extensions ext_cliente \
  -in clientes/$NOME.csr -out clientes/$NOME.crt

# Máquina do usuário: chave + certificado num PKCS#12 com senha, para importar no navegador
openssl pkcs12 -export -inkey clientes/$NOME.key -in clientes/$NOME.crt \
  -certfile intermediaria/intermediaria.crt -name "$NOME" -out clientes/$NOME.p12 ${SENHA_P12:+-passout env:SENHA_P12}
