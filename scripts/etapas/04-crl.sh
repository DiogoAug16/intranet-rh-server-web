#!/usr/bin/env bash
# Etapa 4: CRL. Emite um certificado descartável, revoga e publica a CRL nova.
# Verificação: openssl crl -text lista o certificado revogado.
N=4
source "$(dirname "$0")/comum.sh"
exigir_etapa_anterior

pedir_senha SENHA_INTERMEDIARIA "da CA intermediária (a mesma da etapa 2)"
pedir_senha SENHA_P12 "nova do descartavel.p12"

etapa() {
  rodar './ca/emitir_cliente.sh descartavel'
  rodar 'openssl x509 -in ca/clientes/descartavel.crt -noout -serial'
  rodar './ca/revogar.sh clientes/descartavel.crt'
  rodar 'openssl crl -in ca/intermediaria/crl.pem -noout -text'
  rodar 'openssl verify -crl_check -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt -CRLfile ca/intermediaria/crl.pem ca/clientes/descartavel.crt'
}

verificar() {
  SERIAL=$(openssl x509 -in ca/clientes/descartavel.crt -noout -serial | cut -d= -f2)
  conferir "openssl crl -text lista o descartável revogado ($SERIAL)" 'openssl crl -in ca/intermediaria/crl.pem -noout -text | grep -q "Serial Number: $SERIAL"'
  conferir "openssl verify recusa o descartável" 'openssl verify -crl_check -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt -CRLfile ca/intermediaria/crl.pem ca/clientes/descartavel.crt 2>&1 | grep -q "certificate revoked"'
  conferir "CRL da intermediária vale 7 dias" '[ "$(dias_entre "$(openssl crl -in ca/intermediaria/crl.pem -noout -lastupdate | cut -d= -f2)" "$(openssl crl -in ca/intermediaria/crl.pem -noout -nextupdate | cut -d= -f2)")" = 7 ]'
  conferir "certificados apontam a CRL no CRL Distribution Points" 'openssl x509 -in ca/intermediaria/servidor.crt -noout -ext crlDistributionPoints | grep -q "crl/intermediaria.crl"'
}

executar_etapa
