# Dependencias e instalación del entorno

**Proyecto:** WSO2 Micro Integrator en un entorno de microservicios (Arquitecturas Orientadas a Servicios, UEx)
**Autores:** Victor Jimeno Juan y Javier Montero Pajuelo

Todo el entorno se ejecuta en contenedores Docker (sin máquinas virtuales). **No hace falta instalar Java, Python ni WSO2 en tu equipo**: solo Docker y un terminal con `bash` y `curl`.

> Resumen para quien tenga prisa: instala Docker → descomprime el repositorio → `bash scripts/verificar-entorno.sh` → `docker compose build` (con Internet, en casa) → `docker compose up -d` → comprueba los tres `curl` del paso 5.

---

## 1. Qué hay que tener (inventario completo de dependencias)

### 1.1 En tu equipo (anfitrión)

| Dependencia | Versión | Obligatoria | Para qué se usa |
|---|---|---|---|
| Docker Desktop (Windows/macOS) o Docker Engine (Linux) | reciente | Sí | Construir y ejecutar los 4 contenedores |
| Plugin Docker Compose **v2** (`docker compose`) | v2 reciente | Sí | `docker-compose.yml` (el comando antiguo `docker-compose` v1 no vale) |
| `bash` | 3.2 o superior | Sí | Scripts `.sh` y comandos del guion. Windows: **Git Bash** o **WSL2** |
| `curl` | cualquiera | Sí | Todas las pruebas del guion |
| Editor de texto (p. ej. VS Code) | cualquiera | Sí | Editar los XML de `mi/synapse-configs/` |
| `sed` / `dos2unix` | cualquiera | Solo si hay problemas de saltos de línea | Convertir CRLF a LF (ver §6) |
| Git | cualquiera | No | Solo si clonas el repositorio en lugar de descomprimir el ZIP |
| VS Code + extensión *WSO2 Integrator: MI* | ver nota | No | Solo para desarrollo visual de artefactos; **no se usa en la sesión** |

Recursos y puertos:

- **Memoria:** al menos 4 GB asignados a Docker (recomendado ~6 GB libres en el equipo); MI es una JVM y es el componente más exigente.
- **Disco:** ~3 GB libres para imágenes y volúmenes.
- **Puertos libres:** `8080` (Pedidos), `8081` (Inventario), `8082` (Catálogo), `8290` (MI). MI también expone `8253` y `9164` dentro de la red de Docker, pero no se publican en el anfitrión.
- **Procesador:** x86-64 o ARM (Apple Silicon incluido); las imágenes base son multiarquitectura y el ZIP de MI no depende de la plataforma.
- **Internet:** solo durante `docker compose build` (ver §5).

### 1.2 Dentro de los contenedores (se descargan solos al construir; no instalar a mano)

| Componente | Versión | Dónde se usa | Origen |
|---|---|---|---|
| Imagen base `python:3.12-slim` | 3.12 | Pedidos, Catálogo, Inventario | Docker Hub |
| Biblioteca estándar de Python | — | Los tres servicios: `http.server`, `sqlite3`, `json`, `urllib`, `xml.etree`, `re`, `uuid`, `threading`. **No hay `pip install` ni `requirements.txt`** | Incluida en Python |
| SQLite | la de Python | Almacenamiento propio de cada servicio (volumen de Docker) | Incluida en Python |
| Imagen base `eclipse-temurin:21-jre` | JRE 21 | Contenedor `mi` | Docker Hub |
| **WSO2 Integrator: MI** | **4.6.0** | Contenedor `mi` | ZIP oficial `wso2mi-4.6.0.zip` de la release `v4.6.0` en GitHub (`wso2/product-integrator-mi`) |
| Paquetes `apt`: `curl`, `unzip`, `ca-certificates` | los de la imagen | Solo al construir la imagen de MI | Repositorios de Debian/Ubuntu de la imagen base |

Notas de versión comprobadas en la documentación oficial de WSO2:

- MI 4.6.0 requiere **JDK 21 o 25**; la imagen usa el JRE 21, por lo que no hay que instalar ningún JDK en el equipo.
- Se construye una imagen propia (`aos/wso2mi:4.6.0`) porque, al revisar este trabajo (5/12/2026), el repositorio `wso2/wso2mi` de Docker Hub publicaba etiquetas solo hasta la 4.5.0.
- La extensión de VS Code (`WSO2.micro-integrator` en el Marketplace) es opcional; la práctica de clase se hace editando XML a mano.

