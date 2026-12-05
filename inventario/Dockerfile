# Contexto de construccion: raiz del repositorio (necesita contratos/inventario.wsdl)
FROM python:3.12-slim
ARG INVENTARIO_VERSION=1
ENV PYTHONUNBUFFERED=1 INVENTARIO_VERSION=${INVENTARIO_VERSION}
WORKDIR /app
COPY inventario/app.py .
COPY contratos/inventario.wsdl .
CMD ["python", "app.py"]
