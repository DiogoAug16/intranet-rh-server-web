import pytest
from cryptography.exceptions import InvalidTag

from seguranca.cifragem import cifrar, decifrar

CONTEUDO = b"contracheque de dezembro"


def test_decifrar_devolve_o_conteudo_original():
    assert decifrar(cifrar(CONTEUDO)) == CONTEUDO


def test_mesmo_arquivo_cifrado_duas_vezes_sai_diferente():
    assert cifrar(CONTEUDO) != cifrar(CONTEUDO)


@pytest.mark.parametrize("posicao", [0, 20, 72, -1])  # nonce da DEK, DEK, arquivo e tag
def test_um_byte_alterado_bloqueia_a_decifragem(posicao):
    dados = bytearray(cifrar(CONTEUDO))
    dados[posicao] ^= 1
    with pytest.raises(InvalidTag):
        decifrar(bytes(dados))
