# Testes

Testes pytest das partes criptográficas da app. Eles rodam sem Docker e sem o laboratório no ar,
com chaves de teste definidas no `conftest.py`. Rode a partir da raiz do repositório, com o
`.venv` ativo:

```bash
pytest
```

| Arquivo | O que testa |
|---|---|
| `conftest.py` | Define chaves de teste e põe `app/` no caminho de import |
| `test_sessao.py` | Etapa 7: token válido aceito; token com usuário trocado, sem assinatura, expirado ou com caractere não ASCII recusado |
| `test_cifragem.py` | Etapa 8: cifra e decifra; DEK e nonce novos a cada cifragem; um byte alterado em qualquer parte bloqueia a decifragem |

Os scripts de `scripts/etapas/` continuam testando o laboratório inteiro, com o nginx e a app rodando. Estes testes
conferem só a lógica de `app/seguranca/`, em menos de um segundo.
