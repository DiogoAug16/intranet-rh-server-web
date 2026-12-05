"""Arquivos cifrados com AES-GCM, uma chave (DEK) por arquivo (etapa 8).

Formato gravado no disco:
nonce_dek (12) | DEK cifrada + tag (48) | nonce (12) | arquivo cifrado + tag (16 bytes no fim)
"""
import os

from cryptography.hazmat.primitives.ciphers.aead import AESGCM

from config import CHAVE_MESTRA

TAM_NONCE = 12
TAM_DEK_CIFRADA = 32 + 16  # DEK de 256 bits + tag do GCM


def cifrar(conteudo):
    dek = AESGCM.generate_key(bit_length=256)
    nonce = os.urandom(TAM_NONCE)  # nonce novo a cada cifragem
    cifrado = AESGCM(dek).encrypt(nonce, conteudo, None)

    nonce_dek = os.urandom(TAM_NONCE)
    dek_cifrada = AESGCM(CHAVE_MESTRA).encrypt(nonce_dek, dek, None)
    return nonce_dek + dek_cifrada + nonce + cifrado


def decifrar(dados):
    """Levanta InvalidTag se qualquer byte foi alterado."""
    fim_dek = TAM_NONCE + TAM_DEK_CIFRADA
    nonce_dek, dek_cifrada = dados[:TAM_NONCE], dados[TAM_NONCE:fim_dek]
    nonce, cifrado = dados[fim_dek:fim_dek + TAM_NONCE], dados[fim_dek + TAM_NONCE:]
    dek = AESGCM(CHAVE_MESTRA).decrypt(nonce_dek, dek_cifrada, None)
    return AESGCM(dek).decrypt(nonce, cifrado, None)
