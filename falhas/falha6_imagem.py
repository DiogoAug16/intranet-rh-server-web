"""Falha 6 em imagem: dois desenhos cifrados com AES-GCM e o mesmo nonce.

Grava caderno/falhas/img/falha-06-imagens.png com seis quadros, da esquerda para a direita:
m1, m2, c1, c2, c1 XOR c2 (nonce repetido) e c1 XOR c2 com nonce novo.
"""
import os
import struct
import zlib
from pathlib import Path

from cryptography.hazmat.primitives.ciphers.aead import AESGCM

LADO = 160  # pixels de cada quadro
ESPACO = 8  # pixels cinza entre os quadros
SAIDA = Path(__file__).parent.parent / "caderno/falhas/img/falha-06-imagens.png"


def desenho(dentro):
    """Quadro preto com o desenho em branco, um byte por pixel."""
    return bytes(255 if dentro(x, y) else 0 for y in range(LADO) for x in range(LADO))


def xor(a, b):
    return bytes(x ^ y for x, y in zip(a, b))


m1 = desenho(lambda x, y: (x - 60) ** 2 + (y - 80) ** 2 < 45 ** 2)  # círculo
m2 = desenho(lambda x, y: 75 <= x <= 140 and 40 <= y <= 120)  # quadrado

chave = AESGCM.generate_key(bit_length=256)
NONCE_FIXO = bytes(12)  # a falha: o mesmo nonce nas duas cifragens
c1 = AESGCM(chave).encrypt(NONCE_FIXO, m1, None)[:-16]
c2 = AESGCM(chave).encrypt(NONCE_FIXO, m2, None)[:-16]
c2_novo = AESGCM(chave).encrypt(os.urandom(12), m2, None)[:-16]
assert xor(c1, c2) == xor(m1, m2)

quadros = [m1, m2, c1, c2, xor(c1, c2), xor(c1, c2_novo)]
largura = len(quadros) * LADO + (len(quadros) - 1) * ESPACO
separador = bytes([128]) * ESPACO
# Cada linha do PNG começa com o byte 0 (sem filtro)
pixels = b"".join(
    b"\x00" + separador.join(q[y * LADO:(y + 1) * LADO] for q in quadros) for y in range(LADO)
)


def bloco(tipo, dados):
    return struct.pack(">I", len(dados)) + tipo + dados + struct.pack(">I", zlib.crc32(tipo + dados))


# PNG em tons de cinza, 8 bits por pixel
SAIDA.write_bytes(
    b"\x89PNG\r\n\x1a\n"
    + bloco(b"IHDR", struct.pack(">IIBBBBB", largura, LADO, 8, 0, 0, 0, 0))
    + bloco(b"IDAT", zlib.compress(pixels, 9))
    + bloco(b"IEND", b"")
)
print("Imagem gravada em", SAIDA)
