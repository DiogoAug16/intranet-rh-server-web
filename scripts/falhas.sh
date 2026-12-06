#!/usr/bin/env bash
# Parte 2 do caderno: roda uma falha controlada inteira (injeção, evidência, correção e reteste)
# e grava a saída em caderno/falhas/saidas/.
#
# Uso: ./scripts/falhas.sh N   (N de 1 a 7)
#
# As falhas 1, 2 e 3 pedem as senhas da CA, ou as leem de SENHA_RAIZ, SENHA_INTERMEDIARIA e
# SENHA_P12. As falhas 1, 2, 4 e 7 desfazem a injeção no fim, e também se o script for
# interrompido com Ctrl+C. O navegador (falhas 1, 2 e 3) e o Wireshark (falha 7) ficam de fora:
# a entrada de cada falha no caderno diz o que conferir neles.
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/comum.sh
RAIZ=$(pwd)

N=${1:?informe a falha, ex.: ./scripts/falhas.sh 5}
case "$N" in
  [1-7]) ;;
  *) echo "Falha desconhecida: $N (use 1 a 7)"; exit 1 ;;
esac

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

# ---------- Falha 1: certificado vencido ou SAN errado ----------

testar_cliente_tls() {
  rodar 'curl -sS --cacert raiz/raiz.crt https://intranet.rh-vertice.lab'
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile raiz/raiz.crt -verify_hostname intranet.rh-vertice.lab -verify_return_error </dev/null'
}

# Falhas 1 e 2: volta a cadeia para o certificado da etapa 3 e a intermediária com restrições
corrigir_cadeia() {
  cd "$RAIZ/ca"
  rodar 'cat intermediaria/servidor.crt intermediaria/intermediaria.crt > ../servidor/certs/cadeia.pem'
  recarregar_nginx
  cd "$RAIZ"
}

falha1() {
  cd ca
  secao "Injeção 1a: certificado vencido, com a mesma chave do servidor (de dentro de ca/)"
  rodar 'openssl req -config openssl.cnf -new -key ../servidor/certs/servidor.key -subj "/CN=intranet.rh-vertice.lab" -addext "subjectAltName=DNS:intranet.rh-vertice.lab,DNS:rh.vertice.lab,DNS:localhost" -out intermediaria/vencido.csr'
  rodar 'openssl ca -config openssl.cnf -name ca_intermediaria -passin env:SENHA_INTERMEDIARIA -batch -notext -extensions ext_servidor -startdate 20250101000000Z -enddate 20250201000000Z -in intermediaria/vencido.csr -out intermediaria/vencido.crt'
  rodar 'cat intermediaria/vencido.crt intermediaria/intermediaria.crt > ../servidor/certs/cadeia.pem'
  recarregar_nginx
  secao "Evidência 1a: o cliente recusa o certificado vencido"
  testar_cliente_tls

  secao "Injeção 1b: certificado válido, mas emitido para outro nome"
  rodar 'openssl req -config openssl.cnf -new -key ../servidor/certs/servidor.key -subj "/CN=intranet.rh-vertice.lab" -addext "subjectAltName=DNS:outro.rh-vertice.lab" -out intermediaria/san_errado.csr'
  rodar 'openssl ca -config openssl.cnf -name ca_intermediaria -passin env:SENHA_INTERMEDIARIA -batch -notext -days 180 -extensions ext_servidor -in intermediaria/san_errado.csr -out intermediaria/san_errado.crt'
  rodar 'cat intermediaria/san_errado.crt intermediaria/intermediaria.crt > ../servidor/certs/cadeia.pem'
  recarregar_nginx
  secao "Evidência 1b: o cliente recusa o SAN errado"
  testar_cliente_tls

  secao "Correção: cadeia de volta ao certificado da etapa 3"
  corrigir_cadeia
  trap - INT
  secao "Reteste"
  rodar 'curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt https://intranet.rh-vertice.lab'
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -verify_hostname intranet.rh-vertice.lab -verify_return_error -brief </dev/null'
}

# ---------- Falha 2: intermediária sem pathLen e sem keyUsage ----------

