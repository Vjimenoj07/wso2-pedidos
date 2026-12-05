# WSO2 Micro Integrator en un entorno de microservicios

Caso de gestión de pedidos para la asignatura *Arquitecturas Orientadas a Servicios* (UEx).
Autores: Victor Jimeno Juan (arquitectura, contratos, mediación) y Javier Montero Pajuelo (servicios, despliegue, validación).

```
cliente ──REST/JSON──▶ Pedidos ──REST/JSON──▶ Catálogo
                          │
                          └──REST/JSON──▶ WSO2 MI ──SOAP/XML──▶ Inventario (heredado simulado)
```
Cada servicio corre en su contenedor con su propio almacenamiento (SQLite en un volumen). Pedidos decide la aceptación; MI solo adapta interfaces (REST↔SOAP, JSON↔XML), valida, aplica timeouts y propaga `X-Correlation-ID`.

| Carpeta | Contenido |
|---|---|
| `contratos/` | WSDL del servicio heredado y contratos REST |
| `pedidos/`, `catalogo/`, `inventario/` | Servicios (Python, solo biblioteca estándar) |
| `mi/` | Imagen de WSO2 MI 4.6.0, artefactos `esqueleto/` (clase) y `solucion/`; `synapse-configs/` es lo que se despliega |
| `tests/` | `pruebas.sh` (funcionales y de fallo), `actualizacion.sh` (sustituir Inventario), `bench.sh` (latencia y recursos) |
| `scripts/` | `verificar-entorno.sh` (requisitos), `reset-esqueleto.sh`, `aplicar-solucion.sh` |
| `docs/` | `INSTALACION.md` (guía corta), `INSTALACION_Y_DEPENDENCIAS.md` (completa), `GUION.md` (práctica), `GUION_EXPOSICION.md` (notas del orador), `WSO2_presentacion.pptx` |

La [memoria del laboratorio](docs/Memoria_WSO2.pdf) recoge la arquitectura y los resultados. El [registro del ensayo](tests/resultados/ensayo-final.txt) incluye las comprobaciones y el benchmark.

## Uso rápido
```bash
bash scripts/verificar-entorno.sh    # requisitos (ver docs/INSTALACION_Y_DEPENDENCIAS.md)
docker compose build
docker compose up -d --wait --no-build --pull never
bash scripts/aplicar-solucion.sh          # o trabajar desde el esqueleto siguiendo docs/GUION.md
bash tests/pruebas.sh                     # evidencias en tests/resultados/
bash tests/actualizacion.sh
bash tests/bench.sh 200
```

## API
Consulta los [contratos REST y SOAP](contratos/REST.md) para ver rutas, campos y códigos de error.
- `POST :8080/orders` `{"sku":"MON-001","quantity":2}` → 201 aceptado · 409 sin stock · 400 mal formado · 404 producto inexistente · 503 dependencia no disponible
- `GET :8290/inventario/stock/{sku}` (MI) → `{"sku","quantity","warehouse"}`
- Errores homogéneos: `{"error":{"code","message","correlationId"}}`
- Datos de ejemplo: `MON-001` (15), `TEC-002` (0), `RAT-003` (42), `CAB-004` (7)
