# Contratos del laboratorio

Los servicios usan la red interna de Docker para comunicarse. Desde el equipo anfitrión se accede por IPv4 local. Las rutas REST devuelven JSON. Cada cliente puede enviar `X-Correlation-ID` y recibe el identificador de la petición en la respuesta. Si no se aporta, el primer servicio que recibe la petición lo genera. Pedidos lo transmite a Catálogo y a MI, y MI lo propaga a Inventario.

## Pedidos en el puerto 8080

| Método y ruta | Petición | Respuesta correcta | Otros estados del contrato |
|---|---|---|---|
| `POST /orders` | `Content-Type: application/json` y cuerpo `{"sku":"MON-001","quantity":1}`. Formato de SKU `AAA-000` y cantidad entera positiva. | `201` con el resultado del pedido. | `400 BAD_REQUEST`, `404 PRODUCT_NOT_FOUND`, `409` con el resultado rechazado por falta de stock y `503` por fallo de una dependencia. |
| `GET /orders/{id}` | Identificador numérico devuelto en el alta. | `200` con el registro SQLite del pedido. | `404 ORDER_NOT_FOUND`. |
| `GET /health` | Sin cuerpo. | `200` con `{"status":"UP"}`. | |

El alta devuelve `id`, `sku`, `quantity`, `status`, `total`, `stockSeen` y `correlationId`. El estado puede ser `ACCEPTED` o `REJECTED_NO_STOCK`. Ambos resultados se guardan. La consulta por identificador devuelve `id`, `sku`, `quantity`, `status`, `total` y `correlation_id`. La comprobación de existencias es informativa y el stock permanece disponible para consultas posteriores.

## Catálogo en el puerto 8082

| Método y ruta | Petición | Respuesta correcta | Otros estados del contrato |
|---|---|---|---|
| `GET /products` | Sin cuerpo. | `200` con una lista de objetos `sku`, `name` y `price`. | |
| `GET /products/{sku}` | SKU en la ruta. | `200` con el producto. | `404 PRODUCT_NOT_FOUND`. |
| `GET /health` | Sin cuerpo. | `200` con `{"status":"UP"}`. | |

## Adaptador de Inventario en el puerto 8290

| Método y ruta | Petición | Respuesta correcta | Otros estados del contrato |
|---|---|---|---|
| `GET /inventario/stock/{sku}` | SKU `AAA-000` en la ruta. | `200` con `{"sku":"MON-001","quantity":15,"warehouse":"A1"}`. | `400 BAD_REQUEST`, `404 PRODUCT_NOT_FOUND`, `503 INVENTORY_UNAVAILABLE` por caída o timeout, y `503 INVENTORY_BAD_RESPONSE` por otros Fault SOAP. |

El contrato completo se activa al aplicar la solución o terminar T5. En T0 se obtiene la respuesta provisional `{"mensaje":"MI funcionando","sku":"MON-001"}`. El ejercicio final añade opcionalmente `available` como booleano.

Los errores JSON de las operaciones documentadas manejados por los servicios se devuelven con esta estructura. En un 503 de Pedidos el código puede proceder de MI o indicar un fallo en otra dependencia.

```json
{"error":{"code":"PRODUCT_NOT_FOUND","message":"Producto sin registro en inventario","correlationId":"clase-001"}}
```

## Inventario SOAP en el puerto 8081

- El [WSDL de Inventario](inventario.wsdl) se publica en `http://127.0.0.1:8081/inventory?wsdl`. La dirección `http://inventario:8081/inventory` del WSDL se resuelve dentro de la red de Docker.
- `POST /inventory` recibe un sobre SOAP 1.1 en `text/xml`, con `SOAPAction: "urn:GetStock"` y una petición `GetStockRequest` en el espacio de nombres `http://aos.unex.es/inventario`.
- Una consulta correcta devuelve HTTP 200 y `GetStockResponse` con `sku`, `quantity` y `warehouse`. Un SKU sin registro devuelve HTTP 500 con un Fault que contiene `PRODUCT_NOT_FOUND`. Una petición SOAP inválida devuelve HTTP 500 con `MALFORMED_REQUEST`.
- `GET /health` comprueba el proceso de Inventario. `POST /admin/config` recibe `{"delay_ms":5000}` para simular una respuesta lenta durante el ensayo. Se restablece con `{"delay_ms":0}`.

## Ejemplos desde Bash

```bash
curl -sS -H 'X-Correlation-ID: clase-001' \
  http://127.0.0.1:8290/inventario/stock/MON-001

curl -sS -i -H 'Content-Type: application/json' \
  --data '{"sku":"MON-001","quantity":1}' http://127.0.0.1:8080/orders
```