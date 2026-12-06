# Etapa 6: login com Argon2id

- Data e hora: 05/12/2026, 05:52 (medição) e 18:39 (login)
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
# Hardware no Linux ou no WSL
lscpu | head -15
free -h
# Hardware no macOS
sysctl -n machdep.cpu.brand_string hw.memsize
docker info --format '{{.NCPU}} CPUs, {{.MemTotal}} bytes de RAM para o Docker'

# Medição, à parte do etapas.sh: 20 rodadas de cada combinação, dentro do contêiner onde o
# login roda (leva alguns minutos)
docker compose run --rm app python medir_argon2.py

# Depois de colocar os valores escolhidos em PasswordHasher(...), no app/seguranca/senhas.py
docker compose up -d --build

# Tempo do login com um usuário novo (cadastrado depois da troca dos parâmetros)
URL=https://intranet.rh-vertice.lab
curl -s -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/cadastro
for i in 1 2 3; do
  curl -s -o /dev/null -w "login: %{time_total}s\n" --cacert ca/raiz/raiz.crt \
    -d "usuario=teste1&senha=senha12345" $URL/login
done

# Mesma senha em outro usuário: o salt muda e o hash também
curl -s -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=teste2&senha=senha12345" $URL/cadastro
docker compose exec app python -c "import sqlite3; [print(n, h) for n, h in sqlite3.connect('dados/usuarios.db').execute('SELECT nome, hash FROM usuarios')]"
```

## Tabela de medições

Mediana de 20 rodadas de cada combinação, medida dentro do contêiner na execução das 05:52
(`saidas/etapa-06-20261205-055219.txt`):

| t | m (MiB) | p | mediana (ms) | mín (ms) | máx (ms) |
|---|---|---|---|---|---|
| 1 | 256 | 1 | 109 | 105 | 122 |
| 1 | 256 | 2 | 61 | 59 | 64 |
| 2 | 256 | 1 | 214 | 211 | 239 |
| 2 | 256 | 2 | 117 | 116 | 120 |
| 3 | 256 | 1 | 321 | 317 | 330 |
| 3 | 256 | 2 | 177 | 173 | 184 |
| 4 | 256 | 1 | 435 | 426 | 468 |
| 4 | 256 | 2 | 234 | 229 | 262 |
| 1 | 512 | 1 | 234 | 228 | 255 |
| 1 | 512 | 2 | 130 | 127 | 151 |
| 2 | 512 | 1 | 451 | 446 | 484 |
| 2 | 512 | 2 | 249 | 243 | 259 |
| 3 | 512 | 1 | 675 | 664 | 701 |
| 3 | 512 | 2 | 365 | 361 | 376 |
| 4 | 512 | 1 | 893 | 880 | 932 |
| 4 | 512 | 2 | 492 | 480 | 553 |
| 1 | 1024 | 1 | 476 | 473 | 549 |
| 1 | 1024 | 2 | 265 | 263 | 305 |
| 2 | 1024 | 1 | 947 | 937 | 974 |
| 2 | 1024 | 2 | 513 | 509 | 581 |
| 3 | 1024 | 1 | 1423 | 1405 | 1545 |
| 3 | 1024 | 2 | 780 | 763 | 889 |
| 4 | 1024 | 1 | 1867 | 1851 | 2418 |
| 4 | 1024 | 2 | 1016 | 1006 | 1078 |

## Parâmetros escolhidos

`t=4`, `m=512 MiB` e `p=2`, com mediana de 492 ms, a 8 ms da meta de 500 ms. As seguintes foram
`t=2`, `m=1 GiB` e `p=2` (513 ms, a 13 ms) e `t=1`, `m=1 GiB` e `p=1` (476 ms, a 24 ms). Numa medição
anterior, às 05:15, a primeira colocada tinha sido `t=2`, `m=1 GiB` e `p=2`, com 511 ms; a conclusão
explica por que essas três trocam de posição. Todas respeitam os limites da ficha (memória até
1 GiB e no máximo 2 threads), e a escolhida usa metade da memória das outras duas.

## Evidência

A medição saiu da execução das 05:52, quando o `etapas.sh` ainda rodava o `medir_argon2.py`. O
login saiu da execução das 18:39, com a app reconstruída e os parâmetros escolhidos no
`senhas.py`. Os trechos abaixo vêm das saídas sem edição; `[...]` marca linhas omitidas.

```text
$ docker compose run --rm -T app python medir_argon2.py
Hardware: Linux-7.2.12-orbstack-00394-gbecdd6130068-aarch64-with-glibc2.41 · 10 núcleos · 20 rodadas por combinação
[... tabela acima ...]
Mais próxima de 500 ms: t=4, m=512 MiB, p=2 (492 ms)
Em app/seguranca/senhas.py: PasswordHasher(time_cost=4, memory_cost=512 * 1024, parallelism=2)

$argon2id$v=19$m=524288,t=4,p=2$RU25dJgEHeZR3mUDS4ZfYw$a3+nG4Jll/e3MX7DQ4TC3dvk3lKi2xFKOrJ6G314zsM
$argon2id$v=19$m=524288,t=4,p=2$mew8SJA8S4hc382apeR+TQ$/2dmddJW/QsB/FsXNympTxhAKCmj1xvSPedFlOkrx7c
```

Saída de `./scripts/etapas.sh 6` às 18:39:

```text
$ sysctl -n machdep.cpu.brand_string hw.memsize
Apple M4
17179869184

