# Etapa 6: login com Argon2id

- Data e hora: 05/12/2026, 23:46 (medição) e 23:50 (login)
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
curl -s -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=********" $URL/cadastro
for i in 1 2 3; do
  curl -s -o /dev/null -w "login: %{time_total}s\n" --cacert ca/raiz/raiz.crt \
    -d "usuario=teste1&senha=********" $URL/login
done

# Mesma senha em outro usuário: o salt muda e o hash também
curl -s -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=teste2&senha=********" $URL/cadastro
docker compose exec app python -c "import sqlite3; [print(n, h) for n, h in sqlite3.connect('dados/usuarios.db').execute('SELECT nome, hash FROM usuarios')]"
```

## Tabela de medições

Mediana de 20 rodadas de cada combinação, medida dentro do contêiner às 23:46
(`saidas/etapa-06-medicao-20261205-234601.txt`):

| t | m (MiB) | p | mediana (ms) | mín (ms) | máx (ms) |
|---|---|---|---|---|---|
| 1 | 256 | 1 | 109 | 107 | 155 |
| 1 | 256 | 2 | 61 | 59 | 68 |
| 2 | 256 | 1 | 215 | 213 | 226 |
| 2 | 256 | 2 | 119 | 115 | 131 |
| 3 | 256 | 1 | 322 | 318 | 345 |
| 3 | 256 | 2 | 181 | 174 | 202 |
| 4 | 256 | 1 | 433 | 430 | 439 |
| 4 | 256 | 2 | 233 | 230 | 243 |
| 1 | 512 | 1 | 235 | 230 | 255 |
| 1 | 512 | 2 | 129 | 126 | 161 |
| 2 | 512 | 1 | 460 | 451 | 472 |
| 2 | 512 | 2 | 248 | 246 | 251 |
| 3 | 512 | 1 | 680 | 674 | 709 |
| 3 | 512 | 2 | 367 | 365 | 378 |
| 4 | 512 | 1 | 905 | 895 | 930 |
| 4 | 512 | 2 | 486 | 483 | 532 |
| 1 | 1024 | 1 | 487 | 481 | 564 |
| 1 | 1024 | 2 | 268 | 264 | 299 |
| 2 | 1024 | 1 | 954 | 947 | 984 |
| 2 | 1024 | 2 | 518 | 514 | 523 |
| 3 | 1024 | 1 | 1423 | 1408 | 1436 |
| 3 | 1024 | 2 | 767 | 762 | 772 |
| 4 | 1024 | 1 | 1888 | 1869 | 1944 |
| 4 | 1024 | 2 | 1016 | 1010 | 1044 |

## Parâmetros escolhidos

`t=4`, `m=512 MiB` e `p=2`, com mediana de 486 ms, a 14 ms da meta de 500 ms. O `medir_argon2.py`
apontou `t=1`, `m=1 GiB` e `p=1` como a mais próxima (487 ms, a 13 ms), e a terceira foi `t=2`,
`m=1 GiB` e `p=2` (518 ms, a 18 ms). A diferença de 1 ms entre as duas primeiras é menor que o ruído
da medição (a conclusão explica por que essas três empatam), então ficamos com a que usa metade da
memória. Todas respeitam os limites da ficha: memória até 1 GiB e no máximo 2 threads.

## Evidência

A medição roda à parte do `etapas.sh`, porque leva alguns minutos. O login saiu da execução das
23:50 (`saidas/etapa-06-20261205-235027.txt`), com os parâmetros escolhidos no `senhas.py`. Os
trechos abaixo vêm das saídas sem edição; `[...]` marca linhas omitidas.

```text
$ docker compose run --rm -T app python medir_argon2.py
[...]
Hardware: Linux-7.2.12-orbstack-00394-gbecdd6130068-aarch64-with-glibc2.41 · 10 núcleos · 20 rodadas por combinação
[... tabela acima ...]
Mais próxima de 500 ms: t=1, m=1024 MiB, p=1 (487 ms)
Em app/seguranca/senhas.py: PasswordHasher(time_cost=1, memory_cost=1024 * 1024, parallelism=1)

$argon2id$v=19$m=1048576,t=1,p=1$D1WruPe5Dc/qxCTQbxiyOA$3ySxia1dI/+OMBRPPLfaCvqYEMRPJTQ0Ar+kRJlfMs0
$argon2id$v=19$m=1048576,t=1,p=1$4WrXqFGEVaIq7NtmiEyIaQ$GkKxERxk69eXiV3my2OjdK6/FR72Ei9XuwkpAQnmKT4
```

Saída de `./scripts/etapas.sh 6` às 23:50:

```text
$ sysctl -n machdep.cpu.brand_string hw.memsize
Apple M4
17179869184

$ docker info --format '{{.NCPU}} CPUs, {{.MemTotal}} bytes de RAM para o Docker'
10 CPUs, 3124649984 bytes de RAM para o Docker

