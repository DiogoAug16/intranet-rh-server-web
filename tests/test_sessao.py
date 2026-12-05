import base64
import json
import time

from seguranca.sessao import assinar, criar_token, ler_token


def test_token_valido_devolve_o_usuario():
    assert ler_token(criar_token("teste1")) == "teste1"


def test_token_com_usuario_trocado_e_recusado():
    corpo, assinatura = criar_token("teste1").split(".")
    dados = json.loads(base64.urlsafe_b64decode(corpo))
    dados["usuario"] = "teste2"
    corpo_forjado = base64.urlsafe_b64encode(json.dumps(dados).encode()).decode()
    assert ler_token(f"{corpo_forjado}.{assinatura}") is None


def test_token_sem_assinatura_e_recusado():
    corpo, _ = criar_token("teste1").split(".")
    assert ler_token(f"{corpo}.") is None
    assert ler_token("lixo") is None


def test_token_expirado_e_recusado():
    dados = json.dumps({"usuario": "teste1", "exp": int(time.time()) - 1})
    corpo = base64.urlsafe_b64encode(dados.encode()).decode()
    assert ler_token(f"{corpo}.{assinar(corpo)}") is None


def test_token_com_caractere_nao_ascii_e_recusado():
    corpo, _ = criar_token("teste1").split(".")
    assert ler_token(f"{corpo}.é") is None