$ docker info --format '{{.NCPU}} CPUs, {{.MemTotal}} bytes de RAM para o Docker'
10 CPUs, 3124649984 bytes de RAM para o Docker

$ docker compose up -d --build
[...]
 Container rh-vertice-app-1 Recreated 
[...]

$ curl -s -o /dev/null -w "cadastro: %{http_code}\n" --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/cadastro
cadastro: 400

$ curl -s -o /dev/null -w "login: %{time_total}s\n" --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login
login: 1.081619s

$ curl -s -o /dev/null -w "login: %{time_total}s\n" --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login
login: 0.480955s

$ curl -s -o /dev/null -w "login: %{time_total}s\n" --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login
login: 0.477939s

$ curl -s -o /dev/null -w "cadastro: %{http_code}\n" --cacert ca/raiz/raiz.crt -d "usuario=teste2&senha=senha12345" $URL/cadastro
cadastro: 400

$ docker compose exec -T app python -c "import sqlite3; [print(n, h) for n, h in sqlite3.connect('dados/usuarios.db').execute('SELECT nome, hash FROM usuarios')]"
teste1 $argon2id$v=19$m=524288,t=4,p=2$LTbv2ekLDBO+N9iwhlq3xg$q8+scIP/OZOX57gsvgQS2OIgoFNEJfBCVhd9LGHQiKY
teste2 $argon2id$v=19$m=1048576,t=2,p=2$BGk/NIb9lguIacNe0jFhcg$czwn76N+l+nf8xnrtedsYaWr83ZWImljb0KvF8d/lzc
[...]
```

Verificação automática do `etapas.sh`:

```text
== Verificação da etapa 6 ==
  [ok]     login leva o tempo-alvo (mediana de 0.481189s, entre 0,35 e 0,65 s)
  [ok]     a mesma senha gera hashes diferentes
  [ok]     hash guarda o salt e os parâmetros

Etapa 6 concluída: a verificação passou.
```

A verificação cadastrou `verifica_a_183924` e `verifica_b_183924` com a mesma senha. Consultamos os
dois hashes no banco depois da execução:

```text
$ docker compose exec -T app python -c "import sqlite3; [print(n, h) for n, h in sqlite3.connect('dados/usuarios.db').execute(\"SELECT nome, hash FROM usuarios WHERE nome LIKE 'verifica_%_1839%'\")]"
verifica_a_183924 $argon2id$v=19$m=524288,t=4,p=2$vNXG2Xvgysf5IMIVaM943A$gOsm/BQXG0QuoywB6E+yUuJaP6AF+t8lXSE9Cbtp9k8
verifica_b_183924 $argon2id$v=19$m=524288,t=4,p=2$nzGINISFH85giXe5mNnlmA$NFSQH0aDb0chhhaftztcqyjNCfis7njiiCsVymxV9to
```

## Conclusão

A hipótese se confirmou. O tempo cresceu quase em proporção a `t` e a `m`: com `m=512 MiB` e
`p=1`, foi de 234 ms (`t=1`) para 451, 675 e 893 ms (`t=4`); com `t=1` e `p=1`, dobrar a memória
levou de 109 para 234 e 476 ms. Com `p=2`, o tempo ficou entre 54% e 56% do tempo com `p=1`, perto
da metade prevista; por exemplo, com `t=4` e `m=512 MiB`, 492 ms contra 893 ms.

As três combinações mais próximas da meta fazem o mesmo trabalho. O tempo acompanha a memória que
cada thread percorre, $t \cdot m / p$, e ela dá 1024 MiB nas três:

$$
\frac{4 \times 512}{2} = \frac{2 \times 1024}{2} = \frac{1 \times 1024}{1} = 1024 \text{ MiB}
$$

Por isso ficaram a no máximo 37 ms uma da outra e trocam de
posição entre medições: às 05:15, `t=2`, `m=1 GiB` e `p=2` tinha ficado em primeiro, com 511 ms, e
às 05:52 ficou em segundo, com 513 ms. A diferença entre elas é do tamanho do ruído da medição.

Com os parâmetros escolhidos, o login de `teste1` levou 0,481 e 0,478 s, e a verificação, com dois
usuários novos, mediu 0,481 s, dentro da meta de ~500 ms. O primeiro login levou 1,08 s porque
`teste1` tinha sido cadastrado numa execução anterior, com `t=2` e `m=1 GiB`. A app conferiu a senha
com os parâmetros antigos (cerca de 0,5 s), viu pelo `check_needs_rehash` que eles eram diferentes
dos atuais e refez o hash com os novos (mais 0,5 s). A listagem confirma: depois do login, o hash
de `teste1` passou a `m=524288,t=4,p=2`, com `m` em KiB ($524\,288 / 1024 = 512$ MiB). O de `teste2`, que não fez login nesta execução, continua
com `m=1048576,t=2,p=2`. Como os dois já existiam, os cadastros responderam 400 (usuário já existe).

A comparação de hashes da hipótese ficou com os usuários da verificação, que nasceram com os
parâmetros atuais: `verifica_a_183924` e `verifica_b_183924` usam a mesma senha e os mesmos
parâmetros, mas têm salts e resultados diferentes. Cada hash carrega o salt e os parâmetros no
próprio texto.

Cada login aloca 512 MiB, e o Docker desta máquina tem cerca de 2,9 GiB. A app calcula um hash por
vez, então logins simultâneos esperam na fila em vez de esgotar a memória. Com a combinação
anterior, de 1 GiB, quatro logins ao mesmo tempo já derrubavam a app antes da fila existir.
