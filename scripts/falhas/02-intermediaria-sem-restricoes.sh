#!/usr/bin/env bash
# Falha 2: intermediária sem pathLen e sem keyUsage. Cria uma intermediária só com CA:TRUE, emite
# por ela o certificado do servidor e compara a validação comum, a estrita, o curl, o s_client e o
# Python (falhas/falha2_cliente.py).
N=2
source "$(dirname "$0")/comum.sh"

pedir_senha_raiz

falha() {
  cd ca
  secao "Injeção: intermediária só com CA:TRUE, sem pathlen e sem keyUsage (de dentro de ca/)"
  rodar 'openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:4096 -out intermediaria/fraca.key'
  rodar 'openssl req -config openssl.cnf -new -key intermediaria/fraca.key -subj "/CN=Intermediaria Fraca" -out intermediaria/fraca.csr'
  rodar 'openssl ca -config openssl.cnf -name ca_raiz -passin env:SENHA_RAIZ -batch -notext -days 365 -extfile <(echo "basicConstraints=CA:TRUE") -in intermediaria/fraca.csr -out intermediaria/fraca.crt'
  rodar 'openssl x509 -in intermediaria/fraca.crt -noout -ext basicConstraints,keyUsage'
  rodar 'openssl x509 -req -in intermediaria/servidor.csr -CA intermediaria/fraca.crt -CAkey intermediaria/fraca.key -days 180 -copy_extensions copy -extfile <(echo "extendedKeyUsage=serverAuth") -out intermediaria/servidor_fraca.crt'
  secao "Evidência: validação comum, validação estrita e curl"
  rodar 'openssl verify -CAfile raiz/raiz.crt -untrusted intermediaria/fraca.crt intermediaria/servidor_fraca.crt'
  rodar 'openssl verify -x509_strict -CAfile raiz/raiz.crt -untrusted intermediaria/fraca.crt intermediaria/servidor_fraca.crt'
  rodar 'cat intermediaria/servidor_fraca.crt intermediaria/fraca.crt > ../servidor/certs/cadeia.pem'
  recarregar_nginx
  rodar 'openssl x509 -in ../servidor/certs/cadeia.pem -noout -issuer'
  rodar 'curl -s --cacert raiz/raiz.crt https://intranet.rh-vertice.lab | grep "<title>"'
  secao "Evidência: a mesma conexão, com validação comum e estrita (s_client e Python)"
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile raiz/raiz.crt -verify_return_error -brief </dev/null 2>&1 | grep -E "Verification|verify error"'
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile raiz/raiz.crt -x509_strict -verify_return_error -brief </dev/null 2>&1 | grep -E "Verification|verify error"'
  rodar 'python3 ../falhas/falha2_cliente.py'
  pausar "Feche o navegador (Cmd+Q), abra https://intranet.rh-vertice.lab e veja o certificado pelo cadeado: a cadeia passa pela Intermediaria Fraca, sem limite de CAs abaixo e sem Uso da chave"

  secao "Correção: cadeia de volta à intermediária com restrições"
  corrigir_cadeia
  trap - INT
  secao "Reteste"
  rodar 'openssl x509 -in servidor/certs/cadeia.pem -noout -issuer'
  rodar 'openssl verify -x509_strict -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt ca/intermediaria/servidor.crt'
  rodar 'curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt https://intranet.rh-vertice.lab'
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -x509_strict -verify_return_error -brief </dev/null 2>&1 | grep -E "CONNECTION|Peer certificate|Verification"'
}

executar_falha corrigir_cadeia
