# Funções dos scripts das etapas. Não rode este arquivo direto: cada etapa define N e o carrega.
#
# Cada script de etapa define etapa() (os comandos, gravados no caderno) e verificar() (os itens
# da verificação do enunciado) e chama executar_etapa no fim.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
source scripts/comum.sh

PASTA=caderno/etapas/saidas
FALHAS=0

# pedir_senha VARIAVEL "descrição": lê sem mostrar na tela, com confirmação, e exporta para os
# scripts de ca/. Não pergunta de novo se a variável já estiver no ambiente (o todas.sh pede no começo).
pedir_senha() {
  local s1 s2
  [ -n "${!1:-}" ] && return
  while true; do
    read -r -s -p "Senha $2: " s1 < /dev/tty; echo
    read -r -s -p "Confirme a senha $2: " s2 < /dev/tty; echo
    [ ${#s1} -ge 4 ] && [ "$s1" = "$s2" ] && break
    echo "As senhas não conferem ou têm menos de 4 caracteres. Tente de novo."
  done
  export "$1=$s1"
}

# A etapa N só roda depois que a N-1 passou na verificação (marca caderno/etapas/saidas/.etapa-N.ok)
exigir_etapa_anterior() {
  local anterior=$((N - 1))
  if [ ! -e "$PASTA/.etapa-$anterior.ok" ]; then
    echo "A etapa $anterior ainda não passou na verificação. Rode o script dela antes (veja scripts/etapas/)."
    exit 1
  fi
}

# conferir "descrição" 'comando': [ok] se o comando der certo, [falhou] se não.
# Sem pipefail aqui: em "openssl verify ... | grep", o verify sai com erro quando recusa,
# e o que interessa é o grep achar a mensagem.
conferir() {
  if ( set +o pipefail; eval "$2" ) > /dev/null 2>&1; then
    echo "  [ok]     $1"
  else
    echo "  [falhou] $1"
    FALHAS=$((FALHAS + 1))
  fi
}

# Dias entre duas datas no formato do OpenSSL, ex.: "Dec  5 03:55:42 2026 GMT"
dias_entre() {
  python3 -c 'import ssl, sys; print(round((ssl.cert_time_to_seconds(sys.argv[2]) - ssl.cert_time_to_seconds(sys.argv[1])) / 86400))' "$1" "$2"
}

validade() {
  dias_entre "$(openssl x509 -in "$1" -noout -startdate | cut -d= -f2)" "$(openssl x509 -in "$1" -noout -enddate | cut -d= -f2)"
}

# Inverte um bit do último byte, que faz parte da tag do GCM, para simular um arquivo alterado no disco
inverter_ultimo_bit() {
  python3 -c "import sys; p = sys.argv[1]; b = bytearray(open(p, 'rb').read()); b[-1] ^= 1; open(p, 'wb').write(b)" "$1"
}

# Roda etapa() e verificar(), grava tudo num arquivo novo em caderno/etapas/saidas/ e marca a etapa
# como concluída se todos os itens passarem
executar_etapa() {
  SAIDA=$(arquivo_de_saida "$PASTA" "etapa-0$N")
  {
    cabecalho "etapa-0$N"
    etapa
    echo
    echo "== Verificação da etapa $N =="
    verificar
    echo
    if [ "$FALHAS" -eq 0 ]; then
      touch "$PASTA/.etapa-$N.ok"
      echo "Etapa $N concluída: a verificação passou."
    else
      rm -f "$PASTA/.etapa-$N.ok"
      echo "Etapa $N não concluída: $FALHAS item(ns) falharam. Corrija e rode de novo."
      exit 1
    fi
  } 2>&1 | mascarar | tee "$SAIDA"
  local resultado=${PIPESTATUS[0]}
  echo
  echo "Saída gravada em $SAIDA"
  exit "$resultado"
}