falha2() {
  cd ca
  secao "Injeção: intermediária só com CA:TRUE, sem pathlen e sem keyUsage (de dentro de ca/)"
  rodar 'openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:4096 -out intermediaria/fraca.key'
  rodar 'openssl req -config openssl.cnf -new -key intermediaria/fraca.key -subj "/CN=Intermediaria Fraca" -out intermediaria/fraca.csr'
  rodar 'openssl ca -config openssl.cnf -name ca_raiz -passin env:SENHA_RAIZ -batch -notext -days 365 -extfile <(echo "basicConstraints=CA:TRUE") -in intermediaria/fraca.csr -out intermediaria/fraca.crt'
  rodar 'openssl x509 -in intermediaria/fraca.crt -noout -ext basicConstraints,keyUsage'
  rodar 'openssl x509 -req -in intermediaria/servidor.csr -CA intermediaria/fraca.crt -CAkey intermediaria/fraca.key -days 180 -copy_extensions copy -extfile <(echo "extendedKeyUsage=serverAuth") -out intermediaria/servidor_fraca.crt'
  secao "Evidência: validação comum, validação estrita e curl"
  rodar 'openssl verify -CAfile raiz/raiz.crt -untrusted intermediaria/fraca.crt intermediaria/servidor_fraca.crt'
  rodar 'openssl verify -x509_strict -CAfile raiz/raiz.crt -untrusted intermediaria/fraca.crt intermediaria/servidor_fraca.crt'
  rodar 'cat intermediaria/servidor_fraca.crt intermediaria/fraca.crt > ../servidor/certs/cadeia.pem'
  recarregar_nginx
  rodar 'openssl x509 -in ../servidor/certs/cadeia.pem -noout -issuer'
  rodar 'curl -s --cacert raiz/raiz.crt https://intranet.rh-vertice.lab | grep "<title>"'

  secao "Correção: cadeia de volta à intermediária com restrições"
  corrigir_cadeia
  trap - INT
  secao "Reteste"
  rodar 'openssl x509 -in servidor/certs/cadeia.pem -noout -issuer'
  rodar 'openssl verify -x509_strict -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt ca/intermediaria/servidor.crt'
  rodar 'curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt https://intranet.rh-vertice.lab'
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -x509_strict -verify_return_error -brief </dev/null 2>&1 | grep -E "CONNECTION|Peer certificate|Verification"'
}

# ---------- Falha 3: certificado de cliente revogado ----------

falha3() {
  cd ca
  local serial revogado primeiro_400
  LACO=$(mktemp)
  serial=$(openssl x509 -in clientes/admin.crt -noout -serial | cut -d= -f2)

  secao "Injeção: laço no /admin com o certificado do admin, a cada 0,2 s, e a revogação (de dentro de ca/)"
  rodar 'openssl x509 -in clientes/admin.crt -noout -serial'
  while true; do
    echo "$(date +%T) $(date +%s) $(curl -s -o /dev/null -w '%{http_code}' --cacert raiz/raiz.crt \
      --cert clientes/admin.crt --key clientes/admin.key https://intranet.rh-vertice.lab/admin)"
    sleep 0.2
  done > "$LACO" &
  local pid=$!
  sleep 3
  revogado=$(date +%s)
  rodar './revogar.sh clientes/admin.crt'
  sleep 3
  kill "$pid"
  wait "$pid" 2>/dev/null

  secao "Evidência: respostas do laço (hora, segundos desde 1970, status)"
  echo "(LACO = arquivo temporário com uma linha por requisição)"
  rodar 'awk "{print \$3}" $LACO | uniq -c'
  rodar 'grep " 200$" $LACO | tail -1'
  rodar 'grep " 400$" $LACO | head -1'
  primeiro_400=$(grep ' 400$' "$LACO" | head -1 | cut -d' ' -f2)
  echo
  if [ -n "$primeiro_400" ]; then
    echo "Tempo entre o início da revogação e a primeira recusa: $((primeiro_400 - revogado)) s"
  else
    echo "Nenhuma recusa durante o laço"
  fi
  rm -f "$LACO"

  secao "Correção: certificado novo para o admin (o revogado fica guardado para o reteste)"
  rodar 'cp clientes/admin.crt clientes/admin-revogado.crt'
  rodar 'cp clientes/admin.key clientes/admin-revogado.key'
  rodar './emitir_cliente.sh admin'
  secao "Reteste"
  rodar 'openssl x509 -in clientes/admin.crt -noout -serial -dates'
  rodar 'curl -s -o /dev/null -w "%{http_code}\n" --cacert raiz/raiz.crt --cert clientes/admin.crt --key clientes/admin.key https://intranet.rh-vertice.lab/admin'
  rodar 'curl -s -o /dev/null -w "%{http_code}\n" --cacert raiz/raiz.crt --cert clientes/admin-revogado.crt --key clientes/admin-revogado.key https://intranet.rh-vertice.lab/admin'
  rodar "openssl crl -in intermediaria/crl.pem -noout -text | grep -A1 'Serial Number: $serial'"
  echo
  echo "O navegador ainda tem o admin.p12 revogado: importe o ca/clientes/admin.p12 novo para abrir o /admin."
  cd "$RAIZ"
}

