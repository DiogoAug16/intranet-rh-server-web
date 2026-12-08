#!/usr/bin/env bash
# Etapa 8: dados em repouso. Envia um contracheque, mostra o .bin ilegível no disco e altera um bit.
# Verificação: um byte alterado faz o download falhar; o conteúdo em disco é ilegível.
N=8
source "$(dirname "$0")/comum.sh"
exigir_etapa_anterior

etapa() {
  BIN=app/dados/arquivos/teste1/contracheque.txt.bin
  echo
  echo "# BIN=$BIN"
  rodar 'curl -s -o /dev/null -c $SESSAO --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login'
  rodar 'printf "Contracheque sintetico de teste1: 5000 reais" > /tmp/contracheque.txt'
  rodar 'curl -s -o /dev/null -w "upload: %{http_code}\n" -b $SESSAO --cacert ca/raiz/raiz.crt -F "arquivo=@/tmp/contracheque.txt" $URL/upload'
  rodar 'xxd $BIN | head -5'
  rodar 'grep -c "Contracheque" $BIN'
  rodar 'cp $BIN /tmp/primeiro.bin'
  rodar 'curl -s -o /dev/null -b $SESSAO --cacert ca/raiz/raiz.crt -F "arquivo=@/tmp/contracheque.txt" $URL/upload'
  rodar 'cmp /tmp/primeiro.bin $BIN'
  rodar 'curl -s -b $SESSAO --cacert ca/raiz/raiz.crt $URL/download/contracheque.txt; echo'
  rodar 'inverter_ultimo_bit $BIN'
  rodar 'curl -s -w "\nstatus: %{http_code}\n" -b $SESSAO --cacert ca/raiz/raiz.crt $URL/download/contracheque.txt | grep -oE "Arquivo alterado[^<]*|status: [0-9]+"'
  rodar 'git check-ignore -v app/.env'
}

verificar() {
  # Teste independente com outro arquivo: envia, confere, altera um byte e tenta baixar
  local ARQ=/tmp/verifica.txt V=app/dados/arquivos/teste1/verifica.txt.bin
  printf "Conteudo de verificacao da etapa 8" > "$ARQ"
  curl -s -o /dev/null -b "$SESSAO" --cacert ca/raiz/raiz.crt -F "arquivo=@$ARQ" "$URL/upload"
  conferir "conteúdo em disco ilegível" '[ -s $V ] && ! grep -q "verificacao" $V'
  conferir "download do arquivo íntegro devolve o original" 'curl -s -b $SESSAO --cacert ca/raiz/raiz.crt $URL/download/verifica.txt | cmp -s - $ARQ'
  inverter_ultimo_bit "$V"
  conferir "um byte alterado faz o download falhar" '[ "$(curl -s -o /dev/null -w "%{http_code}" -b $SESSAO --cacert ca/raiz/raiz.crt $URL/download/verifica.txt)" = 500 ]'
  conferir "chave mestra fora do Git" 'git check-ignore -q app/.env'
}

executar_etapa
