#!/usr/bin/env bash
# Falha 7: cookie e token desprotegidos. Tira Secure e HttpOnly do cookie e o HMAC do token, serve a
# app por HTTP em 127.0.0.1:8080, grava a captura com o tshark e forja um token. No fim, restaura os
# arquivos do último commit. O Wireshark fica de fora: a entrada no caderno diz o que conferir nele.
N=7
source "$(dirname "$0")/comum.sh"

ARQUIVOS="app/rotas/contas.py app/seguranca/sessao.py compose.yaml"
exigir_sem_alteracoes $ARQUIVOS

corrigir() {
  rodar "git restore --source=HEAD $ARQUIVOS"
  rodar 'docker compose up -d --build'
  esperar_app
}

falha() {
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
  rodar "git diff --stat $ARQUIVOS"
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
  pausar "Abra http://127.0.0.1:8080 e faça login: a página funciona sem TLS, e o cookie não tem Secure nem HttpOnly"

  secao "Correção: arquivos de volta ao último commit e app reconstruída"
  corrigir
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

executar_falha corrigir