# ---------- Falha 4: versões antigas de TLS e suítes CBC ----------

testssl() {
  rodar 'testssl.sh --quiet --color 0 -p -s https://intranet.rh-vertice.lab'
}

corrigir4() {
  rodar 'git restore --source=HEAD servidor/nginx.conf'
  # O git restore grava um arquivo novo, e o contêiner continua preso ao antigo até ser recriado
  rodar 'docker compose up -d --force-recreate nginx'
  esperar_app
}

falha4() {
  secao "Antes da injeção"
  testssl
  secao "Injeção: TLS 1.0 a 1.3 e suítes CBC no nginx.conf"
  trocar servidor/nginx.conf "ssl_protocols TLSv1.3;" "ssl_protocols TLSv1 TLSv1.1 TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE-ECDSA-AES128-SHA:ECDHE-ECDSA-AES256-SHA:@SECLEVEL=0;"
  rodar 'git diff servidor/nginx.conf'
  recarregar_nginx
  secao "Evidência"
  testssl
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -tls1_2 -brief </dev/null'
  secao "Correção"
  corrigir4
  trap - INT
  secao "Reteste: tudo abaixo do TLS 1.3 volta a ser recusado"
  testssl
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -tls1_2 </dev/null'
}

# ---------- Falhas 5 e 6: scripts Python, sem mexer no servidor ----------

falha5() {
  rodar "$PY falhas/falha5_dicionario.py"
  secao "Correção: a app guarda as senhas com Argon2id e salt aleatório"
  rodar 'grep -n "PasswordHasher(" app/seguranca/senhas.py'
}

falha6() {
  rodar "$PY falhas/falha6_nonce.py"
  secao "Correção: a app sorteia um nonce novo a cada cifragem"
  rodar 'grep -n "os.urandom(TAM_NONCE)" app/seguranca/cifragem.py'
}

# ---------- Falha 7: cookie e token desprotegidos ----------

ARQUIVOS7="app/rotas/contas.py app/seguranca/sessao.py compose.yaml"

corrigir7() {
  rodar "git restore --source=HEAD $ARQUIVOS7"
  rodar 'docker compose up -d --build'
  esperar_app
}

