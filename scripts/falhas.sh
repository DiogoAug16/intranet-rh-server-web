#!/usr/bin/env bash
# Parte 2 do caderno: roda uma falha controlada e grava a saída em caderno/falhas/saidas/.
#
# Uso: ./scripts/falhas.sh 5      (falhas 5 e 6)
#
# As falhas 1, 2, 3, 4 e 7 pedem uma branch própria, edição de arquivos, navegador ou
# Wireshark: sigam os comandos de cada entrada do caderno.
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/comum.sh

N=${1:?informe a falha, ex.: ./scripts/falhas.sh 5}

falha5() {
  rodar "$PY falhas/falha5_dicionario.py"
  echo
  echo "== Correção: a app guarda as senhas com Argon2id e salt aleatório =="
  rodar 'grep -n "PasswordHasher(" app/seguranca/senhas.py'
}

falha6() {
  rodar "$PY falhas/falha6_nonce.py"
  echo
  echo "== Correção: a app sorteia um nonce novo a cada cifragem =="
  rodar 'grep -n "os.urandom(TAM_NONCE)" app/seguranca/cifragem.py'
}

case "$N" in
  5 | 6) ;;
  *) echo "Falha sem script: $N. Use 5 ou 6; as outras seguem os comandos do caderno."; exit 1 ;;
esac

SAIDA=$(arquivo_de_saida caderno/falhas/saidas "falha-0$N")
{
  cabecalho "falha-0$N"
  "falha$N"
} 2>&1 | tee "$SAIDA"
echo
echo "Saída gravada em $SAIDA"