$ docker compose up -d --build
[...]

$ curl -s -o /dev/null -w "cadastro: %{http_code}\n" --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=********" $URL/cadastro
cadastro: 200

$ curl -s -o /dev/null -w "login: %{time_total}s\n" --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=********" $URL/login
login: 0.495068s

$ curl -s -o /dev/null -w "login: %{time_total}s\n" --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=********" $URL/login
login: 0.496015s

$ curl -s -o /dev/null -w "login: %{time_total}s\n" --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=********" $URL/login
login: 0.497749s

$ curl -s -o /dev/null -w "cadastro: %{http_code}\n" --cacert ca/raiz/raiz.crt -d "usuario=teste2&senha=********" $URL/cadastro
cadastro: 200

$ docker compose exec -T app python -c "import sqlite3; [print(n, h) for n, h in sqlite3.connect('dados/usuarios.db').execute('SELECT nome, hash FROM usuarios')]"
teste1 $argon2id$v=19$m=524288,t=4,p=2$qaOxVPod5rXhz6F6q8KITw$V7UmtHutmFz9DG6IAOlkiDPt+rn1u/WMJG399KYEClA
teste2 $argon2id$v=19$m=524288,t=4,p=2$CyXFy4hokvt4pWNh55pDGg$WWLLZaF0HJs8pIsdAsayKcuIa6SU9pwnU+YZc/EbvwQ
```

Verificação automática do `etapas.sh`:

```text
== Verificação da etapa 6 ==
  [ok]     login leva o tempo-alvo (mediana de 0.491209s, entre 0,35 e 0,65 s)
  [ok]     a mesma senha gera hashes diferentes
  [ok]     hash guarda o salt e os parâmetros

Etapa 6 concluída: a verificação passou.
```

A verificação cadastrou `verifica_a_235030` e `verifica_b_235030` com a mesma senha. Consultamos os
dois hashes no banco depois da execução:

```text
$ docker compose exec -T app python -c "import sqlite3; [print(n, h) for n, h in sqlite3.connect('dados/usuarios.db').execute(\"SELECT nome, hash FROM usuarios WHERE nome LIKE 'verifica_%'\")]"
verifica_a_235030 $argon2id$v=19$m=524288,t=4,p=2$96MGZxiXh5RaonhlaPYuyg$KH9TBo9ECUwcRji0BIDgVPbyTW0YvawCsHpm21u7hsI
verifica_b_235030 $argon2id$v=19$m=524288,t=4,p=2$sOlH+b0m+gOOaWKdk3aZDQ$y6IAJto5pq7Z1RJei+336+RK7lidpY8M0/fkE7g+pUk
```

## Conclusão

A hipótese se confirmou. O tempo cresceu quase em proporção a `t` e a `m`: com `m=512 MiB` e
`p=1`, foi de 235 ms (`t=1`) para 460, 680 e 905 ms (`t=4`); com `t=1` e `p=1`, dobrar a memória
levou de 109 para 235 e 487 ms. Com `p=2`, o tempo ficou entre 54% e 56% do tempo com `p=1`, perto
da metade prevista; por exemplo, com `t=4` e `m=512 MiB`, 486 ms contra 905 ms.

As três combinações mais próximas da meta fazem o mesmo trabalho. O tempo acompanha a memória que
cada thread percorre, $t \cdot m / p$, e ela dá 1024 MiB nas três:

$$
\frac{4 \times 512}{2} = \frac{2 \times 1024}{2} = \frac{1 \times 1024}{1} = 1024 \text{ MiB}
$$

Por isso ficaram a no máximo 32 ms uma da outra, e a primeira colocada depende do ruído de cada
medição: nesta, `t=1`, `m=1 GiB` e `p=1` ficou 1 ms à frente da combinação que usamos.

Com os parâmetros escolhidos, os três logins de `teste1` levaram 0,495, 0,496 e 0,498 s, e a
verificação, com dois usuários novos, mediu 0,491 s, dentro da meta de ~500 ms. Os hashes de
`teste1` e `teste2` usam a mesma senha e os mesmos parâmetros, `m=524288,t=4,p=2`, com `m` em KiB
($524\,288 / 1024 = 512$ MiB), mas têm salts e resultados diferentes. O mesmo vale para
`verifica_a_235030` e `verifica_b_235030`. Cada hash carrega o salt e os parâmetros no próprio
texto, então a app confere a senha sem guardar nada à parte.

Cada login aloca 512 MiB, e o Docker desta máquina tem cerca de 2,9 GiB. A app calcula um hash por
vez, então logins simultâneos esperam na fila em vez de esgotar a memória. Com a combinação
anterior, de 1 GiB, quatro logins ao mesmo tempo já derrubavam a app antes da fila existir.
