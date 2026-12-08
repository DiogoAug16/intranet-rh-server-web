#!/usr/bin/env bash
# Roda, na ordem, as etapas que ainda não passaram na verificação e para na primeira que falhar.
# Rodar de novo continua dali: as etapas concluídas são puladas.
source "$(dirname "$0")/comum.sh"

# Pede no começo só as senhas das etapas que ainda vão rodar: a 2 usa raiz e intermediária, a 3 e a
# 4 usam a intermediária e o .p12. A senha fica só no ambiente deste processo, nunca em arquivo.
PRIMEIRA=9
for i in 8 7 6 5 4 3 2 1; do
  [ -e "$PASTA/.etapa-$i.ok" ] || PRIMEIRA=$i
done
[ "$PRIMEIRA" -le 2 ] && pedir_senha SENHA_RAIZ "da CA raiz"
if [ "$PRIMEIRA" -le 4 ]; then
  pedir_senha SENHA_INTERMEDIARIA "da CA intermediária"
  pedir_senha SENHA_P12 "dos arquivos .p12"
fi

for script in scripts/etapas/0*.sh; do
  nome=$(basename "$script")
  i=$((10#${nome%%-*}))
  if [ -e "$PASTA/.etapa-$i.ok" ]; then
    echo "Etapa $i já concluída, pulando."
    continue
  fi
  "$script" || exit 1
done
echo "As oito etapas passaram na verificação."
