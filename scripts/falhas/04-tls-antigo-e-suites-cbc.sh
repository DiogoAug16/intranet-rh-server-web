#!/usr/bin/env bash
# Falha 4: versões antigas de TLS e suítes CBC. Libera TLS 1.0 a 1.2 com suítes CBC no nginx.conf,
# compara o testssl.sh antes e depois e restaura o arquivo do último commit.
N=4
source "$(dirname "$0")/comum.sh"

exigir_sem_alteracoes servidor/nginx.conf

testssl() {
  rodar 'testssl.sh --quiet --color 0 -p -s https://intranet.rh-vertice.lab'
}

corrigir() {
  rodar 'git restore --source=HEAD servidor/nginx.conf'
  # O git restore grava um arquivo novo, e o contêiner continua preso ao antigo até ser recriado
  rodar 'docker compose up -d --force-recreate nginx'
  esperar_app
}

falha() {
  secao "Antes da injeção"
  testssl
  secao "Injeção: TLS 1.0 a 1.3 e suítes CBC no nginx.conf"
  trocar servidor/nginx.conf "ssl_protocols TLSv1.3;" "ssl_protocols TLSv1 TLSv1.1 TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE-ECDSA-AES128-SHA:ECDHE-ECDSA-AES256-SHA:@SECLEVEL=0;"
  rodar 'git diff servidor/nginx.conf'
  recarregar_nginx
  secao "Evidência"
  testssl
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -tls1_2 -brief </dev/null'
  secao "Correção"
  corrigir
  trap - INT
  secao "Reteste: tudo abaixo do TLS 1.3 volta a ser recusado"
  testssl
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -tls1_2 </dev/null'
}

executar_falha corrigir
