# CA (autoridade certificadora)

Scripts e configuração da CA própria: uma raiz em RSA 4096, que só assina a intermediária, e a
intermediária, que emite os certificados do servidor e dos clientes. Como cada parte funciona
está em [`docs/funcionamento.md`](../docs/funcionamento.md#etapa-2-ca).

Na Parte 1, os scripts de `scripts/etapas/` chamam estes scripts na etapa certa. Não rode `criar_ca.sh`,
`emitir_servidor.sh` nem `emitir_cliente.sh admin` à parte: uma execução a mais gera uma chave nova
que não bate com o certificado em uso. Os scripts daqui rodam à mão só na manutenção da CRL e nas
falhas 1, 2 e 3.

| Arquivo | Etapa | O que faz |
|---|---|---|
| `openssl.cnf` | 2 a 4 | Configuração das duas CAs (`-name ca_raiz` e `-name ca_intermediaria`) e das extensões de cada tipo de certificado |
| `criar_ca.sh` | 2 | Cria a raiz e a intermediária, com as chaves cifradas por senha, e a CRL da raiz |
| `emitir_servidor.sh` | 3 | Gera a chave ECDSA P-256 do servidor, a CSR com os SANs da ficha, o certificado e o `cadeia.pem` |
| `emitir_cliente.sh <nome>` | 3 e 4 | Gera a chave e a CSR do cliente, o certificado `clientAuth` e o `.p12` com senha |
| `gerar_crl.sh` | 4 | Gera a CRL da intermediária e copia as CRLs para `servidor/certs/` |
| `revogar.sh <certificado>` | 4 e falha 3 | Revoga o certificado, gera a CRL nova e recarrega o nginx |

## Senhas

Cada comando que usa a chave de uma CA pede a senha dela no terminal. Se `SENHA_RAIZ`,
`SENHA_INTERMEDIARIA` ou `SENHA_P12` estiverem no ambiente, os scripts passam a senha ao OpenSSL
por elas e não perguntam. O `./scripts/etapas/todas.sh` pede as três uma vez e as exporta.

## Pastas geradas

Os scripts criam estas pastas, e o `.gitignore` deixa todas fora do Git:

| Pasta | Conteúdo |
|---|---|
| `raiz/` | Chave e certificado da raiz, CRL da raiz e banco de certificados emitidos |
| `intermediaria/` | Chave e certificado da intermediária, certificado do servidor, CRL e banco de emitidos |
| `clientes/` | Chave, certificado e `.p12` de cada cliente |

## Manutenção

A CRL da intermediária vale 7 dias. Quando ela vence, o nginx recusa todos os certificados de
cliente. Para renovar, rode a partir da raiz do repositório:

```bash
./ca/gerar_crl.sh
docker compose exec nginx nginx -s reload
```
