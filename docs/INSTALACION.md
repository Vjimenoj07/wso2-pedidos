# Instalación del entorno (sin máquinas virtuales, con Docker)

> Versión corta. El inventario completo de dependencias, la instalación de Docker por sistema operativo y más soluciones a problemas están en [`INSTALACION_Y_DEPENDENCIAS.md`](INSTALACION_Y_DEPENDENCIAS.md).

Todo el trabajo se ejecuta en contenedores Docker. **No hace falta instalar Java, Python ni WSO2 en tu equipo.**

## Requisitos

- **Docker Desktop** (Windows/macOS) o **Docker Engine + plugin Compose v2** (Linux). Comprueba: `docker --version` y `docker compose version`.
- ~6 GB de RAM libres para Docker y ~3 GB de disco.
- Puertos libres: **8080, 8081, 8082, 8290**.
- Terminal con `bash` y `curl`: Linux/macOS (nativo), Windows (**Git Bash**). Los scripts `.sh` y los comandos del guion están pensados para ese entorno.
- Un editor de texto (VS Code, por ejemplo) para editar los XML.
- Conexión a Internet para instalar las herramientas, descargar el proyecto, ejecutar `hello-world` por primera vez y construir las imágenes. Haz la preparación antes de la clase.

## Windows 10/11 desde cero

1. **Prepara WSL 2 para Docker.** Si todavía no tienes WSL, abre PowerShell como administrador, ejecuta el siguiente comando y reinicia Windows cuando se te pida. Docker Desktop puede usar WSL 2 sin instalar una distribución de Linux.

   ```powershell
   wsl --install --no-distribution
   ```

   Si ya tienes WSL, comprueba su versión con `wsl --version` y actualízalo con `wsl --update` si Docker Desktop te lo pide. Consulta la [guía de Microsoft](https://learn.microsoft.com/es-es/windows/wsl/install) si Windows no reconoce el comando.
2. **Instala y abre Docker Desktop.** Descarga el instalador para tu equipo desde la [guía oficial de Docker](https://docs.docker.com/desktop/setup/install/windows-install/). Usa el motor WSL 2 y los contenedores Linux. Abre Docker Desktop desde Inicio y espera a que el motor esté en ejecución. Docker Desktop ya incluye Docker Compose.
3. **Instala Git Bash.** Descarga [Git for Windows](https://git-scm.com/install/windows), ejecuta el instalador y conserva las opciones predeterminadas. Git Bash y `curl` vienen incluidos. Para editar los XML puedes usar [Visual Studio Code](https://code.visualstudio.com/Download) o un editor que ya tengas.
4. **Descarga y extrae el proyecto.** Usa el ZIP del foro o la opción **Code → Download ZIP** del [repositorio](https://github.com/Vjimenoj07/wso2-pedidos). En el Explorador de archivos, usa **Extraer todo** y abre la carpeta extraída que contiene `docker-compose.yml`. Haz clic derecho en un espacio vacío y elige **Open Git Bash here** (en Windows 11 puede estar en **Mostrar más opciones**).
5. **Comprueba las herramientas desde Git Bash.** Los tres comandos deben mostrar sus versiones. A continuación, empieza en el paso 2 de [Preparar y arrancar el laboratorio](#preparar-y-arrancar-el-laboratorio) sin cambiar de terminal.

   ```bash
   docker --version
   docker compose version
   curl --version
   ```

Para ejecutar los comandos del laboratorio y los scripts `.sh` en Windows, usa **Git Bash**. Deja Docker Desktop abierto durante la práctica.

## Preparar y arrancar el laboratorio

1. **Obtén el repositorio** (descomprime el ZIP del foro o clona el repositorio) y entra en la carpeta `wso2-pedidos`.
2. **Comprueba que Docker funciona y que el equipo cumple los requisitos.** Corrige cualquier línea `[FALLO]` antes de seguir.

   ```bash
   docker run --rm hello-world
   bash scripts/verificar-entorno.sh
   ```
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

Si el paso 4 funciona, puedes empezar la [práctica](PRACTICA.md).

## Si no hay Internet en el aula

Para demostrar la actualización sin red, construye antes la segunda imagen con `INVENTARIO_VERSION=2 docker compose build inventario` desde Bash.

Con las imágenes ya construidas en casa, `docker compose up -d --wait --no-build --pull never` **no necesita red**. También puedes exportar las imágenes (`docker save -o imagenes.tar aos/pedidos:1 aos/catalogo:1 aos/inventario:1 aos/inventario:2 aos/wso2mi:4.6.0`) y cargarlas con `docker load -i imagenes.tar`.

## Problemas frecuentes

| Síntoma | Causa probable | Solución |
|---|---|---|
| `port is already allocated` | Otro programa usa 8080/8081/8082/8290 | Cierra ese programa o cambia el puerto de la izquierda en `docker-compose.yml` |
| `mi` tarda mucho o queda `unhealthy` | Poca RAM para Docker | Sube la memoria en Docker Desktop (≥ 4 GB) y `docker compose restart mi` |
| La construcción de `mi` falla al descargar | Sin acceso a GitHub | Comprueba la red/proxy; reintenta `docker compose build mi` |
| Edito un XML y no cambia nada | Despliegue en caliente pendiente | Espera hasta 30 s; `docker compose logs --tail 20 mi` debe mostrar `[sync]`; si no, `docker compose restart mi` |
| `curl` da `Connection refused` justo tras `up` | MI aún arrancando | Espera a que `docker compose ps` muestre `healthy` |
| Los scripts `.sh` fallan en Windows | Se ejecutan en PowerShell/CMD | Abre Git Bash en la carpeta que contiene `docker-compose.yml` |
