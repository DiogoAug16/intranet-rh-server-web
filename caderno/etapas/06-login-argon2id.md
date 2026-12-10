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
| RAM da máquina | 16 GiB |
| CPUs e RAM liberadas para o Docker | 10 CPUs, cerca de 2,9 GiB |

## Comandos

Para rodar a etapa, conferir a verificação e gravar a saída em `caderno/etapas/saidas/`:
`./scripts/etapas/06-login-argon2id.sh`.

Rode a partir da raiz do repositório.

```bash
# Hardware no Linux ou no WSL
lscpu | head -15
free -h
# Hardware no macOS
sysctl -n machdep.cpu.brand_string hw.memsize
docker info --format '{{.NCPU}} CPUs, {{.MemTotal}} bytes de RAM para o Docker'

# Medição, à parte do script da etapa: 20 rodadas de cada combinação, dentro do contêiner onde o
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

A medição roda à parte do script da etapa, porque leva alguns minutos. O login saiu da execução das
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

Saída de `./scripts/etapas/06-login-argon2id.sh` às 23:50:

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

Verificação automática do script da etapa:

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
cada thread percorre: as iterações vezes a memória, divididas pelas threads. Nas três, a conta dá
1024 MiB:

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

A Figura 1 mostra o que a verificação conferiu. `teste1` e `teste2` têm a mesma senha, mas cada
cadastro sorteou um salt, e o Argon2id, com os mesmos parâmetros, devolveu hashes diferentes. É do
salt e dos parâmetros guardados no hash que a app parte no login.

![teste1 e teste2 com a mesma senha mascarada: cada um recebe um salt sorteado e o Argon2id com m=524288, t=4 e p=2 devolve hashes diferentes, em cerca de 0,49 s por login](img/etapa-06-mesma-senha.png)

*Figura 1: a mesma senha em dois usuários, com os salts e o começo dos hashes desta etapa.*

Cada login aloca 512 MiB, e o Docker desta máquina tem cerca de 2,9 GiB. A app calcula um hash por
vez, então logins simultâneos esperam na fila em vez de esgotar a memória.

Outras quatro figuras dão contexto aos números desta etapa. A Figura 2 mostra o que uma função hash faz:
recebe uma mensagem de qualquer tamanho e devolve um resumo de tamanho fixo. Muitas mensagens
levam ao mesmo tamanho de resumo, e voltar do resumo para a mensagem é inviável. Por isso a app
guarda o resumo da senha, e não a senha: no login, ela calcula o resumo da senha digitada com o
mesmo sal e os mesmos parâmetros e compara os dois. O atacante que rouba o arquivo de usuários
fica só com os resumos e precisa testar senha por senha.

![Bob escreve uma mensagem longa m, que passa por uma função de hash muitos-para-um e vira um resumo de tamanho fixo H(m)](img/etapa-06-funcao-hash.png)

*Figura 2: resumo de mensagem. A função de hash transforma a mensagem longa $m$ num resumo de
tamanho fixo $H(m)$. Fonte: J. F. Kurose e K. W. Ross, slides do capítulo 8 de "Redes de
computadores e a Internet", 3.ª ed., Pearson Education, 2005, slide 8-39
([PDF](https://www.ic.unicamp.br/~rdahab/cursos/inf541/09/Welcome_files/material_didatico/KuroseRoss_Cap8.pdf)).*

A Figura 3 resume o Argon2id. A senha entra na caixa, os três botões são os parâmetros, memória
(`m`), iterações (`t`) e paralelismo (`p`), e sai o hash guardado, com o algoritmo, a versão e os
parâmetros escritos no começo. O exemplo da figura usa `m=19456,t=2,p=1`: com `m` em KiB, são
19 MiB de memória, duas passadas e uma thread. Na app, os botões estão em `m=524288,t=4,p=2`, ou
512 MiB, quatro passadas e duas threads, ajustados na tabela de medições para que um login leve
cerca de 500 ms nesta máquina. Os cubos vermelhos dentro da caixa são os blocos de memória, que a
Figura 4 mostra em detalhe.

![Ilustração do Argon2id: a senha correct-horse-battery entra numa caixa com três botões, memória, iterações e paralelismo, e sai o hash guardado, que começa com argon2id, v=19 e m=19456,t=2,p=1](img/etapa-06-argon2id-visao-geral.png)

*Figura 3: o Argon2id como uma caixa com três ajustes. "Password" é a senha, "Memory" a memória,
"Iterations" as iterações, "Parallelism" o paralelismo e "Stored hash" o hash guardado. Fonte:
Exploitr, [artigo sobre armazenamento de senhas com Argon2id, bcrypt e scrypt](https://exploitr.com/articles/password-storage-argon2id-bcrypt-scrypt/).*

A Figura 4 mostra o Argon2 por dentro, na especificação dos autores. A senha ("message"), o salt
("nonce") e os parâmetros passam por um hash ($H$) e preenchem os primeiros blocos de uma matriz na
memória. Cada bloco tem 1 KiB, então os 512 MiB da app são $524\,288$ blocos: o `m=524288` que
aparece no hash. As linhas da matriz ("lanes") são o `p`: com `p=2`, duas threads preenchem cada
uma a sua linha de 256 MiB ao mesmo tempo, e as quatro fatias ("slices") marcam onde uma espera a
outra. Cada bloco novo depende do anterior e de outro bloco já calculado (as setas tracejadas), e
o `t=4` repete a varredura quatro vezes. No fim, a última coluna passa por XOR e por $H$ e vira a
saída ("Tag"), o hash guardado no arquivo de usuários. Quem tenta adivinhar a senha refaz a matriz
inteira a cada palpite, e uma placa de vídeo com milhares de núcleos esbarra nos 512 MiB que cada
tentativa exige.

![Diagrama do Argon2: mensagem, nonce e parâmetros passam por H e preenchem uma matriz de blocos com p linhas e 4 fatias; setas tracejadas ligam cada bloco a blocos anteriores, e a última coluna passa por XOR e H para formar a tag](img/etapa-06-argon2.png)

*Figura 4: uma passada do Argon2 com $p$ linhas ("p lanes") e 4 fatias ("4 slices"). "message" é
a senha, "nonce" o salt, "parameters" os parâmetros (`t`, `m`, `p` e o tamanho da saída), $B[i][j]$
o bloco da linha $i$ e coluna $j$, e "Tag" a saída. Fonte: A. Biryukov, D. Dinu e D. Khovratovich,
[Argon2: the memory-hard function for password hashing and other applications](https://github.com/P-H-C/phc-winner-argon2/blob/master/argon2-specs.pdf),
Figura 2, licença [CC0](https://creativecommons.org/publicdomain/zero/1.0/).*

A Figura 5 mostra quanto um hash lento atrasa a força bruta. A Hive Systems estimou um ataque com
12 placas de vídeo RTX 5090 contra senhas guardadas com bcrypt de custo 10, outro hash lento de
propósito. Uma senha aleatória de 8 letras minúsculas resiste 3 semanas; com 12 caracteres
misturando números, maiúsculas, minúsculas e símbolos, bilhões de anos. O Argon2id da app custa
mais por tentativa que o bcrypt de custo 10, em tempo e em memória. A tabela vale para senhas
sorteadas ao acaso: senhas de dicionário caem muito antes, como mostra a falha 5.

![Tabela colorida com o tempo de força bruta por número de caracteres, de 4 a 18, e por tipo de caractere, indo de "Instantly" a quintilhões de anos](img/etapa-06-hive-bcrypt.png)

*Figura 5: tempo para quebrar uma senha por força bruta em 2025, com 12 RTX 5090 contra bcrypt de
custo 10, por número de caracteres ("Number of Characters") e tipo: só números, letras minúsculas,
maiúsculas e minúsculas, mais números e mais símbolos. "Instantly" quer dizer na hora; "k", "m",
"bn", "tn", "qd" e "qn" são mil, milhão, bilhão, trilhão, quatrilhão e quintilhão. Fonte: Hive Systems, [Are Your Passwords in the Green? (2025)](https://www.hivesystems.com/blog/are-your-passwords-in-the-green-2025). © Hive Systems.*
