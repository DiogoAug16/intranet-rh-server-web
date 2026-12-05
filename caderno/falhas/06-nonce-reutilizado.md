# Falha 6: nonce reutilizado no AEAD

- Data e hora: 05/12/2026, 05:58
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Evidência esperada pelo enunciado

XOR dos textos cifrados igual ao XOR dos textos claros.

## Hipótese

Esperamos que `c1 XOR c2` saia igual a `m1 XOR m2`, porque com a mesma chave e o mesmo nonce
o GCM gera o mesmo fluxo de chave, e ele se cancela no XOR. Como conhecemos `m1`, deve dar para
recuperar `m2` inteira sem a chave. Com um nonce novo, a igualdade deve desaparecer.

## Execução

Para rodar a falha e gravar a saída em `caderno/falhas/saidas/`: `./scripts/falhas.sh 6`.

Rode a partir da raiz do repositório, com o venv ativo. O script fixa o nonce em zeros e cifra
dois textos conhecidos com a mesma chave.

```bash
source .venv/bin/activate
python3 falhas/falha6_nonce.py
```

## Evidência

Saída de `./scripts/falhas.sh 6`. Os trechos abaixo vêm da saída sem edição; `[...]`
marca linhas omitidas.

```text
$ .venv/bin/python falhas/falha6_nonce.py
c1 XOR c2: 000000000000000000000003070000000000000e00070000000000
m1 XOR m2: 000000000000000000000003070000000000000e00070000000000
iguais?    True
m2 recuperada sem a chave: Salario de Bia: R$ 9.200,00
com nonce novo, iguais?    False

$ grep -n "os.urandom(TAM_NONCE)" app/seguranca/cifragem.py
18:    nonce = os.urandom(TAM_NONCE)  # nonce novo a cada cifragem
21:    nonce_dek = os.urandom(TAM_NONCE)
```

## Correção

A app gera um nonce aleatório de 12 bytes a cada cifragem:

```bash
grep -n "os.urandom(TAM_NONCE)" app/seguranca/cifragem.py
```

## Reteste

A última linha da saída cifra `m2` com um nonce novo: `c1 XOR c2_novo` já não é igual a
`m1 XOR m2` (`False`). A app gera os dois nonces com `os.urandom(TAM_NONCE)` (linhas 18 e 21 de
`app/seguranca/cifragem.py`).

## Conclusão

A hipótese se confirmou. Com o nonce fixo em zeros, `c1 XOR c2` saiu idêntico a `m1 XOR m2`
(`000000000000000000000003070000000000000e00070000000000`): o fluxo de chave se repetiu e se cancelou.
Os bytes diferentes de zero marcam onde as mensagens diferem, o nome e os dígitos do valor. Nas
posições iguais, o XOR de um caractere com ele mesmo dá zero; nas outras, sobra a diferença entre os
códigos ASCII, como `A` (`0x41`) XOR `B` (`0x42`) = `0x03`.

Como conhecíamos `m1`, recuperamos `m2` inteira sem a chave: `Salario de Bia: R$ 9.200,00`. Com um
nonce novo, a igualdade sumiu. No GCM, repetir o nonce também expõe a chave de autenticação, o que
permitiria forjar tags, por isso a app sorteia um nonce a cada cifragem.

