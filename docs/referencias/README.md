# Referências

O enunciado do trabalho e os slides das aulas do Prof. Dr. Ruy de Oliveira (IFMT) que a
documentação usa.

| Arquivo | Conteúdo | Onde aparece |
|---|---|---|
| [`enunciado.pdf`](enunciado.pdf) | Enunciado do trabalho, com as dez fichas de configuração | Em toda a documentação |
| [`aula-primos-e-aritmetica-modular.pdf`](aula-primos-e-aritmetica-modular.pdf) | Números primos e aritmética modular | Base do RSA das CAs, em [`funcionamento.md`](../funcionamento.md#por-que-rsa-4096) |
| [`aula-rsa.pdf`](aula-rsa.pdf) | RSA: φ(n), Teorema de Euler e inverso modular | Geração das chaves e exemplo em Python, em [`funcionamento.md`](../funcionamento.md#por-que-rsa-4096) |
| [`aula-certificados-digitais.pdf`](aula-certificados-digitais.pdf) | Estrutura X.509, cadeia de confiança, TLS e revogação | Etapas 2 a 5 de [`funcionamento.md`](../funcionamento.md) |
| [`aula-hashing.pdf`](aula-hashing.pdf) | Funções hash, salt, ataque de dicionário e algoritmos lentos para senhas | Argon2id em [`funcionamento.md`](../funcionamento.md#etapa-6-login-com-argon2id) e a falha 5 |
| [`aula-criptografia-simetrica.pdf`](aula-criptografia-simetrica.pdf) | XOR, AES, modos ECB, CBC, CTR e GCM e o nonce do AES-GCM | Arquivos cifrados em [`funcionamento.md`](../funcionamento.md#etapa-8-dados-em-repouso) e as falhas 4 e 6 |
| [`aula-aes-exemplo-numerico.pdf`](aula-aes-exemplo-numerico.pdf) | AES-128 passo a passo: expansão da chave e as quatro transformações de cada rodada | Base do AES usado nos arquivos e nas suítes do TLS |
| [`aula-criptografia-assimetrica.pdf`](aula-criptografia-assimetrica.pdf) | Diffie-Hellman, ECDHE e RSA | Troca de chaves do TLS 1.3 em [`funcionamento.md`](../funcionamento.md#etapa-5-servidor-web) |
| [`aula-cadeia-de-confianca-openssl.pdf`](aula-cadeia-de-confianca-openssl.pdf) | Verificação da cadeia com o OpenSSL | Conferência manual da assinatura em [`funcionamento.md`](../funcionamento.md#como-a-ca-assina-um-certificado) e comandos de [`funcionamento.md`](../funcionamento.md#verificações-à-mão) |

## Artigos consultados

| Artigo | Conteúdo | Onde aparece |
|---|---|---|
| [Exploitr: armazenamento de senhas com Argon2id, bcrypt e scrypt](https://exploitr.com/articles/password-storage-argon2id-bcrypt-scrypt/) | Comparação entre Argon2id, bcrypt e scrypt e os três parâmetros do Argon2id | [Etapa 6](../../caderno/etapas/06-login-argon2id.md), Figura 3 |

## Imagens de terceiros no caderno

Figuras de outras fontes que o caderno usa para explicar os conceitos. Cada legenda repete o
crédito e a licença.

| Figura | Onde aparece | Fonte | Licença |
|---|---|---|---|
| Cadeia de certificados do site do BNDES | [Etapa 2](../../caderno/etapas/02-ca.md), Figura 3 | BNDES, [Autenticação Mútua TLS](https://www.bndes.gov.br/sbn/BNDES_online/Arquivos/BNDES-Online-Autenticacao-Mutua-TLS.pdf), Figura 6 | Documento público, uso didático com citação |
| Consulta à CRL | [Etapa 4](../../caderno/etapas/04-crl.md), Figura 2 | [SectigoStore, What Is a CRL?](https://sectigostore.com/blog/what-is-a-crl-a-certificate-revocation-list-explained/) | © SectigoStore, uso didático com citação |
| Handshake do TLS 1.3 | [Etapa 5](../../caderno/etapas/05-servidor-web.md), Figura 3 | Kurose e Ross, slides do cap. 8 de *Computer Networking*, 9.ª ed., [slide 8-72](https://www.sfu.ca/~ljilja/ENSC427/News/Kurose_Ross/Chapter_8_v9.0.pdf) | © Kurose e Ross, uso liberado com citação |
| Resumo de mensagem (hash) | [Etapa 6](../../caderno/etapas/06-login-argon2id.md), Figura 2 | Kurose e Ross, slides do cap. 8 de *Redes de computadores e a Internet*, 3.ª ed., [slide 8-39](https://www.ic.unicamp.br/~rdahab/cursos/inf541/09/Welcome_files/material_didatico/KuroseRoss_Cap8.pdf) | © Pearson Education, uso didático com citação |
| Argon2id com os três parâmetros | [Etapa 6](../../caderno/etapas/06-login-argon2id.md), Figura 3 | [Exploitr, armazenamento de senhas com Argon2id, bcrypt e scrypt](https://exploitr.com/articles/password-storage-argon2id-bcrypt-scrypt/) | Uso didático com citação |
| Matriz de memória do Argon2 | [Etapa 6](../../caderno/etapas/06-login-argon2id.md), Figura 4 | Biryukov, Dinu e Khovratovich, [especificação do Argon2](https://github.com/P-H-C/phc-winner-argon2/blob/master/argon2-specs.pdf), Figura 2 | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) |
| Tempo de força bruta contra bcrypt | [Etapa 6](../../caderno/etapas/06-login-argon2id.md), Figura 5 | [Hive Systems, 2025](https://www.hivesystems.com/blog/are-your-passwords-in-the-green-2025) | © Hive Systems, uso didático com citação |
| Autenticação de mensagem (MAC) | [Etapa 7](../../caderno/etapas/07-sessao.md), Figura 3 | [Okta, HMAC](https://www.okta.com/pt-br/identity-101/hmac/) | © Okta, uso didático com citação |
| Modo GCM | [Etapa 8](../../caderno/etapas/08-dados-em-repouso.md), Figura 2 | NIST, [SP 800-38D](https://nvlpubs.nist.gov/nistpubs/Legacy/SP/nistspecialpublication800-38d.pdf), Figura 3 | Domínio público |
| Cifragem em envelope, upload e download | [Etapa 8](../../caderno/etapas/08-dados-em-repouso.md), Figuras 3 e 4 | [Google Cloud, Envelope encryption](https://docs.cloud.google.com/kms/docs/envelope-encryption) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Modo CBC | [Falha 4](../../caderno/falhas/04-tls-antigo-e-suites-cbc.md), Figura 2 | Prof. Marcelo Keese Albertini (FACOM/UFU), [aula 4b](https://www.facom.ufu.br/~albertini/2sem2023/seguranca/aulas/aula04b-nocoes-fortes.pdf), p. 19 | Uso didático com citação |
| Mesma senha sem salt e com salt | [Falha 5](../../caderno/falhas/05-md5-e-sha256-sem-sal.md), Figura 2 | [Auth0, Adding Salt to Hashing](https://auth0.com/blog/adding-salt-to-hashing-a-better-way-to-store-passwords/) | © Auth0, uso didático com citação |
| Senhas de dicionário quebradas na hora | [Falha 5](../../caderno/falhas/05-md5-e-sha256-sem-sal.md), Figura 3 | [Hive Systems, 2025](https://www.hivesystems.com/blog/are-your-passwords-in-the-green-2025) | © Hive Systems, uso didático com citação |
| CA falsa criada com colisão de MD5 | [Falha 2](../../caderno/falhas/02-intermediaria-sem-restricoes.md), Figura 3 | A. Sotirov, M. Stevens et al., [MD5 considered harmful today](https://marc-stevens.nl/research/hashclash/rogue-ca/) | Uso didático com citação |
| Padding oracle num bloco CBC | [Falha 4](../../caderno/falhas/04-tls-antigo-e-suites-cbc.md), Figura 3 | [NCC Group, Cryptopals: Exploiting CBC Padding Oracles](https://nccgroup.com/sg/research-blog/cryptopals-exploiting-cbc-padding-oracles) | © NCC Group, uso didático com citação |
| Modo CTR | [Falha 6](../../caderno/falhas/06-nonce-reutilizado.md), Figura 1 | Prof. Marcelo Keese Albertini (FACOM/UFU), [aula 4b](https://www.facom.ufu.br/~albertini/2sem2023/seguranca/aulas/aula04b-nocoes-fortes.pdf), p. 16 | Uso didático com citação |
| Roubo de sessão com o token copiado | [Falha 7](../../caderno/falhas/07-cookie-e-token-desprotegidos.md), Figura 3 | [Sysdig, Session Hijacking](https://www.sysdig.com/learn-cloud-native/session-hijacking) | © Sysdig, uso didático com citação |

A Figura 2 da falha 6 não é de terceiros: o
[`falhas/falha6_imagem.py`](../../falhas/falha6_imagem.py) a gera com o AES-GCM do projeto.
Também são nossos os diagramas feitos com os valores do projeto: a Figura 1 das falhas 2 a 5 e das
etapas 1, 2, 3, 4, 6 e 8, a Figura 2 da etapa 7, a Figura 3 da falha 1 e a Figura 4 da etapa 5.
