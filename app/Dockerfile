FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
# UID 1000, o mesmo do usuário comum no Linux e no WSL, para os dois escreverem em app/dados
RUN useradd --uid 1000 --no-create-home app
# Só o código entra na imagem; o .env chega pelo compose.yaml e os dados por volume
COPY app/*.py ./
COPY app/seguranca seguranca/
COPY app/rotas rotas/
COPY app/templates templates/
COPY app/static static/
USER app
# --forwarded-allow-ips: confia no X-Forwarded-Proto do nginx, para o url_for gerar links https://
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "5000", "--forwarded-allow-ips", "*"]
