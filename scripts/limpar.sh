#!/usr/bin/env bash
# Volta o laboratório ao estado inicial, para rodar as etapas do zero.
# Derruba os contêineres e apaga a CA, os certificados, os dados da app, o app/.env e as
# marcações das etapas concluídas. Não mexe no código, no caderno nem na documentação.
#
# Uso: ./scripts/limpar.sh            pede confirmação antes de apagar
#      ./scripts/limpar.sh --saidas   também apaga as saídas gravadas em caderno/*/saidas/
set -uo pipefail
cd "$(dirname "$0")/.."

APAGAR=(ca/raiz ca/intermediaria ca/clientes servidor/certs app/dados app/.env)
SAIDAS=0
[ "${1:-}" = "--saidas" ] && SAIDAS=1

echo "Isto vai derrubar os contêineres e apagar:"
for item in "${APAGAR[@]}"; do
  echo "  $item"
done
echo "  caderno/etapas/saidas/.etapa-*.ok (marcações das etapas concluídas)"
if [ "$SAIDAS" -eq 1 ]; then
  echo "  caderno/etapas/saidas/*.txt e caderno/falhas/saidas/*.txt"
fi
echo
echo "A CA e as chaves apagadas não têm como ser recuperadas."
read -r -p "Digite 'limpar' para continuar: " RESPOSTA
if [ "$RESPOSTA" != "limpar" ]; then
  echo "Nada foi apagado."
  exit 1
fi

docker compose -f servidor/docker-compose.yml down --rmi local
rm -rf "${APAGAR[@]}"
rm -f caderno/etapas/saidas/.etapa-*.ok
if [ "$SAIDAS" -eq 1 ]; then
  rm -f caderno/etapas/saidas/*.txt caderno/falhas/saidas/*.txt
fi

echo
echo "Pronto. Comece de novo com ./scripts/etapas.sh 1"
