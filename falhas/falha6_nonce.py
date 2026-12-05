"""Falha 6: mesmo nonce usado duas vezes com a mesma chave no AES-GCM.

O GCM cifra com XOR de um fluxo de chave que só depende de (chave, nonce).
Repetindo o nonce, o fluxo se repete e c1 XOR c2 = m1 XOR m2.
"""
import os

from cryptography.hazmat.primitives.ciphers.aead import AESGCM

chave = AESGCM.generate_key(bit_length=256)
NONCE_FIXO = bytes(12)  # a falha: nonce fixo no código

# Dois textos conhecidos e sintéticos, do mesmo tamanho
m1 = b"Salario de Ana: R$ 7.500,00"
m2 = b"Salario de Bia: R$ 9.200,00"


def xor(a, b):
    return bytes(x ^ y for x, y in zip(a, b))


# [:-16] tira a tag do final e deixa só o texto cifrado
c1 = AESGCM(chave).encrypt(NONCE_FIXO, m1, None)[:-16]
c2 = AESGCM(chave).encrypt(NONCE_FIXO, m2, None)[:-16]

print("c1 XOR c2:", xor(c1, c2).hex())
print("m1 XOR m2:", xor(m1, m2).hex())
print("iguais?   ", xor(c1, c2) == xor(m1, m2))

# Quem conhece m1 recupera m2 sem saber a chave
print("m2 recuperada sem a chave:", xor(xor(c1, c2), m1).decode())

# Correção: nonce novo a cada cifragem
c2_novo = AESGCM(chave).encrypt(os.urandom(12), m2, None)[:-16]
print("com nonce novo, iguais?   ", xor(c1, c2_novo) == xor(m1, m2))
