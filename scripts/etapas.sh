#!/usr/bin/env bash
# Parte 1 do caderno: roda uma etapa, confere o resultado e grava tudo em caderno/etapas/saidas/.
#
# Uso: ./scripts/etapas.sh 1       (uma etapa, de 1 a 8)
#      ./scripts/etapas.sh todas   (as que ainda não passaram, na ordem, até a primeira que falhar)
#
# A etapa N só roda depois que a N-1 passou na verificação (marca caderno/etapas/saidas/.etapa-N.ok).
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/comum.sh

# pedir_senha VARIAVEL "descrição": lê sem mostrar na tela e exporta para os scripts de ca/
pedir_senha() {
  local s1 s2
  while true; do
    read -r -s -p "Senha $2: " s1 < /dev/tty; echo
    read -r -s -p "Confirme a senha $2: " s2 < /dev/tty; echo
    [ ${#s1} -ge 4 ] && [ "$s1" = "$s2" ] && break
    echo "As senhas não conferem ou têm menos de 4 caracteres. Tente de novo."
  done
  export "$1=$s1"
}

if [ "${1:-}" = todas ]; then
  # Pede só as senhas das etapas que ainda vão rodar: a 2 usa raiz e intermediária, a 3 e a 4 usam
  # a intermediária e o .p12. A senha fica só no ambiente deste processo, nunca em arquivo.
  PRIMEIRA=9
  for i in 8 7 6 5 4 3 2 1; do
    [ -e caderno/etapas/saidas/.etapa-$i.ok ] || PRIMEIRA=$i
  done
  [ "$PRIMEIRA" -le 2 ] && pedir_senha SENHA_RAIZ "da CA raiz"
  if [ "$PRIMEIRA" -le 4 ]; then
    pedir_senha SENHA_INTERMEDIARIA "da CA intermediária"
    pedir_senha SENHA_P12 "dos arquivos .p12"
  fi

  for i in 1 2 3 4 5 6 7 8; do
    if [ -e caderno/etapas/saidas/.etapa-$i.ok ]; then
      echo "Etapa $i já concluída, pulando."
      continue
    fi
    scripts/etapas.sh "$i" || exit 1
  done
  echo "As oito etapas passaram na verificação."
  exit 0
fi

N=${1:?informe a etapa, ex.: ./scripts/etapas.sh 1}
PASTA=caderno/etapas/saidas
case "$N" in
  [1-8]) ;;
  *) echo "Etapa desconhecida: $N (use 1 a 8 ou todas)"; exit 1 ;;
esac

ANTERIOR=$((N - 1))
if [ "$N" -gt 1 ] && [ ! -e "$PASTA/.etapa-$ANTERIOR.ok" ]; then
  echo "A etapa $ANTERIOR ainda não passou na verificação. Rode ./scripts/etapas.sh $ANTERIOR antes."
  exit 1
fi

# ---------- Verificação ----------

FALHAS=0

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

# Inverte um bit do último byte, que faz parte da tag do GCM, para simular um arquivo alterado no disco
inverter_ultimo_bit() {
  python3 -c "import sys; p = sys.argv[1]; b = bytearray(open(p, 'rb').read()); b[-1] ^= 1; open(p, 'wb').write(b)" "$1"
}

validade() {
  dias_entre "$(openssl x509 -in "$1" -noout -startdate | cut -d= -f2)" "$(openssl x509 -in "$1" -noout -enddate | cut -d= -f2)"
}

# ---------- Etapas ----------

etapa1() {
  rodar 'cat .gitignore'
  rodar 'git status --short'
  rodar 'git check-ignore -v ca/raiz/raiz.key ca/intermediaria/intermediaria.key servidor/certs/servidor.key ca/clientes/admin.p12 app/.env'
}

