# Funções dos scripts das falhas. Não rode este arquivo direto: cada falha define N e o carrega.
#
# Cada script de falha define falha() (injeção, evidência, correção e reteste) e chama
# executar_falha no fim. As falhas que mexem no servidor passam a função que desfaz a injeção,
# chamada também se o script for interrompido com Ctrl+C.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
source scripts/comum.sh
RAIZ=$(pwd)

# pedir_senha VARIAVEL "descrição" comando...: confere a senha rodando o comando com ela em $SENHA
# e só pergunta (sem mostrar na tela) se a variável estiver vazia ou errada. A senha fica só no
# ambiente deste processo, nunca em arquivo.
pedir_senha() {
  local var=$1 descricao=$2 s
  shift 2
  s=${!var:-}
  until [ -n "$s" ] && SENHA="$s" "$@" > /dev/null 2>&1; do
    [ -n "$s" ] && echo "Senha $descricao incorreta."
    read -r -s -p "Senha $descricao: " s < /dev/tty || exit 1
    echo
  done
  export "$var=$s"
}

pedir_senha_raiz() {
  pedir_senha SENHA_RAIZ "da CA raiz" openssl pkey -in ca/raiz/raiz.key -passin env:SENHA -noout
}

pedir_senha_intermediaria() {
  pedir_senha SENHA_INTERMEDIARIA "da CA intermediária" openssl pkey -in ca/intermediaria/intermediaria.key -passin env:SENHA -noout
}

pedir_senha_p12() {
  pedir_senha SENHA_P12 "do admin.p12" openssl pkcs12 -in ca/clientes/admin.p12 -noout -passin env:SENHA
}

# Os arquivos que a falha edita precisam estar iguais ao último commit, porque a correção os
# restaura com git restore e descartaria qualquer alteração não salva
exigir_sem_alteracoes() {
  if ! git diff --quiet HEAD -- "$@"; then
    echo "Há alterações não salvas em: $*. Salve-as num commit ou descarte-as antes da falha $N."
    exit 1
  fi
}

# trocar arquivo "texto antigo" "texto novo": falha se o texto antigo não aparecer exatamente uma vez
trocar() {
  python3 -c 'import sys; p, a, b = sys.argv[1:]; s = open(p).read(); assert s.count(a) == 1, a; open(p, "w").write(s.replace(a, b))' "$@"
}

# No macOS e no Windows, o contêiner leva um instante para ver o arquivo novo; até lá, o reload falha
recarregar_nginx() {
  echo
  echo "\$ docker compose exec nginx nginx -s reload"
  for _ in 1 2 3 4 5; do
    sleep 1
    if docker compose exec -T nginx nginx -s reload 2>/dev/null; then
      sleep 1
      return
    fi
  done
  echo "(o reload do nginx falhou)"
}

secao() {
  echo
  echo "== $* =="
}

# pausar "o que mostrar": espera um Enter para dar tempo de mostrar a falha no navegador. Escreve só
# no terminal, então a pausa não entra na saída gravada. Ctrl+C aqui também desfaz a injeção.
pausar() {
  { printf '\n>> %s\n>> Enter para continuar... ' "$*" > /dev/tty && read -r < /dev/tty; } 2>/dev/null || true
}

# Falhas 1 e 2: volta a cadeia para o certificado da etapa 3 e a intermediária com restrições
corrigir_cadeia() {
  cd "$RAIZ/ca"
  rodar 'cat intermediaria/servidor.crt intermediaria/intermediaria.crt > ../servidor/certs/cadeia.pem'
  recarregar_nginx
  cd "$RAIZ"
}

# executar_falha [função que desfaz a injeção]: roda falha() e grava tudo num arquivo novo em
# caderno/falhas/saidas/
executar_falha() {
  local desfazer=${1:-}
  SAIDA=$(arquivo_de_saida caderno/falhas/saidas "falha-0$N")
  {
    cabecalho "falha-0$N"
    [ -n "$desfazer" ] && trap "secao 'Interrompido: desfazendo a injeção'; $desfazer; exit 130" INT
    falha
  } 2>&1 | (trap '' INT; mascarar | tee "$SAIDA")  # o filtro e o tee ignoram o Ctrl+C para gravar a correção até o fim
  echo
  echo "Saída gravada em $SAIDA"
}
