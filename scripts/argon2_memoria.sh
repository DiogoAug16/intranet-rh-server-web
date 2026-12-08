#!/usr/bin/env bash
# Etapa 6 na apresentação: muda a memória do Argon2id, mostra a previsão e mede o login.
# No fim (ou no Ctrl+C) volta o app/seguranca/senhas.py do último commit e reconstrói a app.
#
# Uso: ./scripts/argon2_memoria.sh <MiB> [usuário]     ex.: ./scripts/argon2_memoria.sh 256 teste1
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/comum.sh

MIB=${1:?informe a memória em MiB, ex.: ./scripts/argon2_memoria.sh 256}
USUARIO=${2:-teste1}
ARQ=app/seguranca/senhas.py

case "$MIB" in *[!0-9]*) echo "A memória tem de ser um número de MiB."; exit 1 ;; esac
if [ "$MIB" -lt 8 ] || [ "$MIB" -gt 1024 ]; then
  echo "Use de 8 a 1024 MiB (a ficha limita o Argon2id a 1 GiB)."
  exit 1
fi
if ! git diff --quiet -- "$ARQ"; then
  echo "$ARQ tem alterações não salvas; o script restaura o arquivo do último commit no fim."
  exit 1
fi
ATUAL=$(sed -n 's/.*memory_cost=\([0-9]*\) \* 1024.*/\1/p' "$ARQ")
if [ "$MIB" = "$ATUAL" ]; then
  echo "A app já usa $ATUAL MiB."
  exit 1
fi

SENHA=${SENHA:-}
if [ -z "$SENHA" ]; then
  read -r -s -p "Senha de $USUARIO no site: " SENHA < /dev/tty
  echo
fi

# Faz 3 logins, mostra o tempo de cada um e guarda a mediana em ms em MEDIANA
medir() {
  local tempos="" i saida
  for i in 1 2 3; do
    saida=$(curl -s -o /dev/null -w "%{http_code} %{time_total}" --cacert ca/raiz/raiz.crt \
      --data-urlencode "usuario=$USUARIO" --data-urlencode "senha=$SENHA" "$URL/login")
    if [ "${saida%% *}" != 303 ]; then
      echo "O login falhou (status ${saida%% *}): confira o usuário e a senha."
      exit 1
    fi
    ms=$(awk -v s="${saida#* }" 'BEGIN { printf "%.0f", s * 1000 }')
    echo "  login $i: $ms ms"
    tempos="$tempos $ms"
  done
  MEDIANA=$(echo $tempos | tr ' ' '\n' | sort -n | sed -n 2p)
}

MUDOU=""
restaurar() {
  [ -n "$MUDOU" ] || return 0
  MUDOU=""
  echo
  echo "== Restaurando $ATUAL MiB =="
  rodar "git restore --source=HEAD $ARQ"
  rodar 'docker compose up -d --build app > /dev/null 2>&1'
  esperar_app
  echo "Um login para o hash de $USUARIO voltar a $ATUAL MiB:"
  curl -s -o /dev/null --cacert ca/raiz/raiz.crt \
    --data-urlencode "usuario=$USUARIO" --data-urlencode "senha=$SENHA" "$URL/login"
  echo "  feito"
}
trap 'restaurar; rm -f "$SESSAO" "$SESSAO.token"' EXIT
trap 'exit 130' INT

echo "== Antes: memory_cost=$ATUAL MiB =="
medir
ANTES=$MEDIANA

PREVISTO=$((ANTES * MIB / ATUAL))
echo
echo "== Previsão =="
echo "O tempo do Argon2id é proporcional à memória: $ANTES ms × $MIB / $ATUAL ≈ $PREVISTO ms."
echo "O 1º login depois da troca soma dois hashes: confere a senha com os $ATUAL MiB gravados no"
echo "hash salvo e regrava o hash com $MIB MiB, ≈ $ANTES + $PREVISTO = $((ANTES + PREVISTO)) ms. Os seguintes ficam em ≈ $PREVISTO ms."
read -r -p "Enter para medir... " < /dev/tty

echo
echo "== Troca: memory_cost=$MIB MiB =="
MUDOU=1
rodar "perl -pi -e 's/memory_cost=\\d+ \\* 1024/memory_cost=$MIB * 1024/' $ARQ"
rodar "git diff -U0 $ARQ | grep '^[-+] *ph'"
rodar 'docker compose up -d --build app > /dev/null 2>&1'
esperar_app

echo
echo "== Depois: memory_cost=$MIB MiB =="
medir
echo
echo "Previsto: 1º login ≈ $((ANTES + PREVISTO)) ms e os seguintes ≈ $PREVISTO ms."
