# Etapa 1: ambiente e ficha

- Data e hora: 05/12/2026, 23:45
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Objetivo

Organizar o repositório e anotar o que a ficha exige antes de gerar qualquer chave.

## O que a verificação precisa mostrar

- README com a ficha.
- Nenhuma chave no repositório.

## Parâmetros da Ficha 05

| Item | Valor |
|---|---|
| Domínio principal | intranet.rh-vertice.lab |
| SANs | intranet.rh-vertice.lab; rh.vertice.lab; localhost |
| Validade | Raiz 12 anos · Intermediária 6 anos · Servidor 180 dias · Cliente 60 dias |
| Assinatura | CAs: RSA 4096 · Servidor e cliente: ECDSA P-256 |
| TLS | Somente TLS 1.3 · Curvas X25519, secp256r1 · Suítes TLS_AES_128_GCM_SHA256, TLS_AES_256_GCM_SHA384 |
| Argon2id | ~500 ms · memória máx. 1 GiB · 2 threads |

## Hipótese

Esperamos que o `git status` liste só código, configuração e documentação, sem nenhum
arquivo de chave, porque o `.gitignore` bloqueia `*.key`, `*.p12`, `.env` e as pastas que os
scripts geram. O `git check-ignore` deve apontar uma regra do `.gitignore` para cada caminho de
chave e para o `app/.env`.

## Comandos

Para rodar a etapa, conferir a verificação e gravar a saída em `caderno/etapas/saidas/`:
`./scripts/etapas/01-ambiente-e-ficha.sh`.

Rode a partir da raiz do repositório.

```bash
git init
cat .gitignore
git status --short

# Depois das etapas 2 e 3: o Git precisa ignorar todas as chaves e o .env
git check-ignore -v ca/raiz/raiz.key ca/intermediaria/intermediaria.key \
  servidor/certs/servidor.key ca/clientes/admin.p12 app/.env
git status --short
```

## Evidência

Saída de `./scripts/etapas/01-ambiente-e-ficha.sh` (`saidas/etapa-01-20261205-234519.txt`). Os trechos abaixo vêm da saída sem edição; `[...]`
marca linhas omitidas.

```text
$ git status --short
 M .gitignore
 D caderno/etapas/saidas/etapa-01-20261204-234007.txt
[...]
 D caderno/falhas/saidas/falha-07.pcap
 M docs/falhas.md
 D docs/instalacao.md
 M scripts/limpar.sh
?? docs/instalacao_e_uso.md

$ git check-ignore -v ca/raiz/raiz.key ca/intermediaria/intermediaria.key servidor/certs/servidor.key ca/clientes/admin.p12 app/.env
.gitignore:5:ca/raiz/	ca/raiz/raiz.key
.gitignore:6:ca/intermediaria/	ca/intermediaria/intermediaria.key
.gitignore:8:servidor/certs/	servidor/certs/servidor.key
.gitignore:7:ca/clientes/	ca/clientes/admin.p12
.gitignore:4:.env	app/.env
```

Verificação automática do script da etapa:

```text
== Verificação da etapa 1 ==
  [ok]     README com a tabela da Ficha 05
  [ok]     nenhuma chave, .p12 ou .env versionado
  [ok]     nenhuma chave, .p12 ou .env pendente no git status

Etapa 1 concluída: a verificação passou.
```

## Conclusão

A hipótese se confirmou. O `git status` lista só documentação, scripts e as saídas antigas do
caderno, que apagamos antes desta execução (as linhas `D`), sem nenhum arquivo de chave. Nesta execução, a CA e as chaves ainda não existiam, porque a
etapa 1 roda antes de qualquer chave ser gerada. Mesmo assim, o `git check-ignore` apontou a regra do
`.gitignore` para cada um dos cinco caminhos testados, incluindo o `app/.env`: as chaves das etapas
seguintes já nascem ignoradas. A verificação conferiu também que o README traz a tabela da Ficha 05
e que nenhuma chave, `.p12` ou `.env` está versionado.

A Figura 1 mostra como o repositório está organizado. As pastas `ca/`, `servidor/` e `app/`
montam o laboratório; `scripts/`, `falhas/`, `tests/` e `caderno/` rodam e registram as etapas e
as falhas; o `README.md` e a `docs/` explicam o projeto. As chaves, o `admin.p12`, o `app/.env` e
os arquivos cifrados nascem nas pastas da última faixa, que o `.gitignore` deixa fora do Git.

![Três grupos de pastas: o laboratório (ca/, servidor/, app/ e compose.yaml), testes e evidências (scripts/, falhas/, tests/ e caderno/) e documentação (README.md e docs/); abaixo, as pastas geradas na máquina e fora do Git: ca/raiz/, ca/intermediaria/, ca/clientes/, servidor/certs/, app/.env e app/dados/](img/etapa-01-repositorio.png)

*Figura 1: as pastas do repositório e o que o `.gitignore` deixa fora do Git.*
