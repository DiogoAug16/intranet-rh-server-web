# Etapa 6: login com Argon2id

- Data e hora: 05/12/2026, 00:38
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Objetivo

Guardar as senhas de modo que um vazamento do banco não permita descobri-las. O Argon2id deixa
cada tentativa lenta e cara para o atacante.

## Parâmetros da ficha

- Meta: ~500 ms por hash.
- Memória máxima: 1 GiB.
- Até 2 threads.

## O que a verificação precisa mostrar

- O login leva o tempo-alvo.
- A mesma senha gera hashes diferentes.

## Hipótese

Esperamos que o tempo cresça quase em proporção a `t` e a `m`, porque o Argon2id percorre a
memória inteira a cada iteração: dobrar a memória ou as iterações deve quase dobrar o tempo. Com
`p=2`, o tempo deve cair para perto da metade do tempo com `p=1`, porque as duas threads
processam partes da memória em paralelo. Com os parâmetros escolhidos, o login deve levar perto de
500 ms, e os hashes de `teste1` e `teste2`, que usam a mesma senha, devem ter salts e resultados
diferentes.

## Hardware

| Item | Valor |
|---|---|
| CPU | Apple M4 |
| RAM da máquina | 17179869184 bytes (16 GiB) |
| CPUs e RAM liberadas para o Docker | 10 CPUs, 3124649984 bytes (cerca de 2,9 GiB) |

## Comandos

Para rodar a etapa, conferir a verificação e gravar a saída em `caderno/etapas/saidas/`:
`./scripts/etapas.sh 6`.

Rode a partir da raiz do repositório.

```bash
# Hardware (macOS). No Linux: lscpu | head -15 e free -h
sysctl -n machdep.cpu.brand_string hw.memsize
docker info --format '{{.NCPU}} CPUs, {{.MemTotal}} bytes de RAM para o Docker'

# Medição: 20 rodadas de cada combinação, dentro do contêiner onde o login roda (leva alguns minutos)
docker compose -f servidor/docker-compose.yml run --rm app python medir_argon2.py

# Depois de colocar os valores escolhidos em PasswordHasher(...), no app/seguranca/senhas.py
docker compose -f servidor/docker-compose.yml up -d --build

# Tempo do login com um usuário novo (cadastrado depois da troca dos parâmetros)
URL=https://intranet.rh-vertice.lab
curl -s -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/cadastro
for i in 1 2 3; do
  curl -s -o /dev/null -w "login: %{time_total}s\n" --cacert ca/raiz/raiz.crt \
    -d "usuario=teste1&senha=senha12345" $URL/login
done

# Mesma senha em outro usuário: o salt muda e o hash também
curl -s -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=teste2&senha=senha12345" $URL/cadastro
docker compose -f servidor/docker-compose.yml exec app python -c "import sqlite3; [print(n, h) for n, h in sqlite3.connect('dados/usuarios.db').execute('SELECT nome, hash FROM usuarios')]"
```

## Tabela de medições

Mediana de 20 rodadas de cada combinação, medida dentro do contêiner:

| t | m (MiB) | p | mediana (ms) | mín (ms) | máx (ms) |
|---|---|---|---|---|---|
| 1 | 256 | 1 | 115 | 114 | 135 |
| 1 | 256 | 2 | 63 | 62 | 64 |
| 2 | 256 | 1 | 222 | 220 | 251 |
| 2 | 256 | 2 | 120 | 119 | 122 |
| 3 | 256 | 1 | 332 | 329 | 340 |
| 3 | 256 | 2 | 179 | 177 | 192 |
| 4 | 256 | 1 | 442 | 436 | 462 |
| 4 | 256 | 2 | 236 | 235 | 240 |
| 1 | 512 | 1 | 238 | 235 | 284 |
| 1 | 512 | 2 | 130 | 130 | 133 |
| 2 | 512 | 1 | 464 | 462 | 470 |
| 2 | 512 | 2 | 251 | 249 | 261 |
| 3 | 512 | 1 | 687 | 678 | 703 |
| 3 | 512 | 2 | 370 | 368 | 373 |
| 4 | 512 | 1 | 909 | 903 | 916 |
| 4 | 512 | 2 | 492 | 489 | 539 |
| 1 | 1024 | 1 | 497 | 489 | 618 |
| 1 | 1024 | 2 | 270 | 269 | 275 |
| 2 | 1024 | 1 | 963 | 951 | 1001 |
| 2 | 1024 | 2 | 520 | 517 | 526 |
| 3 | 1024 | 1 | 1432 | 1418 | 1441 |
| 3 | 1024 | 2 | 771 | 766 | 776 |
| 4 | 1024 | 1 | 1893 | 1870 | 2147 |
| 4 | 1024 | 2 | 1029 | 1015 | 1070 |

## Parâmetros escolhidos

`t=1`, `m=1 GiB` e `p=1`, com mediana de 497 ms, a 3 ms da meta de 500 ms. A segunda mais
próxima foi `t=4`, `m=512 MiB` e `p=2`, com 492 ms, a 8 ms. As duas ficam a poucos milissegundos
uma da outra e trocaram de posição entre medições; ficamos com a que esta medição apontou. As duas
respeitam os limites da ficha (memória até 1 GiB e no máximo 2 threads).

