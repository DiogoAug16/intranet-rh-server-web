#!/usr/bin/env bash
# Etapa 5: nginx em Docker só com TLS 1.3 e as curvas e suítes da ficha, HSTS e mTLS com CRL no
# /admin. Verificação: s_client mostra TLS 1.3; -tls1_2 é recusado; testssl.sh sem desvios da ficha.
N=5
source "$(dirname "$0")/comum.sh"
exigir_etapa_anterior

etapa() {
  # Só acrescenta o /etc/hosts e o app/.env se ainda não estiverem prontos
  if ! grep -q "intranet.rh-vertice.lab" /etc/hosts; then
    rodar 'echo "127.0.0.1 intranet.rh-vertice.lab rh.vertice.lab" | sudo tee -a /etc/hosts'
  fi
  if ! grep -qE "^CHAVE_SESSAO=[0-9a-f]{64}$" app/.env 2>/dev/null; then
    # Gera as chaves sem mostrar os valores na saída
    printf "CHAVE_SESSAO=%s\nCHAVE_MESTRA=%s\n" "$(openssl rand -hex 32)" "$(openssl rand -hex 32)" > app/.env
    echo
    echo "(app/.env criado com chaves novas; os valores não entram na saída)"
  fi
  # Criada aqui, com o dono do usuário; se faltar, o Docker cria como root e a app não escreve nela
  mkdir -p app/dados
  rodar "$COMPOSE up -d --build"
  esperar_app
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -brief </dev/null'
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -tls1_2 </dev/null'
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -groups secp384r1 </dev/null'
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -ciphersuites TLS_CHACHA20_POLY1305_SHA256 </dev/null'
  rodar 'curl -sI --cacert ca/raiz/raiz.crt $URL/ | grep -i strict-transport'
  rodar 'curl -sI http://intranet.rh-vertice.lab/ | head -1'
  rodar 'curl -s http://intranet.rh-vertice.lab/crl/intermediaria.crl | openssl crl -inform DER -noout -issuer -lastupdate -nextupdate'
  rodar 'curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt $URL/admin'
  rodar 'curl -s --cacert ca/raiz/raiz.crt --cert ca/clientes/admin.crt --key ca/clientes/admin.key $URL/admin'
  rodar 'curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt --cert ca/clientes/descartavel.crt --key ca/clientes/descartavel.key $URL/admin'
  rodar "$COMPOSE exec -T nginx touch /etc/nginx/certs/teste"
  # Protocolos, suítes, curvas e forward secrecy: o que a ficha define.
  # Sem o testssl.sh instalado, usa a imagem Docker oficial dele.
  TESTSSL=testssl.sh
  if ! command -v testssl.sh > /dev/null; then
    TESTSSL="docker run --rm --add-host intranet.rh-vertice.lab:host-gateway drwetter/testssl.sh:3.2"
  fi
  RELATORIO=$(mktemp)
  rodar "$TESTSSL --quiet --color 0 -p -s -f -E \$URL | tee $RELATORIO"
}

verificar() {
  local S_CLIENT="openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt"
  conferir "s_client mostra TLS 1.3" '$S_CLIENT -brief </dev/null 2>&1 | grep -q "Protocol version: TLSv1.3"'
  conferir "-tls1_2 é recusado" '! $S_CLIENT -tls1_2 </dev/null'
  conferir "curva secp384r1 e suíte ChaCha20, fora da ficha, recusadas" '! $S_CLIENT -groups secp384r1 </dev/null && ! $S_CLIENT -ciphersuites TLS_CHACHA20_POLY1305_SHA256 </dev/null'
  conferir "testssl.sh: só TLS 1.3 oferecido" 'grep -q "TLS 1.3 *offered" $RELATORIO && ! grep -qE "(SSLv[23]|TLS 1(\.[12])?) +offered" $RELATORIO'
  conferir "testssl.sh: só as suítes da ficha (AES-128-GCM e AES-256-GCM)" 'grep -q "x1301" $RELATORIO && grep -q "x1302" $RELATORIO && [ "$(grep -cE "^ x[0-9a-f]+ " $RELATORIO)" = 2 ]'
  conferir "testssl.sh: só as curvas da ficha (X25519 e P-256)" 'grep "Elliptic curves offered" $RELATORIO | grep -q X25519 && grep "Elliptic curves offered" $RELATORIO | grep -q prime256v1 && [ "$(grep "Elliptic curves offered" $RELATORIO | wc -w)" -eq 5 ]'
  conferir "HSTS ativo" 'curl -sI --cacert ca/raiz/raiz.crt $URL/ | grep -qi "strict-transport-security"'
  conferir "CRL publicada por HTTP" 'curl -sf http://intranet.rh-vertice.lab/crl/intermediaria.crl | openssl crl -inform DER -noout'
  conferir "/admin recusa quem não tem certificado (403)" '[ "$(curl -s -o /dev/null -w "%{http_code}" --cacert ca/raiz/raiz.crt $URL/admin)" = 403 ]'
  conferir "/admin aceita o certificado do admin" 'curl -s --cacert ca/raiz/raiz.crt --cert ca/clientes/admin.crt --key ca/clientes/admin.key $URL/admin | grep -q "Área administrativa"'
  conferir "nginx consulta a CRL: o descartável revogado na etapa 4 é recusado (400)" '[ "$(curl -s -o /dev/null -w "%{http_code}" --cacert ca/raiz/raiz.crt --cert ca/clientes/descartavel.crt --key ca/clientes/descartavel.key $URL/admin)" = 400 ]'
  conferir "chaves em volume somente leitura" '! $COMPOSE exec -T nginx touch /etc/nginx/certs/teste'
  rm -f "$RELATORIO"
}

executar_etapa
