# Servidor Web Seguro e Laboratório de Falhas Controladas: Ficha 05

Trabalho da disciplina de Segurança de Dados, do curso de Engenharia da Computação. Montamos
um servidor web com HTTPS e uma autoridade certificadora (CA) própria. Depois provocamos sete
falhas de propósito, para ver como cada uma aparece, como a detectamos e como a corrigimos.

O cenário é a intranet de RH da RH Vértice, uma empresa fictícia. Os funcionários entram com
usuário e senha e guardam documentos, como holerites. Só o administrador abre a área `/admin`,
e para isso precisa de um certificado digital instalado no navegador. Rodamos tudo num
laboratório isolado, com dados 100% sintéticos.

## Objetivo

O enunciado pede que a equipe entenda por que cada proteção existe, além de colocá-la para
funcionar. Por isso cada proteção do projeto responde a um ataque específico, e a Parte 2 desliga
algumas delas de propósito para mostrar o ataque acontecendo:

| Proteção | Ataque que ela impede |
|---|---|
| HTTPS só com TLS 1.3 e cifras fortes | Alguém na rede lê ou altera o tráfego |
| CA própria com raiz e intermediária | Um servidor falso se passa pelo site |
| Certificado de cliente (mTLS) no `/admin` | Quem descobre uma senha entra na área administrativa |
| CRL (lista de revogados) | Um certificado vazado ou de um admin desligado continua valendo |
| Argon2id nas senhas | Quem copia o banco descobre as senhas por força bruta |
| Cookie `Secure`/`HttpOnly`/`SameSite` e token com HMAC | Alguém rouba a sessão ou altera o token para virar outro usuário |
| AES-GCM com uma chave por arquivo | Quem copia o disco lê ou altera os documentos sem ser percebido |

## Ficha 05

| Item | Valor |
|---|---|
| Domínio principal | `intranet.rh-vertice.lab` |
| SANs | `intranet.rh-vertice.lab`, `rh.vertice.lab`, `localhost` |
| Validade | Raiz 12 anos · Intermediária 6 anos · Servidor 180 dias · Cliente 60 dias |
| Assinatura | CAs: RSA 4096 · Servidor e cliente: ECDSA P-256 |
| TLS | Somente 1.3 · Curvas X25519, secp256r1 · Suítes `TLS_AES_128_GCM_SHA256`, `TLS_AES_256_GCM_SHA384` |
| Argon2id | ~500 ms · memória máx. 1 GiB · 2 threads |

## Visão geral

O enunciado divide o trabalho em duas partes. Na Parte 1, cada etapa depende da anterior e só
termina quando a verificação dela passa. A Parte 2 parte da versão estável salva no Git, e
provocamos cada falha numa branch separada.

```mermaid
flowchart LR
    subgraph p1["Parte 1: Construção"]
        e1["1. Ambiente<br/>e ficha"] --> e2["2. CA raiz e<br/>intermediária"]
        e2 --> e3["3. Certificados<br/>servidor e cliente"]
        e3 --> e4["4. CRL"]
        e4 --> e5["5. Servidor<br/>nginx"]
        e5 --> e6["6. Login<br/>Argon2id"]
        e6 --> e7["7. Sessão<br/>HMAC"]
        e7 --> e8["8. Dados em<br/>repouso"]
    end
    e8 --> git["Versão estável<br/>commitada no Git"]
    subgraph p2["Parte 2: Falhas controladas"]
        f["Uma branch por falha:<br/>hipótese → execução → evidência<br/>→ correção → reteste"]
    end
    git --> f
```

## Arquitetura em resumo

O nginx é a única porta de entrada. Ele negocia o TLS, confere o certificado de cliente e
repassa as requisições para a app FastAPI, que fica só na rede interna do Docker. A CA própria
emite os certificados do servidor e do administrador, e a app guarda os hashes das senhas e os
documentos cifrados no volume `app/dados/`.

```mermaid
flowchart LR
    nav["Navegador do funcionário<br/>(raiz da CA instalada)"]
    adm["Navegador do admin<br/>(raiz + admin.p12)"]

    subgraph docker["Docker"]
        nginx["nginx<br/>portas 80 e 443"]
        app["App FastAPI (uvicorn)<br/>porta 5000, só interna"]
    end

    db[("app/dados/usuarios.db<br/>hashes Argon2id")]
    arq[("app/dados/arquivos/<br/>documentos cifrados")]
    env["app/.env<br/>CHAVE_SESSAO e CHAVE_MESTRA"]

    nav -- "HTTPS" --> nginx
    adm -- "HTTPS + certificado de cliente" --> nginx
    nginx -- "HTTP na rede interna" --> app
    app --> db
    app --> arq
    env -.-> app
```

Os detalhes, com o caminho de uma requisição e a cadeia de certificados, estão em
[`docs/arquitetura.md`](docs/arquitetura.md).

## Início rápido

Precisa de OpenSSL 3, Docker e Python 3. Os comandos partem da raiz do repositório, e o
passo a passo completo está em [`docs/instalacao.md`](docs/instalacao.md).

```bash
echo "127.0.0.1 intranet.rh-vertice.lab rh.vertice.lab" | sudo tee -a /etc/hosts
python3 -m venv .venv && source .venv/bin/activate && pip install -r requirements.txt

# Parte 1: cada etapa roda na ordem e só termina quando a verificação passa
./scripts/etapas.sh 1   # ... até ./scripts/etapas.sh 8

# Parte 2: falhas 5 e 6 por script; as outras seguem docs/falhas.md
./scripts/falhas.sh 5

# Para recomeçar do zero (pede confirmação)
./scripts/limpar.sh
```

Depois da etapa 5, a intranet responde em `https://intranet.rh-vertice.lab`.

## Documentação

| Documento | Conteúdo |
|---|---|
| [`docs/instalacao.md`](docs/instalacao.md) | Pré-requisitos, como rodar, como usar e problemas comuns |
| [`docs/arquitetura.md`](docs/arquitetura.md) | Arquitetura, cadeia de certificados e estrutura de pastas |
| [`docs/funcionamento.md`](docs/funcionamento.md) | Como cada etapa funciona e como verificar à mão |
| [`docs/falhas.md`](docs/falhas.md) | Parte 2: as sete falhas controladas, com o roteiro de cada uma |
| [`docs/caderno.md`](docs/caderno.md) | Caderno de laboratório e scripts de coleta |
| [`caderno/`](caderno/) | Registros do laboratório: `etapas/` e `falhas/` |

## Regras do trabalho

- Não criamos algoritmo criptográfico próprio. Usamos OpenSSL, `cryptography`, `argon2-cffi` e
  `hmac`/`hashlib` da biblioteca padrão.
- O servidor aceita só TLS 1.3, exceto durante a falha 4.
- Provocamos as falhas apenas no ambiente da equipe.
- Nenhum segredo vai para o repositório e nenhum dado é real. As chaves do projeto não saem do
  laboratório.
- Declaramos no relatório o uso de IA, com os principais prompts e uma análise crítica de onde
  ela errou. As evidências vêm de comandos que rodamos nas nossas máquinas.

Referências: Ristić, *Bulletproof TLS and PKI* · Aumasson, *Serious Cryptography* ·
RFC 5280, 8446 e 9106 · Mozilla Server Side TLS · NIST SP 800-52 Rev. 2.
