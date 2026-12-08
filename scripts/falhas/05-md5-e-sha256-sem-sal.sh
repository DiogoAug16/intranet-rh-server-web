#!/usr/bin/env bash
# Falha 5: senhas em MD5 e SHA-256 sem sal. O falhas/falha5_dicionario.py mede o ataque de
# dicionário contra MD5, SHA-256 sem sal e o Argon2id da app. Não mexe no servidor.
N=5
source "$(dirname "$0")/comum.sh"

falha() {
  rodar "$PY falhas/falha5_dicionario.py"
  secao "Correção: a app guarda as senhas com Argon2id e salt aleatório"
  rodar 'grep -n "PasswordHasher(" app/seguranca/senhas.py'
}

executar_falha
