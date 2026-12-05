FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
# Só o código entra na imagem; o .env chega pelo docker-compose
COPY app/app.py app/medir_argon2.py ./
COPY app/templates templates/
# --forwarded-allow-ips: confia no X-Forwarded-Proto do nginx, para o url_for gerar links https://
CMD ["uvicorn", "app:app", "--host", "0.0.0.0", "--port", "5000", "--forwarded-allow-ips", "*"]
