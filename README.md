# Servidor Web Seguro e Laboratório de Falhas Controladas: Ficha 05

Trabalho da disciplina de Segurança de Sistemas, do curso de Engenharia da Computação. Montamos
um servidor web com HTTPS e uma autoridade certificadora (CA) própria. Depois provocamos sete
falhas de propósito, para ver como cada uma aparece, como a detectamos e como a corrigimos.

O cenário é a intranet de RH da RH Vértice, uma empresa fictícia. Os funcionários entram com
usuário e senha e guardam documentos, como contracheques. Só o administrador abre a área `/admin`,
e para isso precisa de um certificado digital instalado no navegador.

O relatório do trabalho é o [caderno de laboratório](caderno/README.md): uma entrada por etapa e
por falha, com hipótese, comandos, evidência e conclusão. A pasta `docs/` explica o projeto.

## Objetivo

Além de colocar cada proteção para funcionar, precisamos entender por que ela existe. Por isso
cada proteção do projeto responde a um ataque específico, e na Parte 2 desligamos algumas delas de
propósito para mostrar o ataque acontecendo:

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

Roda em Linux, macOS e Windows (pelo WSL 2) e precisa de OpenSSL 3, Docker e Python 3.11 ou mais
novo. Os comandos partem da raiz do repositório, e o passo a passo completo, com as diferenças de
cada sistema, está em [`docs/instalacao_e_uso.md`](docs/instalacao_e_uso.md).

```bash
echo "127.0.0.1 intranet.rh-vertice.lab rh.vertice.lab" | sudo tee -a /etc/hosts
python3 -m venv .venv && source .venv/bin/activate && pip install -r requirements.txt
pytest                  # testes da sessão e da cifragem

# Parte 1: cada etapa roda na ordem e só termina quando a verificação passa
./scripts/etapas/todas.sh   # ou uma de cada vez: ./scripts/etapas/01-ambiente-e-ficha.sh ... 08-dados-em-repouso.sh

# Parte 2: cada falha inteira, da injeção ao reteste
./scripts/falhas/todas.sh   # ou uma de cada vez: ./scripts/falhas/01-certificado-vencido-ou-san-errado.sh ... 07

# Para recomeçar do zero (pede confirmação)
./scripts/limpar.sh
```

Depois da etapa 5, a intranet responde em `https://intranet.rh-vertice.lab`.

## Documentação

O índice completo, com a ordem de leitura, está em [`docs/README.md`](docs/README.md).

| Documento | Conteúdo |
|---|---|
| [`docs/instalacao_e_uso.md`](docs/instalacao_e_uso.md) | Pré-requisitos, passo a passo completo, como recomeçar e problemas comuns |
| [`docs/arquitetura.md`](docs/arquitetura.md) | Componentes, cadeia de certificados, rotas e estrutura de pastas |
| [`docs/funcionamento.md`](docs/funcionamento.md) | Como cada etapa funciona e como verificar à mão |
| [`docs/scripts.md`](docs/scripts.md) | O que cada script faz e o que a verificação de cada etapa confere |
| [`docs/falhas.md`](docs/falhas.md) | Parte 2: o que é cada falha, o risco e a correção |
| [`docs/glossario.md`](docs/glossario.md) | Termos e siglas |

## Estrutura do repositório

Cada pasta tem um `README.md` com o índice dos próprios arquivos. Na raiz ficam o `compose.yaml`
(nginx e app), o `requirements.txt` (dependências com versões fixas) e o `.gitattributes`.

| Pasta | Conteúdo |
|---|---|
| [`ca/`](ca/) | Scripts e configuração da CA raiz e intermediária |
| [`servidor/`](servidor/) | Configuração do nginx |
| [`app/`](app/) | Intranet em FastAPI: rotas, segurança, templates e estilo |
| [`tests/`](tests/) | Testes pytest da sessão e da cifragem |
| [`scripts/`](scripts/) | Scripts que rodam as etapas e as falhas e limpam o laboratório |
| [`falhas/`](falhas/) | Scripts Python das falhas 5, 6 e 7 |
| [`caderno/`](caderno/) | **O relatório:** entradas das etapas e das falhas e as saídas gravadas |
| [`docs/`](docs/) | Esta documentação, o enunciado e os slides das aulas |

## Autores

| Nome | Curso |
|---|---|
| Diogo Augusto | Engenharia da Computação, IFMT |
| Lucas Ribeiro | Engenharia da Computação, IFMT |

Trabalho da disciplina de Segurança de Sistemas, ministrada pelo Prof. Dr. Ruy de Oliveira.

## Referências

O enunciado e os slides das aulas que a documentação usa estão em
[`docs/referencias/`](docs/referencias/), junto com a tabela de cada figura de terceiros do
caderno, com o número da figura e a licença.

