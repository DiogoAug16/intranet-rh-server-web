#!/usr/bin/env bash
# Etapa 6: login com Argon2id. Registra o hardware, cadastra teste1 e teste2 com a mesma senha e
# mede o login. Verificação: o login leva o tempo-alvo; a mesma senha gera hashes diferentes.
# A medição das 24 combinações (app/medir_argon2.py) fica à parte, porque leva alguns minutos.
N=6
source "$(dirname "$0")/comum.sh"
exigir_etapa_anterior

# Hash gravado no banco para um usuário
hash_de() {
  $COMPOSE exec -T app python -c "import sqlite3; print(sqlite3.connect('dados/usuarios.db').execute('SELECT hash FROM usuarios WHERE nome = ?', ('$1',)).fetchone()[0])"
}

etapa() {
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

verificar() {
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

executar_etapa