### 1.3 Imágenes que se crean

| Imagen | Contenedor | Puerto publicado |
|---|---|---|
| `aos/pedidos:1` | `wso2-pedidos-pedidos-1` | 8080 |
| `aos/inventario:1` (la v2 la crea `tests/actualizacion.sh`) | `wso2-pedidos-inventario-1` | 8081 |
| `aos/catalogo:1` | `wso2-pedidos-catalogo-1` | 8082 |
| `aos/wso2mi:4.6.0` | `wso2-pedidos-mi-1` | 8290 |

---

## 2. Instalar Docker

Elige tu sistema. Si ya tienes `docker --version` y `docker compose version` funcionando, salta al §3.

**Windows 10/11**
1. Instala **Docker Desktop** desde <https://docs.docker.com/desktop/setup/install/windows-install/> con el *backend WSL 2* (el instalador lo propone).
2. Instala **Git for Windows** (<https://git-scm.com/download/win>), que incluye **Git Bash**. Alternativa: usa una distribución Ubuntu en WSL2 y ejecuta todo desde allí.
3. Abre **Docker Desktop** y espera a que indique "Engine running". Ejecuta el resto de comandos **desde Git Bash o WSL2**, no desde PowerShell ni CMD.
4. Coloca el proyecto dentro de tu carpeta de usuario (Docker Desktop la comparte por defecto; el despliegue en caliente de MI necesita que la carpeta esté compartida).

**macOS**
1. Instala **Docker Desktop** desde <https://docs.docker.com/desktop/setup/install/mac-install/> (elige Apple Silicon o Intel según tu equipo) y ábrelo.
2. El terminal por defecto sirve (`bash` 3.2 o `zsh`; los comandos del guion funcionan en ambos).

**Linux**
1. Instala **Docker Engine** y el **plugin Compose** siguiendo la guía oficial de tu distribución: <https://docs.docker.com/engine/install/> (y <https://docs.docker.com/compose/install/linux/>).
2. Para usar Docker sin `sudo`: `sudo usermod -aG docker $USER` y vuelve a iniciar sesión.
3. Comprueba que el servicio está activo: `sudo systemctl status docker`.

**Comprobación (todos los sistemas):**

```bash
docker --version
docker compose version
docker run --rm hello-world
```

---

## 3. Obtener el repositorio

Descomprime `wso2-pedidos.zip` (el del foro) o clona el repositorio, y entra en la carpeta:

```bash
cd wso2-pedidos
```

El fichero `.gitattributes` fuerza saltos de línea LF en los `.sh`, XML, Python y Dockerfile; así Git en Windows no los convierte a CRLF.

## 4. Verificar el equipo antes de construir

```bash
bash scripts/verificar-entorno.sh
```

Comprueba `bash`, `curl`, Docker, Compose v2, que el demonio responde, la memoria asignada a Docker, los cuatro puertos y que `mi/entrypoint.sh` no tiene saltos de línea de Windows. Corrige cualquier línea `[FALLO]` antes de seguir; los `[AVISO]` no impiden continuar.

## 5. Construir las imágenes (en casa, con Internet, antes de la clase)

```bash
docker compose build
```

La primera vez tarda unos minutos: descarga `python:3.12-slim` y `eclipse-temurin:21-jre`, y dentro de la imagen de MI descarga `wso2mi-4.6.0.zip` desde GitHub. Necesitas acceso a Docker Hub y a `github.com`.

## 6. Arrancar y comprobar

```bash
docker compose up -d --wait --no-build --pull never
docker compose ps        # 4 servicios; MI tarda ~40 s en pasar a "healthy"
curl -s localhost:8082/products                       # Catálogo: lista JSON de productos
curl -s "localhost:8081/inventory?wsdl" | head -5     # Inventario: WSDL del servicio SOAP
curl -s localhost:8290/inventario/stock/MON-001       # MI: {"mensaje":"MI funcionando","sku":"MON-001"}
```

Si los tres `curl` responden, el entorno está listo para la sesión. Para la práctica sigue `docs/GUION.md`.

**Pruebas completas (solo el equipo ponente).** Requieren aplicar antes la solución:

```bash
scripts/aplicar-solucion.sh
tests/pruebas.sh          # funcionales y de fallo; evidencias en tests/resultados/
tests/actualizacion.sh    # sustituye Inventario v1 -> v2 sin reiniciar Pedidos, Catálogo ni MI
tests/bench.sh 200        # latencia (mediana y p95), errores y consumo: directo vs. vía MI
scripts/reset-esqueleto.sh   # vuelve al estado inicial de la sesión
```

## 7. Parar y limpiar

```bash
docker compose down        # para y elimina los contenedores; conserva los datos
docker compose down -v     # además borra los volúmenes (vuelven los datos de ejemplo)
docker image rm aos/pedidos:1 aos/catalogo:1 aos/inventario:1 aos/inventario:2 aos/wso2mi:4.6.0   # liberar disco
```

---

## 8. Si no hay Internet en el aula

Para demostrar la actualización sin red, construye antes la segunda imagen con `INVENTARIO_VERSION=2 docker compose build inventario` desde Bash.

Con las imágenes ya construidas, `docker compose up -d --wait --no-build --pull never` **no necesita red**. El equipo ponente puede además exportarlas para repartirlas:

```bash
docker save -o imagenes.tar aos/pedidos:1 aos/catalogo:1 aos/inventario:1 aos/inventario:2 aos/wso2mi:4.6.0
docker load -i imagenes.tar      # en el equipo que las recibe
```

Después, en ese equipo basta con `docker compose up -d` (no hace falta `build`).

## 9. Problemas frecuentes

| Síntoma | Causa probable | Solución |
|---|---|---|
| `docker: command not found` o `Cannot connect to the Docker daemon` | Docker no instalado o sin arrancar | Abre Docker Desktop / `sudo systemctl start docker` |
| `docker: 'compose' is not a docker command` | Falta el plugin Compose v2 | Actualiza Docker Desktop o instala el plugin (§2) |
| `permission denied ... docker.sock` (Linux) | Tu usuario no está en el grupo `docker` | `sudo usermod -aG docker $USER` y reinicia la sesión |
| `port is already allocated` | Otro programa usa 8080/8081/8082/8290 | Ciérralo o cambia el puerto izquierdo en `docker-compose.yml` |
| `mi` queda `unhealthy` o tarda mucho | Poca RAM para Docker | Sube la memoria a ≥ 4 GB en Docker Desktop y `docker compose restart mi` |
| `exec /entrypoint.sh: no such file or directory` | `mi/entrypoint.sh` con saltos de línea CRLF | `sed -i 's/\r$//' mi/entrypoint.sh` (en macOS: `sed -i '' 's/\r$//' mi/entrypoint.sh`), luego `docker compose build mi` |
| `docker compose build mi` falla al descargar | Sin acceso a GitHub o proxy | Comprueba la red/proxy y reintenta `docker compose build mi` |
| `bash: ./scripts/...: Permission denied` | El ZIP perdió el bit de ejecución (Windows) | Ejecuta `bash scripts/aplicar-solucion.sh` (con `bash` delante) |
| Edito un XML y no cambia nada | Despliegue en caliente pendiente | Espera hasta 30 s; `docker compose logs --tail 20 mi` debe mostrar `[sync]`; si no, `docker compose restart mi` |
| El despliegue en caliente nunca ocurre (Windows/macOS) | Carpeta del proyecto fuera de las rutas compartidas con Docker | Mueve el proyecto a tu carpeta de usuario o compártela en Docker Desktop |
| `curl: Connection refused` justo tras `up` | MI aún arrancando | Espera a que `docker compose ps` muestre `healthy` |
| Los scripts `.sh` fallan en Windows | Se ejecutan en PowerShell/CMD | Usa Git Bash o WSL2 |

## 10. Referencias

- WSO2, *WSO2 Integrator: MI 4.6.0 Released!* (JDK 21 o 25, descarga del ZIP): <https://github.com/wso2/product-integrator-mi/releases/tag/v4.6.0>
- WSO2, *WSO2 Integrator: MI Documentation 4.6.0*: <https://mi.docs.wso2.com/en/4.6.0/get-started/introduction/>
- Docker, *Docker Compose*: <https://docs.docker.com/compose/>
