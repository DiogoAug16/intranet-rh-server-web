#!/usr/bin/env bash
# Falha 3: certificado de cliente revogado. Deixa um laço chamando o /admin a cada 0,2 s, revoga o
# certificado do admin e mede o tempo até a primeira recusa. No fim, emite um certificado novo.
N=3
source "$(dirname "$0")/comum.sh"

pedir_senha_intermediaria
pedir_senha_p12

falha() {
  cd ca
  local serial revogado primeiro_400
  LACO=$(mktemp)
  serial=$(openssl x509 -in clientes/admin.crt -noout -serial | cut -d= -f2)

  secao "Injeção: laço no /admin com o certificado do admin, a cada 0,2 s, e a revogação (de dentro de ca/)"
  rodar 'openssl x509 -in clientes/admin.crt -noout -serial'
  while true; do
    echo "$(date +%T) $(date +%s) $(curl -s -o /dev/null -w '%{http_code}' --cacert raiz/raiz.crt \
      --cert clientes/admin.crt --key clientes/admin.key https://intranet.rh-vertice.lab/admin)"
    sleep 0.2
  done > "$LACO" &
  local pid=$!
  sleep 3
  revogado=$(date +%s)
  rodar './revogar.sh clientes/admin.crt'
  sleep 3
  kill "$pid"
  wait "$pid" 2>/dev/null

  secao "Evidência: respostas do laço (hora, segundos desde 1970, status)"
  echo "(LACO = arquivo temporário com uma linha por requisição)"
  rodar 'awk "{print \$3}" $LACO | uniq -c'
  rodar 'grep " 200$" $LACO | tail -1'
  rodar 'grep " 400$" $LACO | head -1'
  primeiro_400=$(grep ' 400$' "$LACO" | head -1 | cut -d' ' -f2)
  echo
  if [ -n "$primeiro_400" ]; then
    echo "Tempo entre o início da revogação e a primeira recusa: $((primeiro_400 - revogado)) s"
  else
    echo "Nenhuma recusa durante o laço"
  fi
  rm -f "$LACO"

  secao "Correção: certificado novo para o admin (o revogado fica guardado para o reteste)"
  rodar 'cp clientes/admin.crt clientes/admin-revogado.crt'
  rodar 'cp clientes/admin.key clientes/admin-revogado.key'
  rodar './emitir_cliente.sh admin'
  secao "Reteste"
  rodar 'openssl x509 -in clientes/admin.crt -noout -serial -dates'
  rodar 'curl -s -o /dev/null -w "%{http_code}\n" --cacert raiz/raiz.crt --cert clientes/admin.crt --key clientes/admin.key https://intranet.rh-vertice.lab/admin'
  rodar 'curl -s -o /dev/null -w "%{http_code}\n" --cacert raiz/raiz.crt --cert clientes/admin-revogado.crt --key clientes/admin-revogado.key https://intranet.rh-vertice.lab/admin'
  rodar "openssl crl -in intermediaria/crl.pem -noout -text | grep -A1 'Serial Number: $serial'"
  echo
  echo "O navegador ainda tem o admin.p12 revogado: importe o ca/clientes/admin.p12 novo para abrir o /admin."
  cd "$RAIZ"
}

executar_falha