## Evidência

Saída de `./scripts/etapas.sh 6`. Os trechos abaixo vêm da saída sem edição; `[...]`
marca linhas omitidas.

```text
$ sysctl -n machdep.cpu.brand_string hw.memsize
Apple M4
17179869184

$ docker info --format '{{.NCPU}} CPUs, {{.MemTotal}} bytes de RAM para o Docker'
10 CPUs, 3124649984 bytes de RAM para o Docker

$ docker compose -f servidor/docker-compose.yml run --rm -T app python medir_argon2.py
Mais próxima de 500 ms: t=1, m=1024 MiB, p=1 (497 ms)
Em app/seguranca/senhas.py: PasswordHasher(time_cost=1, memory_cost=1024 * 1024, parallelism=1)
$argon2id$v=19$m=1048576,t=1,p=1$MVj/GQ2mff3nwPvp1fg7Vw$qHtNbRTKomRVWkKLpiMtv3t8dS3OZ+IyEIBuIZAYnoU
$argon2id$v=19$m=1048576,t=1,p=1$De1Ij72PJBy93th23dGz4w$/HxALNqArgEHaPuufPkia9dUQ5ir5+V+EQCZn+LCUl4
[...]

$ curl -s -o /dev/null -w "cadastro: %{http_code}\n" --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/cadastro
cadastro: 400

$ curl -s -o /dev/null -w "login: %{time_total}s\n" --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login
login: 0.509699s

$ curl -s -o /dev/null -w "login: %{time_total}s\n" --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login
login: 0.505653s

$ curl -s -o /dev/null -w "login: %{time_total}s\n" --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login
login: 0.501042s

$ docker compose -f servidor/docker-compose.yml exec -T app python -c "import sqlite3; [print(n, h) for n, h in sqlite3.connect('dados/usuarios.db').execute('SELECT nome, hash FROM usuarios')]"
teste1 $argon2id$v=19$m=1048576,t=1,p=1$+Xuaf1xFtH+wi/Kr0xaaWA$jztu2CYTi/wO9D7CWdJaOoaPgnbNUyfXN3vHoscYq0o
teste2 $argon2id$v=19$m=1048576,t=1,p=1$7Bqbj7TvArawsYG76d/QsQ$txyBGUE6g2bUZPKBVh+ZmevN2DowFA7A0GGm7BIP+gc
verifica_a_001957 $argon2id$v=19$m=524288,t=4,p=2$RamaNPS7wjmPW2IKBM0ZCw$pg0/MaaCl5YOjekI612OsSads8cAtfwC/WXJmgAAs+E
verifica_b_001957 $argon2id$v=19$m=524288,t=4,p=2$JrIiVnDJ8bgiSMBOm54pDw$BEgKXDF9nZPrBET87i2pLlgKCS4Tm8gAiuLZng/D6dc
verifica_a_002517 $argon2id$v=19$m=524288,t=4,p=2$5j8CStLVNaahSInxak2big$uS96V4iEoI0tEaNV1LosSuI6telfC+DO9Tqx5AtQF5o
verifica_b_002517 $argon2id$v=19$m=524288,t=4,p=2$AQR8c7mwK0bCdQHxSA00bA$AWbHnU7jiFWFePC4cVXVKTu8LOZLQTvPjBYlRSKZB4Q
```

Verificação automática do `etapas.sh`:

```text
== Verificação da etapa 6 ==
  [ok]     login leva o tempo-alvo (mediana de 0.493848s, entre 0,35 e 0,65 s)
  [ok]     a mesma senha gera hashes diferentes
  [ok]     hash guarda o salt e os parâmetros

Etapa 6 concluída: a verificação passou.
```

## Conclusão

A hipótese se confirmou. O tempo cresceu quase em proporção a `t` e a `m`: com `m=512 MiB` e
`p=1`, foi de 238 ms (`t=1`) para 464, 687 e 909 ms (`t=4`); com `t=1` e `p=1`, dobrar a memória
levou de 115 para 238 e 497 ms. Com `p=2`, o tempo ficou entre 53% e 55% do tempo com `p=1`, perto
da metade prevista.

Com `t=1`, `m=1 GiB` e `p=1`, o login de `teste1` levou entre 0,50 e 0,51 s, e a verificação, com
dois usuários novos, mediu 0,494 s, dentro da meta de ~500 ms. Os hashes de `teste1` e `teste2`
usam a mesma senha, mas têm salts e resultados diferentes. A listagem do banco também mostra
usuários de medições anteriores com `m=524288,t=4,p=2`: cada hash carrega os próprios parâmetros,
então mudar o `senhas.py` só afeta senhas cadastradas depois da mudança.

Uma observação sobre a escolha: cada login com esses parâmetros aloca 1 GiB, e o Docker desta
máquina tem cerca de 2,9 GiB. Dois logins ao mesmo tempo já ocupam 2 GiB. Para uma intranet com
mais acessos simultâneos, `t=4`, `m=512 MiB` e `p=2` (492 ms) usaria metade da memória por login.

