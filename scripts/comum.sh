# Funções usadas por etapas.sh e falhas.sh. Não rode este arquivo direto.

URL=https://intranet.rh-vertice.lab
COMPOSE="docker compose -f servidor/docker-compose.yml"
SESSAO=$(mktemp)
trap 'rm -f "$SESSAO"' EXIT

# Python do venv, que tem argon2-cffi e cryptography
PY=python3
[ -x .venv/bin/python ] && PY=.venv/bin/python

# Mostra o comando com "$" na frente e depois executa, como num terminal
rodar() {
  echo
  echo "\$ $*"
  eval "$@" 2>&1
}

# Espera a app responder depois de um "docker compose up" (até 30 s)
esperar_app() {
  for _ in $(seq 30); do
    curl -sf -o /dev/null --cacert ca/raiz/raiz.crt "$URL/" && return
    sleep 1
  done
  echo "(a app não respondeu em 30 s)"
}

pausa() {
  read -r -p "$1 Aperte Enter para continuar. " < /dev/tty 2> /dev/tty
}

# Arquivo novo a cada execução, para o histórico ficar cronológico.
# Uso: arquivo_de_saida caderno/etapas/saidas etapa-01
arquivo_de_saida() {
  mkdir -p "$1"
  echo "$1/$2-$(date +%Y%m%d-%H%M%S).txt"
}

cabecalho() {
  echo "# $1"
  echo "# Data e hora: $(date '+%d/%m/%Y %H:%M:%S')"
  echo "# Variáveis: URL=$URL · SESSAO=arquivo temporário com o cookie de sessão"
}
