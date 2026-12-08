#!/usr/bin/env bash
# Etapa 3: certificado do servidor (ECDSA P-256, 180 dias, SANs da ficha) e do admin (clientAuth,
# 60 dias, em .p12). Verificação: openssl verify aceita a cadeia; os SANs conferem com a ficha.
N=3
source "$(dirname "$0")/comum.sh"
exigir_etapa_anterior

pedir_senha SENHA_INTERMEDIARIA "da CA intermediária (a mesma da etapa 2)"
pedir_senha SENHA_P12 "nova do admin.p12 (para importar no navegador)"

etapa() {
  rodar './ca/emitir_servidor.sh'
  rodar './ca/emitir_cliente.sh admin'
  rodar 'openssl x509 -in ca/intermediaria/servidor.crt -noout -subject -issuer -dates -ext subjectAltName,keyUsage,extendedKeyUsage,crlDistributionPoints'
  rodar 'openssl x509 -in ca/intermediaria/servidor.crt -noout -text | grep -E "Public-Key|ASN1 OID|Signature Algorithm"'
  rodar 'openssl x509 -in ca/clientes/admin.crt -noout -subject -dates -ext extendedKeyUsage'
  rodar "openssl pkcs12 -in ca/clientes/admin.p12 -noout -info ${SENHA_P12:+-passin env:SENHA_P12}"
  rodar 'openssl verify -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt ca/intermediaria/servidor.crt ca/clientes/admin.crt'
  rodar 'openssl crl2pkcs7 -nocrl -certfile servidor/certs/cadeia.pem | openssl pkcs7 -print_certs -noout'
}

verificar() {
  conferir "SANs do servidor iguais aos da ficha" 'openssl x509 -in ca/intermediaria/servidor.crt -noout -ext subjectAltName | grep -qF "DNS:intranet.rh-vertice.lab, DNS:rh.vertice.lab, DNS:localhost"'
  conferir "servidor e admin em ECDSA P-256" 'openssl x509 -in ca/intermediaria/servidor.crt -noout -text | grep -q "ASN1 OID: prime256v1" && openssl x509 -in ca/clientes/admin.crt -noout -text | grep -q "ASN1 OID: prime256v1"'
  conferir "servidor com serverAuth e admin com clientAuth" 'openssl x509 -in ca/intermediaria/servidor.crt -noout -ext extendedKeyUsage | grep -q "Server Authentication" && openssl x509 -in ca/clientes/admin.crt -noout -ext extendedKeyUsage | grep -q "Client Authentication"'
  conferir "servidor com 180 dias e admin com 60 dias" '[ "$(validade ca/intermediaria/servidor.crt)" = 180 ] && [ "$(validade ca/clientes/admin.crt)" = 60 ]'
  conferir "openssl verify aceita a cadeia do servidor e do admin" '[ "$(openssl verify -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt ca/intermediaria/servidor.crt ca/clientes/admin.crt | grep -c ": OK")" = 2 ]'
  conferir "cadeia.pem com servidor + intermediária" '[ "$(grep -c "BEGIN CERTIFICATE" servidor/certs/cadeia.pem)" = 2 ]'
  conferir "admin.p12 protegido por senha" 'openssl pkcs12 -in ca/clientes/admin.p12 -noout -passin pass: </dev/null; [ $? -ne 0 ]'
}

executar_etapa