verificar1() {
  conferir "README com a tabela da Ficha 05" 'grep -q "## Ficha 05" README.md && grep -q "intranet.rh-vertice.lab" README.md'
  conferir "nenhuma chave, .p12 ou .env versionado" '! git ls-files | grep -qE "\.key$|\.p12$|(^|/)\.env$"'
  conferir "nenhuma chave, .p12 ou .env pendente no git status" '! git status --porcelain -uall | grep -qE "\.key$|\.p12$|(^|/)\.env$"'
}

etapa2() {
  rodar './ca/criar_ca.sh'
  rodar 'head -1 ca/raiz/raiz.key ca/intermediaria/intermediaria.key'
  rodar 'openssl x509 -in ca/raiz/raiz.crt -noout -text'
  rodar 'openssl x509 -in ca/intermediaria/intermediaria.crt -noout -text'
  rodar 'openssl verify -CAfile ca/raiz/raiz.crt ca/intermediaria/intermediaria.crt'
  rodar 'ls servidor/certs'
}

verificar2() {
  conferir "raiz com CA:TRUE, keyCertSign e cRLSign" 'openssl x509 -in ca/raiz/raiz.crt -noout -ext basicConstraints | grep -q "CA:TRUE" && openssl x509 -in ca/raiz/raiz.crt -noout -ext keyUsage | grep -q "Certificate Sign, CRL Sign"'
  conferir "intermediária com CA:TRUE, pathlen:0, keyCertSign e cRLSign" 'openssl x509 -in ca/intermediaria/intermediaria.crt -noout -ext basicConstraints | grep -q "CA:TRUE, pathlen:0" && openssl x509 -in ca/intermediaria/intermediaria.crt -noout -ext keyUsage | grep -q "Certificate Sign, CRL Sign"'
  conferir "raiz e intermediária em RSA 4096" 'openssl x509 -in ca/raiz/raiz.crt -noout -text | grep -q "Public-Key: (4096 bit)" && openssl x509 -in ca/intermediaria/intermediaria.crt -noout -text | grep -q "Public-Key: (4096 bit)"'
  conferir "raiz com 12 anos (4383 dias)" '[ "$(validade ca/raiz/raiz.crt)" = 4383 ]'
  conferir "intermediária com 6 anos (2191 dias)" '[ "$(validade ca/intermediaria/intermediaria.crt)" = 2191 ]'
  conferir "chaves das CAs cifradas com senha" 'head -1 ca/raiz/raiz.key | grep -q ENCRYPTED && head -1 ca/intermediaria/intermediaria.key | grep -q ENCRYPTED'
  conferir "openssl verify valida a intermediária" 'openssl verify -CAfile ca/raiz/raiz.crt ca/intermediaria/intermediaria.crt | grep -q ": OK"'
  conferir "chave da raiz fora de servidor/" '! ls servidor/certs | grep -q raiz.key'
}

etapa3() {
  rodar './ca/emitir_servidor.sh'
  rodar './ca/emitir_cliente.sh admin'
  rodar 'openssl x509 -in ca/intermediaria/servidor.crt -noout -subject -issuer -dates -ext subjectAltName,keyUsage,extendedKeyUsage,crlDistributionPoints'
  rodar 'openssl x509 -in ca/intermediaria/servidor.crt -noout -text | grep -E "Public-Key|ASN1 OID|Signature Algorithm"'
  rodar 'openssl x509 -in ca/clientes/admin.crt -noout -subject -dates -ext extendedKeyUsage'
  rodar "openssl pkcs12 -in ca/clientes/admin.p12 -noout -info ${SENHA_P12:+-passin env:SENHA_P12}"
  rodar 'openssl verify -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt ca/intermediaria/servidor.crt ca/clientes/admin.crt'
  rodar 'openssl crl2pkcs7 -nocrl -certfile servidor/certs/cadeia.pem | openssl pkcs7 -print_certs -noout'
}

