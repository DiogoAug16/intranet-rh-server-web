#!/usr/bin/env bash
# Etapa 1: ambiente e ficha. Mostra o .gitignore e prova que o Git já ignora as chaves e o
# app/.env antes de eles existirem. Verificação: README com a ficha; nenhuma chave no repositório.
N=1
source "$(dirname "$0")/comum.sh"

etapa() {
  rodar 'cat .gitignore'
  rodar 'git status --short'
  rodar 'git check-ignore -v ca/raiz/raiz.key ca/intermediaria/intermediaria.key servidor/certs/servidor.key ca/clientes/admin.p12 app/.env'
}

verificar() {
  conferir "README com a tabela da Ficha 05" 'grep -q "## Ficha 05" README.md && grep -q "intranet.rh-vertice.lab" README.md'
  conferir "nenhuma chave, .p12 ou .env versionado" '! git ls-files | grep -qE "\.key$|\.p12$|(^|/)\.env$"'
  conferir "nenhuma chave, .p12 ou .env pendente no git status" '! git status --porcelain -uall | grep -qE "\.key$|\.p12$|(^|/)\.env$"'
}

executar_etapa
