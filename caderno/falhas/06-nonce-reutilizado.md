# Falha 6: nonce reutilizado no AEAD

- Data e hora: 05/12/2026, 23:51
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Evidência esperada pelo enunciado

XOR dos textos cifrados igual ao XOR dos textos claros.

## Hipótese

Esperamos que `c1 XOR c2` saia igual a `m1 XOR m2`, porque com a mesma chave e o mesmo nonce
o GCM gera o mesmo fluxo de chave, e ele se cancela no XOR. Como conhecemos `m1`, deve dar para
recuperar `m2` inteira sem a chave. Com um nonce novo, a igualdade deve desaparecer.

## Injeção

O enunciado pede para fixar o nonce no código e cifrar dois textos conhecidos. Em
`falhas/falha6_nonce.py`, o nonce é uma constante de 12 bytes zerados, usada nas duas cifragens:

```python
NONCE_FIXO = bytes(12)  # a falha: nonce fixo no código

m1 = b"Salario de Ana: R$ 7.500,00"
m2 = b"Salario de Bia: R$ 9.200,00"

c1 = AESGCM(chave).encrypt(NONCE_FIXO, m1, None)[:-16]
c2 = AESGCM(chave).encrypt(NONCE_FIXO, m2, None)[:-16]
```

As duas mensagens têm 27 bytes, para o XOR cobrir as duas inteiras. A chave é sorteada a cada
execução e o script nunca a imprime. O `[:-16]` tira a tag de 16 bytes do fim e deixa só o texto
cifrado.

## Execução

Para rodar a falha e gravar a saída em `caderno/falhas/saidas/`: `./scripts/falhas.sh 6`.

Rode a partir da raiz do repositório, com o venv ativo.

```bash
source .venv/bin/activate
python3 falhas/falha6_nonce.py
```

O script imprime `c1 XOR c2` e `m1 XOR m2` em hexadecimal, compara os dois, recupera `m2` a partir
de `c1`, `c2` e `m1`, e por fim cifra `m2` de novo com um nonce sorteado para repetir a comparação.

## Evidência

Saída de `./scripts/falhas.sh 6` (`saidas/falha-06-20261205-235156.txt`), sem edição:

```text
$ .venv/bin/python falhas/falha6_nonce.py
c1 XOR c2: 000000000000000000000003070000000000000e00070000000000
m1 XOR m2: 000000000000000000000003070000000000000e00070000000000
iguais?    True
m2 recuperada sem a chave: Salario de Bia: R$ 9.200,00
com nonce novo, iguais?    False

== Correção: a app sorteia um nonce novo a cada cifragem ==

$ grep -n "os.urandom(TAM_NONCE)" app/seguranca/cifragem.py
18:    nonce = os.urandom(TAM_NONCE)  # nonce novo a cada cifragem
21:    nonce_dek = os.urandom(TAM_NONCE)
```

Os bytes diferentes de zero no XOR caem nas posições em que as duas mensagens diferem:

| Posição | `m1` | `m2` | XOR |
|---|---|---|---|
| 11 | `A` (`0x41`) | `B` (`0x42`) | `0x03` |
| 12 | `n` (`0x6e`) | `i` (`0x69`) | `0x07` |
| 19 | `7` (`0x37`) | `9` (`0x39`) | `0x0e` |
| 21 | `5` (`0x35`) | `2` (`0x32`) | `0x07` |

| | Nonce fixo | Nonce novo |
|---|---|---|
| `c1 XOR c2` igual a `m1 XOR m2` | Sim (`True`) | Não (`False`) |
| `m2` recuperada sem a chave | Sim, inteira | Não |

## Correção

A app gera um nonce aleatório de 12 bytes a cada cifragem, tanto para o arquivo quanto para a DEK:

```bash
grep -n "os.urandom(TAM_NONCE)" app/seguranca/cifragem.py
```

## Reteste

A última linha da saída cifra `m2` com um nonce novo, sorteado com `os.urandom(12)`:
`c1 XOR c2_novo` já não é igual a `m1 XOR m2` (`False`). A app usa o mesmo sorteio nas linhas
18 e 21 de `app/seguranca/cifragem.py`, então cada upload usa um fluxo de chave próprio.

## Conclusão

A hipótese se confirmou. Com o nonce fixo em zeros, `c1 XOR c2` saiu idêntico a `m1 XOR m2`
(`000000000000000000000003070000000000000e00070000000000`).

O GCM cifra em modo contador: o AES cifra o nonce seguido de um contador, e o resultado vira um
fluxo de chave $K$ que entra no XOR com a mensagem. O contador do texto começa em 2, porque o
bloco com contador 1 mascara a tag. Como $K$ depende só da chave $k$ e do nonce, as duas cifragens
usaram o mesmo $K$, e ele se cancelou:

$$
\begin{aligned}
K &= \mathrm{AES}_k(\mathrm{nonce} \,\|\, 2) \,\|\, \mathrm{AES}_k(\mathrm{nonce} \,\|\, 3) \,\|\, \cdots \\
c_1 \oplus c_2 &= (m_1 \oplus K) \oplus (m_2 \oplus K) = m_1 \oplus m_2 \oplus (K \oplus K) = m_1 \oplus m_2 \\
m_2 &= (c_1 \oplus c_2) \oplus m_1
\end{aligned}
$$

A tabela da evidência confere a conta byte a byte. Nas posições em que as mensagens são iguais, o
XOR de um caractere com ele mesmo dá zero; nas outras, sobra a diferença entre os códigos ASCII,
como `A` (`0x41`) XOR `B` (`0x42`) = `0x03`. Quem vê só os dois textos cifrados já descobre onde
eles diferem, sem saber nada da chave.

Como conhecíamos `m1`, a última linha da conta devolveu `m2` inteira: `Salario de Bia: R$ 9.200,00`.
Para isso bastaram um texto claro conhecido e o nonce repetido, sem nenhum ataque ao AES. Com um
nonce novo, a igualdade sumiu, porque cada cifragem passou a usar outro $K$.

Repetir o nonce também compromete a autenticação. A tag do GCM é calculada com uma chave de autenticação derivada da
própria chave $k$, e duas tags feitas com o mesmo nonce dão ao atacante equações para descobrir essa
chave e forjar tags para mensagens alteradas. Por isso a app sorteia um nonce de 12 bytes a cada
cifragem, e cada arquivo ainda tem a sua própria DEK.
