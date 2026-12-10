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

Para rodar a falha e gravar a saída em `caderno/falhas/saidas/`: `./scripts/falhas/05-md5-e-sha256-sem-sal.sh`.

Rode a partir da raiz do repositório, com o venv ativo.

```bash
source .venv/bin/activate
python3 falhas/falha5_dicionario.py
```

O script monta uma base sintética de 10 usuários, guarda as senhas em MD5, SHA-256 sem sal e
Argon2id, e mede quantas senhas de um dicionário de 20 mil candidatos ele testa por segundo em cada
esquema. O Argon2id usa o mesmo `PasswordHasher` da app, importado de `app/seguranca/senhas.py`.

## Evidência

Saída de `./scripts/falhas/05-md5-e-sha256-sem-sal.sh` (`saidas/falha-05-20261205-235150.txt`), sem edição:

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
e acharam as 10 senhas em até 0,006 s.

O Argon2id fez 2,1 tentativas por segundo, cerca de 1,7 milhão de vezes menos que o MD5, ou uns
500 ms por tentativa, a meta da ficha:

$$
\frac{3\,602\,252}{2{,}1} \approx 1{,}7 \times 10^{6}
\qquad
\frac{1}{2{,}1 \text{ tentativas/s}} \approx 0{,}48 \text{ s}
$$

O salt muda a conta do atacante. Sem salt, cada hash calculado serve para comparar com todos os
usuários de uma vez, então uma passada pelo dicionário de 20 mil senhas quebra a base inteira: no
MD5, levou 0,006 s. Com salt, a mesma senha gera um hash diferente em cada usuário, e o atacante
precisa de uma passada para cada um. No Argon2id, uma passada leva 2,7 h (o script usa a taxa sem
arredondar), e os 10 usuários da base levariam 27 h.

A Figura 1 mostra o ataque com os números desta falha. O atacante calcula o hash de cada palavra
do dicionário e compara com os hashes da base. Sem salt, uma passada serve para os 10 usuários; no
Argon2id, cada tentativa custa 512 MiB e o salt obriga uma passada por usuário.

![Fluxo do ataque de dicionário: 20 mil senhas comuns, hash de cada palavra, comparação com os hashes de 10 usuários; MD5 ou SHA-256 sem salt fazem mais de 3,6 milhões de tentativas por segundo e acham 10 de 10 senhas em até 0,006 s; Argon2id com salt faz 2,1 tentativas por segundo, 2,7 h por usuário](img/falha-05-dicionario.png)

*Figura 1: o ataque de dicionário contra a base sem salt e contra o Argon2id da app.*

A Figura 2 mostra a diferença. Dois usuários com a mesma senha: sem salt, os hashes saem iguais,
e quem quebra um quebra os dois; com um salt diferente para cada um, os hashes saem diferentes.
Na app é o que acontece com `teste1` e `teste2`, que usam a mesma senha e têm hashes Argon2id
diferentes (etapa 6).

![Tabela com quatro usuários e a mesma senha p4s5w3rdz: sem salt, os dois hashes são iguais, f4c31aa; com os salts et52ed e ye5sf8, os hashes são diferentes, lvn49sa e z32i6t0](img/falha-05-salt.png)

*Figura 2: a mesma senha sem salt e com salt. "Password" é a senha, "Salt" o salt e "Hash" o
resultado; os valores são ilustrativos. Fonte: Auth0,
[Adding Salt to Hashing: A Better Way to Store Passwords](https://auth0.com/blog/adding-salt-to-hashing-a-better-way-to-store-passwords/).*

MD5 e SHA-256 ficaram com taxas parecidas, e o SHA-256 saiu até um pouco mais rápido. Nos dois
casos, o tempo do laço em Python pesa mais que o cálculo do hash, então a comparação que importa
nesta falha é a ordem de grandeza contra o Argon2id.

A Figura 3 mostra o mesmo efeito numa escala maior. A Hive Systems estimou quanto tempo uma senha
resiste quando ela já vazou antes, usa palavras de dicionário ou é reutilizada em outro site: em
todas as combinações de tamanho e tipo de caractere, a resposta é "na hora". O atacante testa
primeiro as senhas conhecidas, e a senha certa aparece entre as primeiras tentativas. Foi o que
aconteceu aqui, com as 10 senhas dentro do dicionário de 20 mil. O Argon2id deixa cada tentativa
cara, e o dicionário inteiro levaria 2,7 h por usuário, mas uma senha que está nas listas continua
ao alcance do atacante.

![Tabela com o tempo para quebrar senhas vazadas, de dicionário ou reutilizadas: "Instantly" em todas as células, de 4 a 18 caracteres e em todos os tipos de caractere](img/falha-05-hive-dicionario.png)

*Figura 3: tempo para quebrar uma senha que já vazou, usa palavras de dicionário ou é reutilizada
entre sites, por número de caracteres ("Number of Characters") e tipo de caractere. "Instantly"
quer dizer na hora. Fonte: Hive Systems, [Are Your Passwords in the Green? (2025)](https://www.hivesystems.com/blog/are-your-passwords-in-the-green-2025). © Hive Systems.*