verificar3() {
  conferir "SANs do servidor iguais aos da ficha" 'openssl x509 -in ca/intermediaria/servidor.crt -noout -ext subjectAltName | grep -qF "DNS:intranet.rh-vertice.lab, DNS:rh.vertice.lab, DNS:localhost"'
  conferir "servidor e admin em ECDSA P-256" 'openssl x509 -in ca/intermediaria/servidor.crt -noout -text | grep -q "ASN1 OID: prime256v1" && openssl x509 -in ca/clientes/admin.crt -noout -text | grep -q "ASN1 OID: prime256v1"'
  conferir "servidor com serverAuth e admin com clientAuth" 'openssl x509 -in ca/intermediaria/servidor.crt -noout -ext extendedKeyUsage | grep -q "Server Authentication" && openssl x509 -in ca/clientes/admin.crt -noout -ext extendedKeyUsage | grep -q "Client Authentication"'
  conferir "servidor com 180 dias e admin com 60 dias" '[ "$(validade ca/intermediaria/servidor.crt)" = 180 ] && [ "$(validade ca/clientes/admin.crt)" = 60 ]'
  conferir "openssl verify aceita a cadeia do servidor e do admin" '[ "$(openssl verify -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt ca/intermediaria/servidor.crt ca/clientes/admin.crt | grep -c ": OK")" = 2 ]'
  conferir "cadeia.pem com servidor + intermediária" '[ "$(grep -c "BEGIN CERTIFICATE" servidor/certs/cadeia.pem)" = 2 ]'
  conferir "admin.p12 protegido por senha" 'openssl pkcs12 -in ca/clientes/admin.p12 -noout -passin pass: </dev/null; [ $? -ne 0 ]'
}

etapa4() {
  rodar './ca/emitir_cliente.sh descartavel'
  rodar 'openssl x509 -in ca/clientes/descartavel.crt -noout -serial'
  rodar './ca/revogar.sh clientes/descartavel.crt'
  rodar 'openssl crl -in ca/intermediaria/crl.pem -noout -text'
  rodar 'openssl verify -crl_check -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt -CRLfile ca/intermediaria/crl.pem ca/clientes/descartavel.crt'
}

verificar4() {
  SERIAL=$(openssl x509 -in ca/clientes/descartavel.crt -noout -serial | cut -d= -f2)
  conferir "openssl crl -text lista o descartável revogado ($SERIAL)" 'openssl crl -in ca/intermediaria/crl.pem -noout -text | grep -q "Serial Number: $SERIAL"'
  conferir "openssl verify recusa o descartável" 'openssl verify -crl_check -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt -CRLfile ca/intermediaria/crl.pem ca/clientes/descartavel.crt 2>&1 | grep -q "certificate revoked"'
  conferir "CRL da intermediária vale 7 dias" '[ "$(dias_entre "$(openssl crl -in ca/intermediaria/crl.pem -noout -lastupdate | cut -d= -f2)" "$(openssl crl -in ca/intermediaria/crl.pem -noout -nextupdate | cut -d= -f2)")" = 7 ]'
  conferir "certificados apontam a CRL no CRL Distribution Points" 'openssl x509 -in ca/intermediaria/servidor.crt -noout -ext crlDistributionPoints | grep -q "crl/intermediaria.crl"'
}

