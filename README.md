# Práctica de integración con WSO2 Micro Integrator

En este laboratorio conectarás un servicio de pedidos REST con un inventario SOAP. Modificarás la configuración de WSO2 MI y probarás el recorrido completo de un pedido, incluida la respuesta cuando Inventario no está disponible.

## Para empezar

1. [Prepara Docker y construye las imágenes](docs/INSTALACION.md). Haz este paso con conexión a Internet antes de la sesión.
2. [Sigue la práctica paso a paso](docs/PRACTICA.md). Parte del esqueleto y usa los archivos de [mi/fragmentos](mi/fragmentos/).
3. Al terminar, ejecuta `docker compose down` desde la carpeta del proyecto para parar el entorno y conservar los datos.

## Materiales

- [Diapositivas](docs/WSO2_presentacion.pptx)
- [Contratos REST y SOAP](contratos/REST.md)
- [Memoria del proyecto](docs/Memoria_WSO2.pdf)
- [Requisitos y soluciones a problemas de instalación](docs/INSTALACION_Y_DEPENDENCIAS.md)

| Carpeta | Qué encontrarás |
|---|---|
| `pedidos/`, `catalogo/`, `inventario/` | Los tres servicios del laboratorio |
| `mi/synapse-configs/` | Los XML que editarás durante la práctica |
| `mi/fragmentos/` | Los bloques XML de cada tarea |
| `mi/solucion/` | La integración completa para consultar al terminar |
| `scripts/` y `tests/` | Comprobaciones del entorno y pruebas del laboratorio |

**Autores**

Víctor Jimeno Juan y Javier Montero Pajuelo.
