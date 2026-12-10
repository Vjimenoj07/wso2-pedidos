# Práctica de WSO2 Micro Integrator

En esta práctica conectarás el servicio REST de Pedidos con un Inventario que habla SOAP. Partirás de una API de WSO2 que solo devuelve un mensaje provisional. A lo largo de la sesión harás que consulte el stock, devuelva los datos en JSON y responda cuando falle Inventario.

Trabaja en la carpeta que contiene `docker-compose.yml`. En Windows, usa **Git Bash** para los comandos y deja Docker Desktop abierto. Puedes editar los XML con VS Code o con el Bloc de notas. Las consultas GET se pueden abrir directamente en el navegador. Cuando haya que enviar un POST con datos, usa el comando `curl` del guion.

## 1. Arranca el laboratorio

Antes de empezar, sigue la [guía de instalación](INSTALACION.md) hasta construir las imágenes. Si vienes de un intento anterior y quieres volver a empezar, `bash scripts/reset-esqueleto.sh` sustituye los XML activos por el esqueleto original.

```bash
docker compose up -d --wait --no-build --pull never
docker compose ps
```

En la lista deben aparecer `catalogo`, `inventario`, `mi` y `pedidos` con el estado `healthy`. MI puede tardar un poco más que los demás.

Abre [el stock de MON-001 en WSO2](http://127.0.0.1:8290/inventario/stock/MON-001). En el navegador debería aparecer el mensaje provisional con el SKU que acabas de consultar.

```json
{"mensaje":"MI funcionando","sku":"MON-001"}
```

Este mensaje te confirma que la API de WSO2 está levantada. En el siguiente paso vas a consultar Inventario directamente para ver cómo responde el servicio SOAP.

## 2. Consulta Inventario por SOAP

Abre [el WSDL de Inventario](http://127.0.0.1:8081/inventory?wsdl) en el navegador y busca `GetStock` con **Ctrl + F**. Es la operación que vas a llamar para consultar las existencias de un SKU.

Para probar la operación, envía desde la carpeta del proyecto la petición de [`tests/soap-request.xml`](../tests/soap-request.xml).

```bash
curl -sS http://127.0.0.1:8081/inventory \
  -H 'Content-Type: text/xml' \
  -H 'SOAPAction: "urn:GetStock"' \
  --data-binary @tests/soap-request.xml
```

La petición consulta las existencias de `MON-001`. En el XML que devuelve Inventario, busca `<inv:quantity>15</inv:quantity>`.

## 3. Convierte la petición REST en una llamada SOAP

Ahora vas a hacer la misma consulta desde la API REST de WSO2.

1. Abre [`T2.xml`](../mi/fragmentos/T2.xml) en el editor y copia todo su contenido.
2. Abre `mi/synapse-configs/api/InventarioAPI.xml`. Busca `TAREA 2` y pega el fragmento en la línea siguiente al comentario. El bloque que pegues empieza con `<payloadFactory media-type="xml">` y termina con `</call>`. Debe quedar antes del comentario `TAREA 3`.
3. Deja el bloque `HOLA` en su sitio y guarda el archivo. Dale a WSO2 hasta 30 segundos para cargar el cambio. Aplica la misma espera cuando edites los XML en los siguientes pasos.

Abre [el stock de RAT-003 en WSO2](http://127.0.0.1:8290/inventario/stock/RAT-003). Usamos otro SKU para distinguir esta petición de la que hiciste en el paso anterior. En el navegador aún verás `{"mensaje":"MI funcionando","sku":"RAT-003"}`.

Para saber si la llamada SOAP llegó, abre en Docker Desktop **Containers**, despliega el grupo del laboratorio y entra en **Logs** del contenedor `inventario-1`. Desde Bash, puedes ver las ocho últimas líneas con `docker compose logs`.

```bash
docker compose logs --tail 8 inventario
```

Busca una línea nueva con `sku=RAT-003 quantity=42`. Esa línea confirma que WSO2 llegó a consultar Inventario.

## 4. Convierte la respuesta SOAP en JSON

En `mi/synapse-configs/api/InventarioAPI.xml`, busca `TAREA 3`, justo después del `</call>` que añadiste en el paso anterior. Pega debajo del comentario el contenido de [`T3.xml`](../mi/fragmentos/T3.xml).

En el mismo archivo, borra el bloque que va de `HOLA-INICIO` a `HOLA-FIN`, incluidas las dos marcas. Conserva los fragmentos de `TAREA 2` y `TAREA 3` y el cierre `</inSequence>`. Guarda los dos cambios juntos.

Prueba en el navegador un SKU que existe y otro que falta en Inventario.

- [`MON-001`](http://127.0.0.1:8290/inventario/stock/MON-001) devuelve `{"sku":"MON-001","quantity":15,"warehouse":"A1"}`.
- [`ZZZ-999`](http://127.0.0.1:8290/inventario/stock/ZZZ-999) devuelve `PRODUCT_NOT_FOUND` con HTTP 404. Para ver el código, pulsa **F12**, abre **Red / Network**, recarga y mira la columna **Estado / Status** de la petición a `ZZZ-999`. Puedes hacer lo mismo para comprobar los códigos HTTP del resto de la práctica.

Ahora usa `curl` desde Bash para pedir dos unidades de `MON-001`.

```bash
curl -sS -w '\nHTTP %{http_code}\n' \
  -H 'Content-Type: application/json' \
  --data '{"sku":"MON-001","quantity":2}' \
  http://127.0.0.1:8080/orders
```

La respuesta debe incluir `"status": "ACCEPTED"` y acabar en `HTTP 201`.

## 5. Sigue una petición por los cuatro servicios

Cuando un pedido pasa por varios servicios, el identificador de correlación te permite encontrarlo en todos los registros.

Copia [`T4_seq.xml`](../mi/fragmentos/T4_seq.xml) a `mi/synapse-configs/sequences/` y ponle a la copia el nombre `CorrelationSequence.xml`. Puedes hacerlo en el Explorador de archivos o con `cp` desde Bash.

```bash
cp mi/fragmentos/T4_seq.xml mi/synapse-configs/sequences/CorrelationSequence.xml
```

En `mi/synapse-configs/api/InventarioAPI.xml`, pega el contenido de [`T4_ref.xml`](../mi/fragmentos/T4_ref.xml) justo debajo del comentario `TAREA 4` y guarda. La referencia a la secuencia debe quedar antes de la llamada SOAP para que WSO2 pueda propagar el identificador a Inventario.

Abre [el stock de RAT-003](http://127.0.0.1:8290/inventario/stock/RAT-003), pulsa **F12** y recarga con la pestaña **Red / Network** abierta. Selecciona la petición a `RAT-003` y busca `X-Correlation-ID` en los encabezados de respuesta. Como la petición del navegador va directamente a WSO2, su identificador sirve para seguirla en los logs de MI e Inventario. Para ver los cuatro servicios, haz el pedido siguiente.

Usa la misma ventana de Bash para generar el identificador, enviar el pedido y buscarlo en los logs.

```bash
traza="clase-$(date +%s)"

curl -sS -w '\nHTTP %{http_code}\n' \
  -H 'Content-Type: application/json' \
  -H "X-Correlation-ID: $traza" \
  --data '{"sku":"RAT-003","quantity":1}' \
  http://127.0.0.1:8080/orders

docker compose logs pedidos catalogo mi inventario | grep -F "$traza"
```

El pedido debe devolver HTTP 201 e incluir tu valor `clase-...` en `correlationId`. Busca ese mismo valor en una línea de cada servicio. Catálogo consulta el producto, WSO2 recibe la petición, Inventario devuelve el stock y Pedidos registra el pedido.

## 6. Valida la entrada y simula fallos

### Prepara la validación y la respuesta de error

1. En `mi/synapse-configs/api/InventarioAPI.xml`, pega el contenido de [`T5a.xml`](../mi/fragmentos/T5a.xml) debajo de `TAREA 5a`. Debe quedar después de la referencia a `CorrelationSequence` y antes de `TAREA 2`.
2. En `mi/synapse-configs/endpoints/InventarioSOAP.xml`, pega el contenido de [`T5b.xml`](../mi/fragmentos/T5b.xml) debajo de `TAREA 5b`, dentro de `<address>` y antes de `</address>`. Guarda el archivo.
3. Copia [`T5c_seq.xml`](../mi/fragmentos/T5c_seq.xml) a `mi/synapse-configs/sequences/` con el nombre `ErrorSequence.xml`. Desde Bash puedes hacerlo con `cp`.

   ```bash
   cp mi/fragmentos/T5c_seq.xml mi/synapse-configs/sequences/ErrorSequence.xml
   ```

4. Vuelve a `InventarioAPI.xml` y añade `faultSequence="ErrorSequence"` a la etiqueta de apertura de `<resource>`. Conserva los atributos `methods` y `uri-template`.

   ```xml
   <resource methods="GET" uri-template="/stock/{sku}" faultSequence="ErrorSequence">
   ```

Guarda la API y espera a que WSO2 cargue los cambios. Abre [la consulta con el SKU `abc`](http://127.0.0.1:8290/inventario/stock/abc). Debe devolver `BAD_REQUEST` con HTTP 400.

### Comprueba qué pasa si Inventario se apaga

Detén Inventario con Compose.

```bash
docker compose stop inventario
```

En el navegador, [el stock de MON-001 a través de WSO2](http://127.0.0.1:8290/inventario/stock/MON-001) debe devolver `INVENTORY_UNAVAILABLE` con HTTP 503. Abre también [la lista de productos de Catálogo](http://127.0.0.1:8082/products). La lista debe seguir cargando con HTTP 200.

Con Inventario todavía apagado, usa `curl` para enviar un pedido de una unidad.

```bash
curl -sS -w '\nHTTP %{http_code}\n' \
  -H 'Content-Type: application/json' \
  --data '{"sku":"MON-001","quantity":1}' \
  http://127.0.0.1:8080/orders
```

Pedidos también debe devolver HTTP 503. Antes de simular la lentitud, vuelve a arrancar Inventario y espera a que aparezca como `healthy`.

```bash
docker compose start --wait inventario
```

### Simula una respuesta lenta

Envía esta configuración a Inventario para que añada cinco segundos de retraso a sus respuestas.

```bash
curl -fsS -H 'Content-Type: application/json' \
  --data '{"delay_ms":5000}' http://127.0.0.1:8081/admin/config
```

Recarga [la consulta de MON-001 en WSO2](http://127.0.0.1:8290/inventario/stock/MON-001). El tiempo de espera que configuraste en `T5b` es de tres segundos. El resultado esperado vuelve a ser HTTP 503 con `INVENTORY_UNAVAILABLE`.

Pon el retraso a cero antes de pasar al siguiente paso.

```bash
curl -fsS -H 'Content-Type: application/json' \
  --data '{"delay_ms":0}' http://127.0.0.1:8081/admin/config
```

Recarga `MON-001` y comprueba que vuelves a ver el JSON de stock con `quantity: 15`.

## 7. Amplía la respuesta de stock

Añade un campo booleano `available` que valga `true` si hay unidades y `false` si la cantidad es cero.

En `mi/synapse-configs/api/InventarioAPI.xml`, busca el `<format>` que devuelve `sku`, `quantity` y `warehouse`. En ese `payloadFactory`, añade `available` al formato de salida.

```xml
<format>{"sku":"$1","quantity":$2,"warehouse":"$3","available":$4}</format>
```

Deja `$4` sin comillas para que la respuesta contenga un booleano JSON. En el bloque `<args>` de ese mismo `payloadFactory`, coloca el cuarto argumento después del de `warehouse` y antes de `</args>`.

```xml
<arg xmlns:inv="http://aos.unex.es/inventario" evaluator="xml" expression="number(//inv:quantity/text()) &gt; 0"/>
```

Ese cuarto argumento compara con cero la cantidad que llegó en el XML de Inventario. Conserva `&gt;` tal como aparece en el ejemplo. Guarda el archivo y vuelve al navegador para probar un SKU con stock y otro sin unidades.

| Consulta | Resultado esperado |
|---|---|
| [`TEC-002`](http://127.0.0.1:8290/inventario/stock/TEC-002) | `"quantity":0` y `"available":false` |
| [`MON-001`](http://127.0.0.1:8290/inventario/stock/MON-001) | `"quantity":15` y `"available":true` |

Ambas consultas devuelven HTTP 200 porque los dos SKU existen.

## Cierre

Si un cambio no se refleja al recargar, comprueba que guardaste el XML en `mi/synapse-configs/`. Puedes ver si WSO2 lo cargó en los logs de `mi-1` en Docker Desktop o con `docker compose logs --tail 30 mi`. Busca la línea `[sync] desplegado` y revisa si MI informa de algún error al leer el XML.

Cuando termines, para el laboratorio con `docker compose down`. Los datos se conservan.