etapa5() {
  # Só acrescenta o /etc/hosts e o app/.env se ainda não estiverem prontos
  if ! grep -q "intranet.rh-vertice.lab" /etc/hosts; then
    rodar 'echo "127.0.0.1 intranet.rh-vertice.lab rh.vertice.lab" | sudo tee -a /etc/hosts'
  fi
  if ! grep -qE "^CHAVE_SESSAO=[0-9a-f]{64}$" app/.env 2>/dev/null; then
    # Gera as chaves sem mostrar os valores na saída
    printf "CHAVE_SESSAO=%s\nCHAVE_MESTRA=%s\n" "$(openssl rand -hex 32)" "$(openssl rand -hex 32)" > app/.env
    echo
    echo "(app/.env criado com chaves novas; os valores não entram na saída)"
  fi
  # Criada aqui, com o dono do usuário; se faltar, o Docker cria como root e a app não escreve nela
  mkdir -p app/dados
  rodar "$COMPOSE up -d --build"
  esperar_app
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -brief </dev/null'
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -tls1_2 </dev/null'
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -groups secp384r1 </dev/null'
  rodar 'openssl s_client -connect intranet.rh-vertice.lab:443 -ciphersuites TLS_CHACHA20_POLY1305_SHA256 </dev/null'
  rodar 'curl -sI --cacert ca/raiz/raiz.crt $URL/ | grep -i strict-transport'
  rodar 'curl -sI http://intranet.rh-vertice.lab/ | head -1'
  rodar 'curl -s http://intranet.rh-vertice.lab/crl/intermediaria.crl | openssl crl -inform DER -noout -issuer -lastupdate -nextupdate'
  rodar 'curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt $URL/admin'
  rodar 'curl -s --cacert ca/raiz/raiz.crt --cert ca/clientes/admin.crt --key ca/clientes/admin.key $URL/admin'
  rodar 'curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt --cert ca/clientes/descartavel.crt --key ca/clientes/descartavel.key $URL/admin'
  rodar "$COMPOSE exec -T nginx touch /etc/nginx/certs/teste"
  # Protocolos, suítes, curvas e forward secrecy: o que a ficha define.
  # Sem o testssl.sh instalado, usa a imagem Docker oficial dele.
  TESTSSL=testssl.sh
  if ! command -v testssl.sh > /dev/null; then
    TESTSSL="docker run --rm --add-host intranet.rh-vertice.lab:host-gateway drwetter/testssl.sh:3.2"
  fi
  RELATORIO=$(mktemp)
  rodar "$TESTSSL --quiet --color 0 -p -s -f -E \$URL | tee $RELATORIO"
}

verificar5() {
  local S_CLIENT="openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt"
  conferir "s_client mostra TLS 1.3" '$S_CLIENT -brief </dev/null 2>&1 | grep -q "Protocol version: TLSv1.3"'
  conferir "-tls1_2 é recusado" '! $S_CLIENT -tls1_2 </dev/null'
  conferir "curva secp384r1 e suíte ChaCha20, fora da ficha, recusadas" '! $S_CLIENT -groups secp384r1 </dev/null && ! $S_CLIENT -ciphersuites TLS_CHACHA20_POLY1305_SHA256 </dev/null'
  conferir "testssl.sh: só TLS 1.3 oferecido" 'grep -q "TLS 1.3 *offered" $RELATORIO && ! grep -qE "(SSLv[23]|TLS 1(\.[12])?) +offered" $RELATORIO'
  conferir "testssl.sh: só as suítes da ficha (AES-128-GCM e AES-256-GCM)" 'grep -q "x1301" $RELATORIO && grep -q "x1302" $RELATORIO && [ "$(grep -cE "^ x[0-9a-f]+ " $RELATORIO)" = 2 ]'
  conferir "testssl.sh: só as curvas da ficha (X25519 e P-256)" 'grep "Elliptic curves offered" $RELATORIO | grep -q X25519 && grep "Elliptic curves offered" $RELATORIO | grep -q prime256v1 && [ "$(grep "Elliptic curves offered" $RELATORIO | wc -w)" -eq 5 ]'
  conferir "HSTS ativo" 'curl -sI --cacert ca/raiz/raiz.crt $URL/ | grep -qi "strict-transport-security"'
  conferir "CRL publicada por HTTP" 'curl -sf http://intranet.rh-vertice.lab/crl/intermediaria.crl | openssl crl -inform DER -noout'
  conferir "/admin recusa quem não tem certificado (403)" '[ "$(curl -s -o /dev/null -w "%{http_code}" --cacert ca/raiz/raiz.crt $URL/admin)" = 403 ]'
  conferir "/admin aceita o certificado do admin" 'curl -s --cacert ca/raiz/raiz.crt --cert ca/clientes/admin.crt --key ca/clientes/admin.key $URL/admin | grep -q "Área administrativa"'
  conferir "nginx consulta a CRL: o descartável revogado na etapa 4 é recusado (400)" '[ "$(curl -s -o /dev/null -w "%{http_code}" --cacert ca/raiz/raiz.crt --cert ca/clientes/descartavel.crt --key ca/clientes/descartavel.key $URL/admin)" = 400 ]'
  conferir "chaves em volume somente leitura" '! $COMPOSE exec -T nginx touch /etc/nginx/certs/teste'
  rm -f "$RELATORIO"
}

