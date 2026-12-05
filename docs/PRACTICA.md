# Práctica de WSO2 Micro Integrator

Conectarás el servicio REST de Pedidos con un inventario SOAP. Trabaja desde la carpeta `wso2-pedidos` en Bash, con Docker abierto y un editor para los XML.

## 1. Arranca el laboratorio

Completa primero la [instalación](INSTALACION.md). Si ya aplicaste la solución en un intento anterior, restablece el esqueleto con `bash scripts/reset-esqueleto.sh`.

```bash
docker compose up -d --wait --no-build --pull never
docker compose ps
curl -sS http://127.0.0.1:8290/inventario/stock/MON-001
```

Comprueba que los cuatro servicios están activos y que MI devuelve `{"mensaje":"MI funcionando","sku":"MON-001"}`.

## 2. Consulta Inventario por SOAP

Descarga el WSDL y lanza una petición al servicio de Inventario.

```bash
curl -fsS 'http://127.0.0.1:8081/inventory?wsdl' | head -20

curl -sS http://127.0.0.1:8081/inventory \
  -H 'Content-Type: text/xml' \
  -H 'SOAPAction: "urn:GetStock"' \
  --data-binary @tests/soap-request.xml
```

Identifica la operación `GetStock` en el WSDL y localiza `<inv:quantity>15</inv:quantity>` en la respuesta.

## 3. Convierte la petición REST en una llamada SOAP

Abre `mi/synapse-configs/api/InventarioAPI.xml`. Inserta el contenido de [T2.xml](../mi/fragmentos/T2.xml) en `TAREA 2` y deja el bloque `HOLA` en su sitio. Guarda el archivo.

```bash
curl -sS http://127.0.0.1:8290/inventario/stock/MON-001
docker compose logs --tail 8 inventario
```

La respuesta sigue siendo provisional. Comprueba en el registro de Inventario que la petición llegó con el SKU `MON-001`.

## 4. Convierte la respuesta SOAP en JSON

En el mismo archivo, inserta [T3.xml](../mi/fragmentos/T3.xml) en `TAREA 3`, justo después de `<call>` y su cierre. Elimina todo el bloque comprendido entre `HOLA-INICIO` y `HOLA-FIN`, incluidas las marcas. Guarda ambos cambios juntos.

```bash
curl -sS http://127.0.0.1:8290/inventario/stock/MON-001

curl -sS -w '\nHTTP %{http_code}\n' \
  http://127.0.0.1:8290/inventario/stock/ZZZ-999

curl -sS -w '\nHTTP %{http_code}\n' \
  -H 'Content-Type: application/json' \
  --data '{"sku":"MON-001","quantity":2}' \
  http://127.0.0.1:8080/orders
```

La primera consulta devuelve el SKU, la cantidad y el almacén. La segunda devuelve HTTP 404. El pedido válido devuelve HTTP 201.

## 5. Sigue una petición por los cuatro servicios

Copia la secuencia de correlación en el directorio que MI vigila.

```bash
cp mi/fragmentos/T4_seq.xml \
   mi/synapse-configs/sequences/CorrelationSequence.xml
```

En `api/InventarioAPI.xml`, dentro de `mi/synapse-configs/`, añade [T4_ref.xml](../mi/fragmentos/T4_ref.xml) en `TAREA 4` y guarda. Después envía un pedido con un identificador de correlación.

```bash
traza="clase-$(date +%s)"

curl -sS -H 'Content-Type: application/json' \
  -H "X-Correlation-ID: $traza" \
  --data '{"sku":"RAT-003","quantity":1}' \
  http://127.0.0.1:8080/orders

docker compose logs --no-log-prefix pedidos catalogo mi inventario | grep "$traza"
```

Localiza el mismo identificador en Pedidos, Catálogo, MI e Inventario.

## 6. Valida la entrada y simula fallos

1. Inserta [T5a.xml](../mi/fragmentos/T5a.xml) en `TAREA 5a` de `api/InventarioAPI.xml`.
2. Inserta [T5b.xml](../mi/fragmentos/T5b.xml) en `TAREA 5b` de `endpoints/InventarioSOAP.xml`, dentro de `<address>`.
3. Copia [T5c_seq.xml](../mi/fragmentos/T5c_seq.xml) a `mi/synapse-configs/sequences/ErrorSequence.xml`. En el `<resource>` de la API, añade `faultSequence="ErrorSequence"` y conserva sus otros atributos.

```bash
cp mi/fragmentos/T5c_seq.xml mi/synapse-configs/sequences/ErrorSequence.xml
curl -sS -w '\nHTTP %{http_code}\n' \
  http://127.0.0.1:8290/inventario/stock/abc
```

El SKU incorrecto debe devolver HTTP 400. A continuación, para Inventario y comprueba qué sucede con Pedidos y Catálogo.

```bash
docker compose stop inventario

curl -sS -w '\nHTTP %{http_code}\n' \
  -H 'Content-Type: application/json' \
  --data '{"sku":"MON-001","quantity":1}' \
  http://127.0.0.1:8080/orders

curl -sS -o /dev/null -w 'Catálogo HTTP %{http_code}\n' \
  http://127.0.0.1:8082/products

docker compose start --wait inventario
```

Pedidos debe devolver HTTP 503 y Catálogo debe seguir devolviendo HTTP 200. Con Inventario de nuevo operativo, simula una respuesta lenta y restablece después el simulador.

```bash
curl -fsS -H 'Content-Type: application/json' \
  --data '{"delay_ms":5000}' http://127.0.0.1:8081/admin/config

curl -sS -w '\nHTTP %{http_code}\n' \
  http://127.0.0.1:8290/inventario/stock/MON-001

curl -fsS -H 'Content-Type: application/json' \
  --data '{"delay_ms":0}' http://127.0.0.1:8081/admin/config
```

La consulta lenta debe devolver HTTP 503 con `INVENTORY_UNAVAILABLE`.

## 7. Amplía la respuesta de stock

En la rama que genera el JSON de existencias, añade un campo booleano `available`. Debe valer `true` cuando `quantity` sea mayor que cero. Usa un argumento adicional de `payloadFactory` para obtener el valor a partir del XML.

```bash
curl -sS http://127.0.0.1:8290/inventario/stock/TEC-002
curl -sS http://127.0.0.1:8290/inventario/stock/MON-001
```

Comprueba que `TEC-002` devuelve `available: false` y que `MON-001` devuelve `available: true`.

## Cierre

Si un cambio XML no aparece al probarlo, revisa `docker compose logs --tail 30 mi`. Busca errores de sintaxis o de despliegue. Cuando termines, para el entorno con `docker compose down`. Los datos se conservan.