falha7() {
  local http=http://127.0.0.1:8080 pcap=${SAIDA%.txt}.pcap interface=lo0 tshark_pid=""
  [ "$(uname)" = Linux ] && interface=lo
  # No macOS, o tshark vem dentro do Wireshark.app
  PATH="$PATH:/Applications/Wireshark.app/Contents/MacOS"

  secao "Injeção: cookie sem Secure e HttpOnly, token sem HMAC e app por HTTP em 127.0.0.1:8080"
  trocar app/rotas/contas.py "max_age=VALIDADE_SESSAO,
                        secure=True, httponly=True, samesite=\"strict\")" "max_age=VALIDADE_SESSAO,
                        samesite=\"strict\")"
  trocar app/seguranca/sessao.py 'return f"{corpo}.{assinar(corpo)}"' 'return f"{corpo}."'
  trocar app/seguranca/sessao.py "    if not hmac.compare_digest(assinar(corpo).encode(), assinatura.encode()):
        return None" "    # if not hmac.compare_digest(assinar(corpo).encode(), assinatura.encode()):
    #     return None"
  trocar compose.yaml "    env_file: app/.env
" "    env_file: app/.env
    ports: [\"127.0.0.1:8080:5000\"]
"
  rodar "git diff --stat $ARQUIVOS7"
  rodar 'docker compose up -d --build'
  for _ in $(seq 30); do
    curl -sf -o /dev/null "$http/" && break
    sleep 1
  done

  if command -v tshark > /dev/null; then
    echo
    echo "(tshark gravando a porta 8080 em $interface: $pcap)"
    tshark -i "$interface" -f "tcp port 8080" -w "$pcap" -q > /dev/null 2>&1 &
    tshark_pid=$!
    sleep 2
  else
    echo
    echo "(tshark não encontrado: a captura fica de fora)"
  fi

  secao "Evidência: login por HTTP e token forjado"
  rodar "curl -s -D - -o /dev/null -c \$SESSAO -d \"usuario=teste1&senha=senha12345\" $http/login | grep -i set-cookie"
  TOKEN=$(grep sessao "$SESSAO" | awk '{print $NF}')
  rodar 'python3 falhas/falha7_token.py "$TOKEN" teste2'
  FORJADO=$(python3 falhas/falha7_token.py "$TOKEN" teste2 | tail -1 | awk '{print $NF}')
  rodar "curl -s -b \"sessao=\$TOKEN\" $http/ | grep Logado"
  rodar "curl -s -b \"sessao=\$FORJADO\" $http/ | grep Logado"

  if [ -n "$tshark_pid" ]; then
    sleep 2  # o tshark grava os últimos pacotes com um pequeno atraso
    kill -INT "$tshark_pid"
    wait "$tshark_pid" 2>/dev/null
    secao "Evidência: o que a captura mostra em texto claro"
    rodar "tshark -r $pcap -Y http"
    rodar "tshark -r $pcap -Y 'http.request.method == \"POST\" || http.set_cookie' -T fields -e http.request.uri -e urlencoded-form.value -e http.set_cookie"
    rodar "tshark -r $pcap -Y http.cookie -T fields -e http.request.uri -e http.cookie"
  fi

  secao "Correção: arquivos de volta ao último commit e app reconstruída"
  corrigir7
  trap - INT
  secao "Reteste"
  rodar 'curl -s -D - -o /dev/null -c $SESSAO --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login | grep -i set-cookie'
  TOKEN=$(grep sessao "$SESSAO" | awk '{print $NF}')
  rodar 'python3 falhas/falha7_token.py "$TOKEN" teste2'
  FORJADO=$(python3 falhas/falha7_token.py "$TOKEN" teste2 | tail -1 | awk '{print $NF}')
  rodar 'curl -s -b "sessao=$TOKEN" --cacert ca/raiz/raiz.crt $URL/ | grep Logado'
  rodar 'curl -s -b "sessao=$FORJADO" --cacert ca/raiz/raiz.crt $URL/ | grep -c Logado'
  rodar "curl -s -o /dev/null -w \"%{http_code}\n\" $http/; echo \"saída do curl: \$?\""
}

# ---------- Execução ----------

case "$N" in
  1) pedir_senha SENHA_INTERMEDIARIA "da CA intermediária" openssl pkey -in ca/intermediaria/intermediaria.key -passin env:SENHA -noout ;;
  2) pedir_senha SENHA_RAIZ "da CA raiz" openssl pkey -in ca/raiz/raiz.key -passin env:SENHA -noout ;;
  3)
    pedir_senha SENHA_INTERMEDIARIA "da CA intermediária" openssl pkey -in ca/intermediaria/intermediaria.key -passin env:SENHA -noout
    pedir_senha SENHA_P12 "do admin.p12" openssl pkcs12 -in ca/clientes/admin.p12 -noout -passin env:SENHA
    ;;
  4) exigir_sem_alteracoes servidor/nginx.conf ;;
  7) exigir_sem_alteracoes $ARQUIVOS7 ;;
esac

SAIDA=$(arquivo_de_saida caderno/falhas/saidas "falha-0$N")
{
  cabecalho "falha-0$N"
  case "$N" in
    1 | 2) trap 'secao "Interrompido: desfazendo a injeção"; corrigir_cadeia; exit 130' INT ;;
    4 | 7) trap "secao 'Interrompido: desfazendo a injeção'; corrigir$N; exit 130" INT ;;
  esac
  "falha$N"
} 2>&1 | (trap '' INT; mascarar | tee "$SAIDA")  # o filtro e o tee ignoram o Ctrl+C para gravar a correção até o fim
echo
echo "Saída gravada em $SAIDA"