etapa6() {
  if [ "$(uname)" = Darwin ]; then
    rodar 'sysctl -n machdep.cpu.brand_string hw.memsize'
  else
    rodar 'lscpu | head -15'
    rodar 'free -h'
  fi
  rodar "docker info --format '{{.NCPU}} CPUs, {{.MemTotal}} bytes de RAM para o Docker'"
  rodar "$COMPOSE up -d --build"
  esperar_app
  rodar 'curl -s -o /dev/null -w "cadastro: %{http_code}\n" --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/cadastro'
  for _ in 1 2 3; do
    rodar 'curl -s -o /dev/null -w "login: %{time_total}s\n" --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login'
  done
  rodar 'curl -s -o /dev/null -w "cadastro: %{http_code}\n" --cacert ca/raiz/raiz.crt -d "usuario=teste2&senha=senha12345" $URL/cadastro'
  rodar "$COMPOSE exec -T app python -c \"import sqlite3; [print(n, h) for n, h in sqlite3.connect('dados/usuarios.db').execute('SELECT nome, hash FROM usuarios')]\""
}

verificar6() {
  # Usuários novos, para o hash usar os parâmetros atuais do Argon2id
  local SUFIXO A B T
  SUFIXO=$(date +%H%M%S)
  A="verifica_a_$SUFIXO"
  B="verifica_b_$SUFIXO"
  curl -s -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=$A&senha=senha12345" "$URL/cadastro"
  curl -s -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=$B&senha=senha12345" "$URL/cadastro"
  # Mediana de 3 logins
  T=$(for _ in 1 2 3; do
        curl -s -o /dev/null -w "%{time_total}\n" --cacert ca/raiz/raiz.crt -d "usuario=$A&senha=senha12345" "$URL/login"
      done | sort -n | sed -n 2p)
  conferir "login leva o tempo-alvo (mediana de ${T}s, entre 0,35 e 0,65 s)" 'awk -v t="$T" "BEGIN { exit !(t >= 0.35 && t <= 0.65) }"'
  HASH_A=$(hash_de "$A")
  HASH_B=$(hash_de "$B")
  conferir "a mesma senha gera hashes diferentes" '[ -n "$HASH_A" ] && [ -n "$HASH_B" ] && [ "$HASH_A" != "$HASH_B" ]'
  conferir "hash guarda o salt e os parâmetros" 'case "$HASH_A" in "\$argon2id\$v=19\$m="*) true ;; *) false ;; esac'
}

# Hash gravado no banco para um usuário
hash_de() {
  $COMPOSE exec -T app python -c "import sqlite3; print(sqlite3.connect('dados/usuarios.db').execute('SELECT hash FROM usuarios WHERE nome = ?', ('$1',)).fetchone()[0])"
}

etapa7() {
  rodar 'curl -s -D - -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login | grep -i set-cookie'
  rodar 'curl -s -o /dev/null -c $SESSAO --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login'
  rodar 'grep sessao $SESSAO'
  rodar 'curl -s -b $SESSAO --cacert ca/raiz/raiz.crt $URL/ | grep Logado'
  rodar 'python3 falhas/falha7_token.py "$(grep sessao $SESSAO | awk "{print \$NF}")" teste2 | tee $SESSAO.token'
  FORJADO=$(awk 'END { print $NF }' "$SESSAO.token")
  rodar 'curl -s -b "sessao=$FORJADO" --cacert ca/raiz/raiz.crt $URL/ | grep -c Logado'
  rodar 'git check-ignore -v app/.env'
}

