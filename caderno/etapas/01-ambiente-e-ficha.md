# Etapa 1: ambiente e ficha

- Data e hora: 05/12/2026, 00:37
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
`./scripts/etapas.sh 1`.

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

Saída de `./scripts/etapas.sh 1`. Os trechos abaixo vêm da saída sem edição; `[...]`
marca linhas omitidas.

```text
$ git status --short
 M .gitignore
 M README.md
 M app/Dockerfile
 D app/app.py
 M app/medir_argon2.py
 M app/templates/admin.html
 M app/templates/base.html
 M app/templates/index.html
 D caderno/01-ambiente-e-ficha.md
 D falhas/README.md
 M falhas/falha5_dicionario.py
?? app/banco.py
?? app/config.py
?? app/main.py
?? app/paginas.py
?? app/rotas/
?? app/seguranca/
?? app/static/
?? caderno/etapas/
?? caderno/falhas/
?? docs/arquitetura.md
?? docs/caderno.md
?? docs/falhas.md
?? docs/funcionamento.md
?? docs/instalacao.md
?? scripts/

$ git check-ignore -v ca/raiz/raiz.key ca/intermediaria/intermediaria.key servidor/certs/servidor.key ca/clientes/admin.p12 app/.env
.gitignore:5:ca/raiz/	ca/raiz/raiz.key
.gitignore:6:ca/intermediaria/	ca/intermediaria/intermediaria.key
.gitignore:8:servidor/certs/	servidor/certs/servidor.key
.gitignore:7:ca/clientes/	ca/clientes/admin.p12
.gitignore:4:.env	app/.env
```

Verificação automática do `etapas.sh`:

```text
== Verificação da etapa 1 ==
  [ok]     README com a tabela da Ficha 05
  [ok]     nenhuma chave, .p12 ou .env versionado
  [ok]     nenhuma chave, .p12 ou .env pendente no git status

Etapa 1 concluída: a verificação passou.
```

## Conclusão

A hipótese se confirmou. As chaves das CAs, do servidor e do admin já existiam, e o
`git status` não listou nenhuma delas: aparecem só o README, o código, a documentação, o caderno e
os scripts. O `git check-ignore` apontou a regra do `.gitignore` que bloqueia cada um dos cinco
caminhos testados, incluindo o `app/.env`, que guarda as chaves da app. A verificação conferiu
também que o README traz a tabela da Ficha 05 e que nenhuma chave, `.p12` ou `.env` está
versionado.

