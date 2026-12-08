#!/usr/bin/env bash
# Falha 6: nonce reutilizado no AEAD. O falhas/falha6_nonce.py cifra duas mensagens com o mesmo
# nonce e recupera a segunda pelo XOR, sem a chave. Não mexe no servidor.
N=6
source "$(dirname "$0")/comum.sh"

falha() {
  rodar "$PY falhas/falha6_nonce.py"
  secao "Correção: a app sorteia um nonce novo a cada cifragem"
  rodar 'grep -n "os.urandom(TAM_NONCE)" app/seguranca/cifragem.py'
}

executar_falha
