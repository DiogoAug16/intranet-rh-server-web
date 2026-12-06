# Falha 5: senhas em MD5 e SHA-256 sem sal

- Data e hora: 05/12/2026, 23:51
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Evidência esperada pelo enunciado

Um script próprio de dicionário mostrando as tentativas por segundo em cada esquema.

## Hipótese

Esperamos que MD5 e SHA-256 sem sal passem de um milhão de tentativas por segundo e achem as
10 senhas em frações de segundo, já que todas estão no dicionário e, sem sal, cada hash calculado
é comparado com a base inteira de uma vez. O Argon2id deve ficar perto de 2 tentativas por
segundo, porque cada tentativa custa os ~500 ms da meta da ficha.

## Execução

Para rodar a falha e gravar a saída em `caderno/falhas/saidas/`: `./scripts/falhas.sh 5`.

Rode a partir da raiz do repositório, com o venv ativo.

```bash
source .venv/bin/activate
python3 falhas/falha5_dicionario.py
```

O script monta uma base sintética de 10 usuários, guarda as senhas em MD5, SHA-256 sem sal e
Argon2id, e mede quantas senhas de um dicionário de 20 mil candidatos ele testa por segundo em cada
esquema. O Argon2id usa o mesmo `PasswordHasher` da app, importado de `app/seguranca/senhas.py`.

## Evidência

Saída de `./scripts/falhas.sh 5` (`saidas/falha-05-20261205-235150.txt`), sem edição:

```text
$ .venv/bin/python falhas/falha5_dicionario.py
MD5             3,602,252 tentativas/s · 10 senhas achadas em 0.006 s
SHA-256         3,957,882 tentativas/s · 10 senhas achadas em 0.005 s
Argon2id              2.1 tentativas/s · dicionário inteiro levaria 2.7 h por usuário

== Correção: a app guarda as senhas com Argon2id e salt aleatório ==

$ grep -n "PasswordHasher(" app/seguranca/senhas.py
8:ph = PasswordHasher(time_cost=4, memory_cost=512 * 1024, parallelism=2)
```

| Esquema | Tentativas por segundo | Senhas achadas |
|---|---|---|
| MD5 | 3.602.252 | 10 de 10, em 0,006 s |
| SHA-256 sem sal | 3.957.882 | 10 de 10, em 0,005 s |
| Argon2id (`t=4`, `m=512 MiB`, `p=2`) | 2,1 | amostra de 10 tentativas contra um usuário |

## Correção

A app guarda as senhas com Argon2id, com salt aleatório por senha:

```bash
grep -n "PasswordHasher(" app/seguranca/senhas.py
```

## Reteste

A linha do Argon2id na mesma saída é o reteste: com o esquema que a app usa, o ataque cai de
3,6 milhões para 2,1 tentativas por segundo.

## Conclusão

A hipótese se confirmou. MD5 e SHA-256 sem sal passaram de 3,6 milhões de tentativas por segundo
e acharam as 10 senhas em até 0,006 s. Sem sal, cada hash calculado foi comparado com os 10 usuários de
uma vez, então percorrer o dicionário custou o mesmo para quebrar um usuário ou todos.

O Argon2id fez 2,1 tentativas por segundo, cerca de 1,7 milhão de vezes menos que o MD5, ou uns
500 ms por tentativa, a meta da ficha:

$$
\frac{3\,602\,252}{2{,}1} \approx 1{,}7 \times 10^{6}
\qquad
\frac{1}{2{,}1 \text{ tentativas/s}} \approx 0{,}48 \text{ s}
$$

O salt muda a conta do atacante. Com um dicionário $D$ de 20 mil senhas, uma taxa de $v$ tentativas
por segundo e $N$ usuários na base:

$$
T_{\text{sem salt}} = \frac{|D|}{v}
\qquad
T_{\text{com salt}} = N \cdot \frac{|D|}{v}
$$

Sem salt, cada hash calculado serve para comparar com todos os usuários. Com salt, o atacante
precisa de uma passada pelo dicionário para cada usuário. No MD5, $|D|/v$ deu 0,006 s para a base
inteira. No Argon2id, deu 2,7 h para um usuário (o script usa a taxa sem arredondar), e os
10 usuários da base levariam 27 h.

MD5 e SHA-256 ficaram com taxas parecidas, e o SHA-256 saiu até um pouco mais rápido. Nos dois
casos, o tempo do laço em Python pesa mais que o cálculo do hash, então a comparação que importa
nesta falha é a ordem de grandeza contra o Argon2id.

