# Documentação

Comece pelo [README do projeto](../README.md), que traz o contexto, o objetivo e a visão geral.
Depois, leia os documentos nesta ordem:

| # | Documento | Conteúdo |
|---|---|---|
| 1 | [`instalacao_e_uso.md`](instalacao_e_uso.md) | Pré-requisitos, passo a passo completo, como recomeçar, como usar e problemas comuns |
| 2 | [`arquitetura.md`](arquitetura.md) | Componentes, caminho de uma requisição, cadeia de certificados, rotas e estrutura de pastas |
| 3 | [`funcionamento.md`](funcionamento.md) | Como cada etapa da Parte 1 funciona e como verificar à mão |
| 4 | [`scripts.md`](scripts.md) | O que cada script faz e o que a verificação de cada etapa confere |
| 5 | [`falhas.md`](falhas.md) | Parte 2: o que é cada falha, o risco, a evidência esperada e a correção |
| 6 | [`glossario.md`](glossario.md) | Termos e siglas |

O enunciado do trabalho, com as dez fichas de configuração, e os slides das aulas que a
documentação usa ficam em [`referencias/`](referencias/).

## Onde achar cada assunto

| Assunto | Documento |
|---|---|
| Instalar e rodar do zero | [`instalacao_e_uso.md`](instalacao_e_uso.md#passo-a-passo-completo) |
| Recomeçar o laboratório | [`instalacao_e_uso.md`](instalacao_e_uso.md#recomeçar-do-zero) |
| Instalar a raiz e o `admin.p12` no navegador | [`instalacao_e_uso.md`](instalacao_e_uso.md#como-usar) |
| Erros comuns | [`instalacao_e_uso.md`](instalacao_e_uso.md#problemas-comuns) |
| Como a CA assina e por que RSA 4096 | [`funcionamento.md`](funcionamento.md#como-a-ca-assina-um-certificado) |
| O que o cliente confere num certificado | [`funcionamento.md`](funcionamento.md#o-que-o-cliente-confere) |
| Configuração do nginx (TLS, HSTS, mTLS) | [`funcionamento.md`](funcionamento.md#etapa-5-servidor-web) |
| Parâmetros do Argon2id | [`funcionamento.md`](funcionamento.md#etapa-6-login-com-argon2id) |
| Formato do arquivo cifrado | [`funcionamento.md`](funcionamento.md#etapa-8-dados-em-repouso) |
| Módulos da app | [`arquitetura.md`](arquitetura.md#estrutura-de-pastas) |
| O que cada verificação confere | [`scripts.md`](scripts.md#o-que-a-verificação-de-cada-etapa-confere) |
| Comandos de cada falha | [`../caderno/falhas/`](../caderno/falhas/) |