### Sites e tutoriais

- [Cloudflare: Como funciona o SSL?](https://www.cloudflare.com/pt-br/learning/ssl/how-does-ssl-work/). Handshake do TLS e papel do certificado (etapas 3 e 5).
- [Cloudflare: Erros de certificado SSL e como corrigi-los](https://www.cloudflare.com/pt-br/learning/ssl/common-errors/). Certificado vencido e nome que não confere (falha 1).
- [MongoDB Docs: Certificado OpenSSL CA para teste](https://www.mongodb.com/pt-br/docs/manual/appendix/security/appendixA-openssl-ca/). Raiz e intermediária a partir de um arquivo de configuração do OpenSSL (etapa 2).
- [Jamie Nguyen: OpenSSL Certificate Authority](https://jamielinux.com/docs/openssl-certificate-authority/). CA com raiz, intermediária, certificados de servidor e de cliente e CRL com `openssl ca` (etapas 2 a 4).
- [SSD Nodes: mTLS no nginx, certificados de cliente com CA privada](https://www.ssdnodes.com/learn/lang/pt/mtls-client-certificates-nginx). Certificado de cliente com `clientAuth` e nginx pedindo o certificado (etapas 3 e 5).
- [MDN: Cookies HTTP](https://developer.mozilla.org/pt-BR/docs/Web/HTTP/Guides/Cookies). Atributos `Secure`, `HttpOnly` e `SameSite` (etapa 7, falha 7).
- [OWASP: Password Storage Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html). Argon2id com sal no lugar de MD5 e SHA-256 (etapa 6, falha 5).

### Imagens e artigos usados no caderno

- [BNDES: Autenticação Mútua TLS](https://www.bndes.gov.br/sbn/BNDES_online/Arquivos/BNDES-Online-Autenticacao-Mutua-TLS.pdf). Cadeia de certificados de um site real (etapa 2).
- [SectigoStore: What Is a CRL?](https://sectigostore.com/blog/what-is-a-crl-a-certificate-revocation-list-explained/). Consulta à lista de revogação (etapa 4).
- Kurose e Ross, slides do cap. 8: [9.ª ed.](https://www.sfu.ca/~ljilja/ENSC427/News/Kurose_Ross/Chapter_8_v9.0.pdf), handshake do TLS 1.3 (etapa 5), e [3.ª ed. em português](https://www.ic.unicamp.br/~rdahab/cursos/inf541/09/Welcome_files/material_didatico/KuroseRoss_Cap8.pdf), resumo de mensagem (etapa 6).
- [Exploitr: armazenamento de senhas com Argon2id, bcrypt e scrypt](https://exploitr.com/articles/password-storage-argon2id-bcrypt-scrypt/). Os três parâmetros do Argon2id (etapa 6).
- [Biryukov, Dinu e Khovratovich: especificação do Argon2](https://github.com/P-H-C/phc-winner-argon2/blob/master/argon2-specs.pdf). Matriz de memória do Argon2 (etapa 6).
- [Hive Systems: Are your passwords in the green? (2025)](https://www.hivesystems.com/blog/are-your-passwords-in-the-green-2025). Tempo de força bruta por tipo de senha (etapa 6, falha 5).
- [Okta: HMAC](https://www.okta.com/pt-br/identity-101/hmac/). Autenticação de mensagem com chave (etapa 7).
- [NIST: SP 800-38D](https://nvlpubs.nist.gov/nistpubs/Legacy/SP/nistspecialpublication800-38d.pdf). Modo GCM (etapa 8).
- [Google Cloud: Envelope encryption](https://docs.cloud.google.com/kms/docs/envelope-encryption). Cifragem em envelope com DEK e chave mestra (etapa 8).
- [Sotirov, Stevens et al.: MD5 considered harmful today](https://marc-stevens.nl/research/hashclash/rogue-ca/). CA falsa criada com colisão de MD5 (falha 2).
- [Prof. Marcelo Keese Albertini (FACOM/UFU): aula 4b](https://www.facom.ufu.br/~albertini/2sem2023/seguranca/aulas/aula04b-nocoes-fortes.pdf). Modos CBC e CTR (falhas 4 e 6).
- [NCC Group: Cryptopals, Exploiting CBC Padding Oracles](https://nccgroup.com/sg/research-blog/cryptopals-exploiting-cbc-padding-oracles). Padding oracle num bloco CBC (falha 4).
- [Auth0: Adding Salt to Hashing](https://auth0.com/blog/adding-salt-to-hashing-a-better-way-to-store-passwords/). Mesma senha sem sal e com sal (falha 5).
- [Sysdig: Session Hijacking](https://www.sysdig.com/learn-cloud-native/session-hijacking). Roubo de sessão com o token copiado (falha 7).