verificar7() {
  local COOKIE
  COOKIE=$(curl -s -D - -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" "$URL/login" | grep -i set-cookie)
  conferir "cookie com Secure, HttpOnly, SameSite e expiração" 'echo "$COOKIE" | grep -qi "; secure" && echo "$COOKIE" | grep -qi "httponly" && echo "$COOKIE" | grep -qi "samesite=strict" && echo "$COOKIE" | grep -qi "max-age="'
  conferir "token válido aceito" 'curl -s -b $SESSAO --cacert ca/raiz/raiz.crt $URL/ | grep -q "Logado como teste1"'
  conferir "token alterado rejeitado" '[ "$(curl -s -b "sessao=$FORJADO" --cacert ca/raiz/raiz.crt $URL/ | grep -c Logado)" = 0 ]'
  conferir "chave do HMAC fora do Git" 'git check-ignore -q app/.env'
}

etapa8() {
  BIN=app/dados/arquivos/teste1/contracheque.txt.bin
  echo
  echo "# BIN=$BIN"
  rodar 'curl -s -o /dev/null -c $SESSAO --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login'
  rodar 'printf "Contracheque sintetico de teste1: 5000 reais" > /tmp/contracheque.txt'
  rodar 'curl -s -o /dev/null -w "upload: %{http_code}\n" -b $SESSAO --cacert ca/raiz/raiz.crt -F "arquivo=@/tmp/contracheque.txt" $URL/upload'
  rodar 'xxd $BIN | head -5'
  rodar 'grep -c "Contracheque" $BIN'
  rodar 'cp $BIN /tmp/primeiro.bin'
  rodar 'curl -s -o /dev/null -b $SESSAO --cacert ca/raiz/raiz.crt -F "arquivo=@/tmp/contracheque.txt" $URL/upload'
  rodar 'cmp /tmp/primeiro.bin $BIN'
  rodar 'curl -s -b $SESSAO --cacert ca/raiz/raiz.crt $URL/download/contracheque.txt; echo'
  rodar 'inverter_ultimo_bit $BIN'
  rodar 'curl -s -w "\nstatus: %{http_code}\n" -b $SESSAO --cacert ca/raiz/raiz.crt $URL/download/contracheque.txt | grep -oE "Arquivo alterado[^<]*|status: [0-9]+"'
  rodar 'git check-ignore -v app/.env'
}

verificar8() {
  # Teste independente com outro arquivo: envia, confere, altera um byte e tenta baixar
  local ARQ=/tmp/verifica.txt V=app/dados/arquivos/teste1/verifica.txt.bin
  printf "Conteudo de verificacao da etapa 8" > "$ARQ"
  curl -s -o /dev/null -b "$SESSAO" --cacert ca/raiz/raiz.crt -F "arquivo=@$ARQ" "$URL/upload"
  conferir "conteúdo em disco ilegível" '[ -s $V ] && ! grep -q "verificacao" $V'
  conferir "download do arquivo íntegro devolve o original" 'curl -s -b $SESSAO --cacert ca/raiz/raiz.crt $URL/download/verifica.txt | cmp -s - $ARQ'
  inverter_ultimo_bit "$V"
  conferir "um byte alterado faz o download falhar" '[ "$(curl -s -o /dev/null -w "%{http_code}" -b $SESSAO --cacert ca/raiz/raiz.crt $URL/download/verifica.txt)" = 500 ]'
  conferir "chave mestra fora do Git" 'git check-ignore -q app/.env'
}

# ---------- Execução ----------

SAIDA=$(arquivo_de_saida "$PASTA" "etapa-0$N")
{
  cabecalho "etapa-0$N"
  "etapa$N"
  echo
  echo "== Verificação da etapa $N =="
  "verificar$N"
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
RESULTADO=${PIPESTATUS[0]}
echo
echo "Saída gravada em $SAIDA"
exit "$RESULTADO"
