#!/usr/bin/env bash
# Roda as sete falhas na ordem, cada uma da injeção ao reteste, e para se alguma não conseguir começar.
# Pede no começo as senhas da CA que as falhas 1, 2 e 3 usam e as passa para elas pelo ambiente.
source "$(dirname "$0")/comum.sh"

pedir_senha_raiz
pedir_senha_intermediaria
pedir_senha_p12

for script in scripts/falhas/0*.sh; do
  "$script" || exit 1
done
echo "As sete falhas rodaram da injeção ao reteste."
