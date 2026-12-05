# Servidor

Configuração do nginx. Os contêineres ficam no [`compose.yaml`](../compose.yaml), na raiz. Como a
configuração aplica a Ficha 05 está em
[`docs/funcionamento.md`](../docs/funcionamento.md#etapa-5-servidor-web).

| Arquivo | O que faz |
|---|---|
| `nginx.conf` | Porta 80: publica as CRLs e redireciona o resto para HTTPS. Porta 443: só TLS 1.3, curvas e suítes da ficha, HSTS, mTLS no `/admin` e repasse para a app |
| `certs/` | Gerada pelos scripts de `ca/`: chave do servidor, cadeia, CAs e CRLs. Entra no contêiner do nginx como somente leitura e fica fora do Git |

## Comandos úteis

Rode a partir da raiz do repositório:

```bash
docker compose up -d --build                # sobe ou reconstrói
docker compose exec nginx nginx -s reload   # relê certificados e CRL
docker compose logs app --tail 20           # últimos logs da app
docker compose down                         # derruba tudo
```
