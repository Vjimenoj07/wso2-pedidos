# Instalación del entorno (sin máquinas virtuales, con Docker)

> Versión corta. El inventario completo de dependencias, la instalación de Docker por sistema operativo y más soluciones a problemas están en [`INSTALACION_Y_DEPENDENCIAS.md`](INSTALACION_Y_DEPENDENCIAS.md).

Todo el trabajo se ejecuta en contenedores Docker. **No hace falta instalar Java, Python ni WSO2 en tu equipo.**

## Requisitos

- **Docker Desktop** (Windows/macOS) o **Docker Engine + plugin Compose v2** (Linux). Comprueba: `docker --version` y `docker compose version`.
- ~6 GB de RAM libres para Docker y ~3 GB de disco.
- Puertos libres: **8080, 8081, 8082, 8290**.
- Terminal con `bash` y `curl`: Linux/macOS (nativo), Windows (**Git Bash** o **WSL2**). Los scripts `.sh` y los comandos del guion están pensados para ese entorno.
- Un editor de texto (VS Code, por ejemplo) para editar los XML.
- Conexión a Internet **solo para el paso 3** (descarga las imágenes base y el ZIP oficial de WSO2 Integrator: MI 4.6.0 desde GitHub).

## Pasos

1. **Obtén el repositorio** (descomprime el ZIP del foro o clona el repositorio) y entra en la carpeta `wso2-pedidos`.
2. **Comprueba que Docker funciona y que el equipo cumple los requisitos:** `docker run --rm hello-world` y `bash scripts/verificar-entorno.sh`
3. **Construye las imágenes** (hazlo en casa, antes de la clase; tarda unos minutos la primera vez):
   ```bash
   docker compose build
   ```
4. **Arranca y verifica:**
   ```bash
   docker compose up -d --wait --no-build --pull never
   docker compose ps                       # 4 servicios; MI tarda ~40 s en estar "healthy"
   curl -s localhost:8082/products         # Catálogo: lista JSON de productos
   curl -s "localhost:8081/inventory?wsdl" | head -5   # Inventario: WSDL del servicio SOAP
   curl -s localhost:8290/inventario/stock/MON-001     # MI: {"mensaje":"MI funcionando",...}
   ```
5. **Parar:** `docker compose down` (añade `-v` para borrar también los datos).

Si el paso 4 funciona, estás listo para la sesión.

## Si no hay Internet en el aula

Para demostrar la actualización sin red, construye antes la segunda imagen con `INVENTARIO_VERSION=2 docker compose build inventario` desde Bash.

Con las imágenes ya construidas en casa, `docker compose up -d --wait --no-build --pull never` **no necesita red**. Alternativa: el equipo ponente puede exportar las imágenes (`docker save -o imagenes.tar aos/pedidos:1 aos/catalogo:1 aos/inventario:1 aos/inventario:2 aos/wso2mi:4.6.0`) y cargarlas con `docker load -i imagenes.tar`.

## Problemas frecuentes

| Síntoma | Causa probable | Solución |
|---|---|---|
| `port is already allocated` | Otro programa usa 8080/8081/8082/8290 | Cierra ese programa o cambia el puerto de la izquierda en `docker-compose.yml` |
| `mi` tarda mucho o queda `unhealthy` | Poca RAM para Docker | Sube la memoria en Docker Desktop (≥ 4 GB) y `docker compose restart mi` |
| La construcción de `mi` falla al descargar | Sin acceso a GitHub | Comprueba la red/proxy; reintenta `docker compose build mi` |
| Edito un XML y no cambia nada | Despliegue en caliente pendiente | Espera hasta 30 s; `docker compose logs --tail 20 mi` debe mostrar `[sync]`; si no, `docker compose restart mi` |
| `curl` da `Connection refused` justo tras `up` | MI aún arrancando | Espera a que `docker compose ps` muestre `healthy` |
| Los scripts `.sh` fallan en Windows | Se ejecutan en PowerShell/CMD | Usa Git Bash o WSL2 |
