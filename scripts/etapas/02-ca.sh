#!/usr/bin/env bash
# Etapa 2: CA raiz e intermediária (RSA 4096, raiz 12 anos, intermediária 6 anos, pathlen:0).
# Verificação: openssl x509 -text mostra as extensões; openssl verify valida a intermediária.
N=2
source "$(dirname "$0")/comum.sh"
exigir_etapa_anterior

pedir_senha SENHA_RAIZ "nova da CA raiz (cifra a raiz.key)"
pedir_senha SENHA_INTERMEDIARIA "nova da CA intermediária (cifra a intermediaria.key)"

etapa() {
  rodar './ca/criar_ca.sh'
  rodar 'head -1 ca/raiz/raiz.key ca/intermediaria/intermediaria.key'
  rodar 'openssl x509 -in ca/raiz/raiz.crt -noout -text'
  rodar 'openssl x509 -in ca/intermediaria/intermediaria.crt -noout -text'
  rodar 'openssl verify -CAfile ca/raiz/raiz.crt ca/intermediaria/intermediaria.crt'
  rodar 'ls servidor/certs'
}

verificar() {
  conferir "raiz com CA:TRUE, keyCertSign e cRLSign" 'openssl x509 -in ca/raiz/raiz.crt -noout -ext basicConstraints | grep -q "CA:TRUE" && openssl x509 -in ca/raiz/raiz.crt -noout -ext keyUsage | grep -q "Certificate Sign, CRL Sign"'
  conferir "intermediária com CA:TRUE, pathlen:0, keyCertSign e cRLSign" 'openssl x509 -in ca/intermediaria/intermediaria.crt -noout -ext basicConstraints | grep -q "CA:TRUE, pathlen:0" && openssl x509 -in ca/intermediaria/intermediaria.crt -noout -ext keyUsage | grep -q "Certificate Sign, CRL Sign"'
  conferir "raiz e intermediária em RSA 4096" 'openssl x509 -in ca/raiz/raiz.crt -noout -text | grep -q "Public-Key: (4096 bit)" && openssl x509 -in ca/intermediaria/intermediaria.crt -noout -text | grep -q "Public-Key: (4096 bit)"'
  conferir "raiz com 12 anos (4383 dias)" '[ "$(validade ca/raiz/raiz.crt)" = 4383 ]'
  conferir "intermediária com 6 anos (2191 dias)" '[ "$(validade ca/intermediaria/intermediaria.crt)" = 2191 ]'
  conferir "chaves das CAs cifradas com senha" 'head -1 ca/raiz/raiz.key | grep -q ENCRYPTED && head -1 ca/intermediaria/intermediaria.key | grep -q ENCRYPTED'
  conferir "openssl verify valida a intermediária" 'openssl verify -CAfile ca/raiz/raiz.crt ca/intermediaria/intermediaria.crt | grep -q ": OK"'
  conferir "chave da raiz fora de servidor/" '! ls servidor/certs | grep -q raiz.key'
}

executar_etapa
