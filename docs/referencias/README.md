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
