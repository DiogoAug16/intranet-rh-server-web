"""Falha 6 passo a passo: cada conta do nonce repetido no AES-GCM, com uma pausa entre elas.

Usa as mesmas mensagens do falha6_nonce.py. Enter avança; sem terminal, roda tudo direto.
Uso: .venv/bin/python falhas/falha6_passo_a_passo.py
"""
import os
import sys

from cryptography.hazmat.primitives.ciphers.aead import AESGCM

aes = AESGCM(AESGCM.generate_key(bit_length=256))  # a chave é sorteada e nunca aparece
NONCE_FIXO = bytes(12)  # a falha: nonce fixo no código

m1 = b"Salario de Ana: R$ 7.500,00"
m2 = b"Salario de Bia: R$ 9.200,00"


def xor(a, b):
    return bytes(x ^ y for x, y in zip(a, b))


def cifrar(nonce, mensagem):
    return aes.encrypt(nonce, mensagem, None)[:-16]  # [:-16] tira a tag e deixa só o cifrado


def mostrar(nome, dados, texto=False):
    """Uma coluna por byte: em hexadecimal ou, com texto=True, o caractere."""
    print(f"{nome:<15}", " ".join(f"{chr(b):>2}" if texto else f"{b:02x}" for b in dados))


def passo(titulo, primeiro=False):
    if not primeiro and sys.stdin.isatty():
        input("\n[Enter para o próximo passo] ")
    print(f"\n== {titulo} ==\n")


passo("1. As duas mensagens", primeiro=True)
mostrar("m1 (texto)", m1, texto=True)
mostrar("m1 (bytes)", m1)
mostrar("m2 (texto)", m2, texto=True)
mostrar("m2 (bytes)", m2)
print("\nCada coluna é um byte, em hexadecimal. As duas mensagens têm 27 bytes.")

passo("2. O fluxo de chave F")
F = cifrar(NONCE_FIXO, bytes(len(m1)))
mostrar("nonce", NONCE_FIXO)
mostrar("F", F)
print("\nO AES cifra o nonce junto com um contador e gera F, que depende só da chave e do nonce.")
print("Para ver F, ciframos bytes zerados: 0 XOR F = F.")

passo("3. Cifrar m1: c1 = m1 XOR F")
c1 = cifrar(NONCE_FIXO, m1)
mostrar("m1", m1)
mostrar("F", F)
mostrar("c1", c1)
print("\nc1 é igual a m1 XOR F?", c1 == xor(m1, F))

passo("4. Cifrar m2 com o mesmo nonce: o mesmo F")
c2 = cifrar(NONCE_FIXO, m2)
mostrar("m2", m2)
mostrar("F", F)
mostrar("c2", c2)
mostrar("c1 (passo 3)", c1)
print("\nc2 é igual a m2 XOR F?", c2 == xor(m2, F))
print("Compare c2 com c1: os bytes só mudam nas colunas em que m1 e m2 diferem.")

passo("5. O atacante só tem c1 e c2, e faz o XOR dos dois")
mostrar("c1", c1)
mostrar("c2", c2)
mostrar("c1 XOR c2", xor(c1, c2))
mostrar("m1 XOR m2", xor(m1, m2))
print(f"{'':<15}", " ".join(" ^" if b else "  " for b in xor(m1, m2)))
print("\n(m1 XOR F) XOR (m2 XOR F): F aparece duas vezes, e F XOR F = 0. Sobra m1 XOR m2.")
print("Os zeros são as posições em que as mensagens são iguais; o ^ marca onde diferem.")
print("c1 XOR c2 é igual a m1 XOR m2?", xor(c1, c2) == xor(m1, m2))

passo("6. O atacante conhece m1 e recupera m2, sem a chave")
recuperada = xor(xor(c1, c2), m1)
mostrar("c1 XOR c2", xor(c1, c2))
mostrar("m1", m1)
mostrar("resultado", recuperada)
mostrar("como texto", recuperada, texto=True)
print("\n(m1 XOR m2) XOR m1 = m2. Mensagem recuperada:", recuperada.decode())

passo("7. Correção: nonce novo para m2")
nonce_novo = os.urandom(12)
F_novo = cifrar(nonce_novo, bytes(len(m2)))
c2_novo = cifrar(nonce_novo, m2)
mostrar("nonce novo", nonce_novo)
mostrar("F de m1", F)
mostrar("F de m2", F_novo)
mostrar("c1 XOR c2", xor(c1, c2_novo))
mostrar("m1 XOR m2", xor(m1, m2))
print("\nCom outro nonce, o F muda inteiro, e os dois fluxos não se cancelam no XOR.")
print("c1 XOR c2 é igual a m1 XOR m2?", xor(c1, c2_novo) == xor(m1, m2))
