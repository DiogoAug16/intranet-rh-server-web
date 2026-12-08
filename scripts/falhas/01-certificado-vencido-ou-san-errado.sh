#!/usr/bin/env bash
# Falha 1: certificado vencido ou SAN errado. Troca a cadeia do nginx por um certificado vencido e
# depois por um com SAN errado, mostra o erro no curl e no s_client e volta a cadeia da etapa 3.
# Depois de cada injeção, pausa até um Enter para mostrar o erro no navegador.
N=1
source "$(dirname "$0")/comum.sh"

pedir_senha_intermediaria

testar_cliente_tls() {
  rodar 'curl -sS --cacert raiz/raiz.crt https://intranet.rh-vertice.lab'
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile raiz/raiz.crt -verify_hostname intranet.rh-vertice.lab -verify_return_error </dev/null'
}

falha() {
  cd ca
  secao "Injeção 1a: certificado vencido, com a mesma chave do servidor (de dentro de ca/)"
  rodar 'openssl req -config openssl.cnf -new -key ../servidor/certs/servidor.key -subj "/CN=intranet.rh-vertice.lab" -addext "subjectAltName=DNS:intranet.rh-vertice.lab,DNS:rh.vertice.lab,DNS:localhost" -out intermediaria/vencido.csr'
  rodar 'openssl ca -config openssl.cnf -name ca_intermediaria -passin env:SENHA_INTERMEDIARIA -batch -notext -extensions ext_servidor -startdate 20250101000000Z -enddate 20250201000000Z -in intermediaria/vencido.csr -out intermediaria/vencido.crt'
  rodar 'cat intermediaria/vencido.crt intermediaria/intermediaria.crt > ../servidor/certs/cadeia.pem'
  recarregar_nginx
  secao "Evidência 1a: o cliente recusa o certificado vencido"
  testar_cliente_tls
  pausar "Feche o navegador (Cmd+Q) e abra https://intranet.rh-vertice.lab: deve mostrar NET::ERR_CERT_DATE_INVALID"

  secao "Injeção 1b: certificado válido, mas emitido para outro nome"
  rodar 'openssl req -config openssl.cnf -new -key ../servidor/certs/servidor.key -subj "/CN=intranet.rh-vertice.lab" -addext "subjectAltName=DNS:outro.rh-vertice.lab" -out intermediaria/san_errado.csr'
  rodar 'openssl ca -config openssl.cnf -name ca_intermediaria -passin env:SENHA_INTERMEDIARIA -batch -notext -days 180 -extensions ext_servidor -in intermediaria/san_errado.csr -out intermediaria/san_errado.crt'
  rodar 'cat intermediaria/san_errado.crt intermediaria/intermediaria.crt > ../servidor/certs/cadeia.pem'
  recarregar_nginx
  secao "Evidência 1b: o cliente recusa o SAN errado"
  testar_cliente_tls
  pausar "Feche o navegador (Cmd+Q) e abra https://intranet.rh-vertice.lab: deve mostrar NET::ERR_CERT_COMMON_NAME_INVALID"

  secao "Correção: cadeia de volta ao certificado da etapa 3"
  corrigir_cadeia
  trap - INT
  secao "Reteste"
  rodar 'curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt https://intranet.rh-vertice.lab'
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -verify_hostname intranet.rh-vertice.lab -verify_return_error -brief </dev/null'
}

executar_falha corrigir_cadeia
