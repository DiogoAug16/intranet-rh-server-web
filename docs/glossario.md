# Glossário

Termos e siglas usados na documentação e no caderno, em ordem alfabética.

| Termo | Significado no projeto |
|---|---|
| AEAD | Cifra autenticada com dados associados: cifra e protege a integridade ao mesmo tempo. O AES-GCM é uma AEAD |
| AES-GCM | Cifra AEAD usada nos arquivos (etapa 8). Gera o texto cifrado e uma tag de 16 bytes |
| AKI / SKI | Authority Key Identifier e Subject Key Identifier: identificam a chave do emissor e a do próprio certificado. O cliente usa os dois para montar a cadeia |
| Âncora de confiança | Certificado que o cliente já tem no repositório de confiança e onde a cadeia termina. Aqui, a CA raiz |
| Argon2id | Função de hash de senha lenta e que gasta memória de propósito (etapa 6) |
| CA | Autoridade certificadora: assina certificados e CRLs |
| CA intermediária | A CA assinada pela raiz que emite os certificados do dia a dia |
| CA raiz | A CA autoassinada em que os clientes confiam. Aqui ela só assina a intermediária |
| Cadeia | Sequência de certificados do servidor até a raiz. O nginx envia servidor + intermediária |
| CBC | Modo de cifra em blocos usado em suítes antigas do TLS (falha 4) |
| CDP | CRL Distribution Points: extensão do certificado com a URL da CRL |
| CertificateVerify | Mensagem do handshake em que o dono do certificado assina a conversa com a chave privada e prova que tem a chave |
| Chave mestra | `CHAVE_MESTRA` do `app/.env`, que cifra a DEK de cada arquivo |
| `compare_digest` | Comparação em tempo constante do módulo `hmac`; não revela pelo tempo onde as assinaturas diferem |
| CRL | Lista de certificados revogados, assinada pela CA |
| CSR | Pedido de certificado: a chave pública e o nome, assinados pela chave privada de quem pede |
| Curva / grupo | Parâmetro da troca de chaves do TLS. A ficha permite X25519 e secp256r1 (P-256, que o OpenSSL chama de `prime256v1`) |
| DEK | Chave de cifragem de dados: uma chave aleatória de 256 bits por arquivo |
| DER | Formato binário de certificados e CRLs. As CRLs servidas por HTTP estão em DER |
| DN | Nome distinto do certificado, como `CN=admin,O=RH Vertice` |
| ECDHE | Troca de chaves Diffie-Hellman efêmera em curva elíptica. No TLS 1.3 da ficha, usa X25519 ou secp256r1 |
| ECDSA P-256 | Algoritmo de assinatura dos certificados do servidor e do cliente |
| Exponenciação rápida | Cálculo de `a^b mod n` que reduz módulo `n` a cada multiplicação, sem calcular a potência inteira. Com `e = 65537 = 2^16 + 1`, a verificação RSA custa 16 quadrados e uma multiplicação |
| `extendedKeyUsage` | Extensão que limita o uso do certificado: `serverAuth` para o servidor, `clientAuth` para o cliente |
| HKDF | Função que deriva as chaves do TLS 1.3 a partir do segredo combinado no ECDHE |
| HMAC-SHA-256 | Código de autenticação de mensagem que assina o token de sessão (etapa 7) |
| HSTS | Cabeçalho `Strict-Transport-Security`: faz o navegador usar só HTTPS nas visitas seguintes |
| Impressão digital | SHA-256 do certificado inteiro em DER (ou só da chave pública). O navegador mostra esse valor para identificar o certificado |
| Inverso modular | O número `d` com `e·d ≡ 1 (mod φ(n))`. No RSA, é a chave privada |
| Issuer / Subject | Emissor e titular do certificado. O Issuer de um certificado é o Subject do certificado de cima |
| `keyUsage` | Extensão que limita o que a chave pode assinar. Nas CAs: `keyCertSign` e `cRLSign` |
| mTLS | TLS mútuo: o servidor também pede e confere o certificado do cliente (área `/admin`) |
| Nonce | Número usado uma vez. No AES-GCM, repetir o nonce com a mesma chave quebra a cifra (falha 6) |
| OCSP | Consulta online da revogação de um certificado, com resposta `GOOD`, `REVOKED` ou `UNKNOWN`. O projeto usa CRL |
| `pathlen:0` | Restrição da intermediária: ela não pode criar outras CAs abaixo dela |
| PEM | DER em Base64 entre as linhas `-----BEGIN` e `-----END`. Formato dos `.crt`, `.key` e `.pem` |
| PKCS#1 v1.5 | Preenchimento que o `sha256WithRSAEncryption` aplica ao hash antes de assinar: identificador do algoritmo mais o hash, completados até o tamanho de `n` |
| PKCS#12 (`.p12`) | Arquivo com a chave e o certificado do cliente, protegido por senha, para importar no navegador |
| RSA | Algoritmo das chaves das CAs. A segurança vem da dificuldade de fatorar `n = p·q` |
| Salt | Valor aleatório guardado com o hash: a mesma senha gera hashes diferentes |
| SAN | Nomes alternativos do certificado: os nomes que ele cobre |
| `SECLEVEL` | Nível de segurança do OpenSSL. A falha 4 usa `@SECLEVEL=0` para liberar o TLS 1.0 |
| Sigilo futuro | Propriedade do ECDHE: a chave da troca muda a cada conexão, e roubar a chave do servidor depois não decifra o tráfego antigo |
| Suíte | Conjunto de algoritmos do TLS. A ficha permite `TLS_AES_128_GCM_SHA256` e `TLS_AES_256_GCM_SHA384` |
| `t`, `m`, `p` | Parâmetros do Argon2id: iterações, memória em KiB e número de threads |
| Tag | Os 16 bytes do GCM que provam que o texto cifrado não foi alterado |
| TBS | *To be signed*: a parte do certificado que a CA assina (série, emissor, titular, validade, chave pública e extensões) |
| Teorema de Euler | `a^φ(n) ≡ 1 (mod n)` quando `mdc(a, n) = 1`. É o motivo de o RSA voltar ao valor original depois de elevar a `d` e a `e` |
| TLS 1.3 | Única versão do TLS que o servidor aceita, fora da falha 4 |
| Totiente de Euler, φ(n) | Quantos inteiros de 1 a `n` são coprimos com `n`. Para `n = p·q`, vale `(p−1)(q−1)`; calcular φ(n) equivale a fatorar `n` |
| `-x509_strict` | Modo do `openssl verify` que aplica com mais rigor as regras de validação de certificados (falha 2) |
