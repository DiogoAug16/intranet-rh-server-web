#!/usr/bin/env bash
# Teste à mão da etapa 8: inverte um bit de um arquivo cifrado no disco, para o download falhar.
#
# Uso: ./scripts/alterar_byte.sh <usuário> <arquivo> [posição]    inverte um bit (padrão: último byte)
#      ./scripts/alterar_byte.sh <usuário> <arquivo> --desfazer   volta o arquivo original
#
# <arquivo> é o nome como aparece na página, ex.: contracheque.txt. A posição conta a partir de 0;
# negativa conta do fim (-1 é o último byte, parte da tag do GCM).
set -euo pipefail
cd "$(dirname "$0")/.."

USUARIO=${1:?informe o usuário, ex.: ./scripts/alterar_byte.sh teste1 contracheque.txt}
ARQUIVO=${2:?informe o arquivo como aparece na página, ex.: contracheque.txt}
BIN=app/dados/arquivos/$USUARIO/$ARQUIVO.bin
COPIA=$BIN.original  # a página lista só *.bin, então a cópia não aparece nela

if [ ! -f "$BIN" ]; then
  echo "Não achei $BIN. Arquivos de $USUARIO:"
  ls "app/dados/arquivos/$USUARIO" 2>/dev/null | grep '\.bin$' | sed 's/\.bin$//' || echo "  (nenhum)"
  exit 1
fi

if [ "${3:-}" = --desfazer ]; then
  if [ ! -f "$COPIA" ]; then
    echo "Não há cópia original de $BIN: o arquivo não foi alterado por este script."
    exit 1
  fi
  # cp regrava o mesmo arquivo; um mv troca o arquivo, e no macOS o contêiner demora a ver a troca
  cp "$COPIA" "$BIN"
  rm "$COPIA"
  echo "$BIN voltou ao original: o download volta a funcionar."
  exit 0
fi

# Guarda só o original, mesmo que o script rode várias vezes
[ -f "$COPIA" ] || cp "$BIN" "$COPIA"

python3 - "$BIN" "${3:--1}" <<'EOF'
import sys

caminho, posicao = sys.argv[1], int(sys.argv[2])
dados = bytearray(open(caminho, "rb").read())
i = posicao % len(dados)
antes = dados[i]
dados[i] ^= 1
open(caminho, "wb").write(dados)

# Formato do .bin (app/seguranca/cifragem.py)
if i < 12:
    parte = "nonce da DEK"
elif i < 60:
    parte = "DEK cifrada + tag"
elif i < 72:
    parte = "nonce do arquivo"
elif i >= len(dados) - 16:
    parte = "tag do arquivo"
else:
    parte = "conteúdo cifrado"
print(f"Byte {i} de {len(dados)} ({parte}): {antes:02x} -> {dados[i]:02x}")
EOF
echo "Tente baixar $ARQUIVO: o download deve falhar com erro 500."
echo "Para desfazer: ./scripts/alterar_byte.sh $USUARIO $ARQUIVO --desfazer"
