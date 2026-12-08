#!/usr/bin/env bash
# Etapa 7: sessão. Confere os atributos do cookie e forja um token trocando o usuário.
# Verificação: um token alterado é rejeitado; os atributos do cookie aparecem.
N=7
source "$(dirname "$0")/comum.sh"
exigir_etapa_anterior

etapa() {
  rodar 'curl -s -D - -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login | grep -i set-cookie'
  rodar 'curl -s -o /dev/null -c $SESSAO --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login'
  rodar 'grep sessao $SESSAO'
  rodar 'curl -s -b $SESSAO --cacert ca/raiz/raiz.crt $URL/ | grep Logado'
  rodar 'python3 falhas/falha7_token.py "$(grep sessao $SESSAO | awk "{print \$NF}")" teste2 | tee $SESSAO.token'
  FORJADO=$(awk 'END { print $NF }' "$SESSAO.token")
  rodar 'curl -s -b "sessao=$FORJADO" --cacert ca/raiz/raiz.crt $URL/ | grep -c Logado'
  rodar 'git check-ignore -v app/.env'
}

verificar() {
  local COOKIE
  COOKIE=$(curl -s -D - -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" "$URL/login" | grep -i set-cookie)
  conferir "cookie com Secure, HttpOnly, SameSite e expiração" 'echo "$COOKIE" | grep -qi "; secure" && echo "$COOKIE" | grep -qi "httponly" && echo "$COOKIE" | grep -qi "samesite=strict" && echo "$COOKIE" | grep -qi "max-age="'
  conferir "token válido aceito" 'curl -s -b $SESSAO --cacert ca/raiz/raiz.crt $URL/ | grep -q "Logado como teste1"'
  conferir "token alterado rejeitado" '[ "$(curl -s -b "sessao=$FORJADO" --cacert ca/raiz/raiz.crt $URL/ | grep -c Logado)" = 0 ]'
  conferir "chave do HMAC fora do Git" 'git check-ignore -q app/.env'
}

executar_etapa
