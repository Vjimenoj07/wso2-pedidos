# Guion de la sesión — WSO2 Micro Integrator en un entorno de microservicios

**Duración prevista:** 75 min · **Autores:** Victor Jimeno Juan y Javier Montero Pajuelo
**Antes de venir:** seguir `INSTALACION.md` hasta el paso 4 (el entorno debe arrancar en tu portátil).

## Cómo funciona la práctica

Partimos del **esqueleto** (`mi/synapse-configs/`): MI está desplegado pero solo contesta "MI funcionando".
En cada tarea **pegas un fragmento de este guion** en el fichero indicado, guardas, y MI lo **despliega en caliente**
(unos 10-30 s; verás primero `[sync] desplegado ...` y luego el mensaje del desplegador de MI en `docker compose logs -f mi`). Si pasados 30 s no cambia nada: `docker compose restart mi`.
Si alguien se atasca: `scripts/aplicar-solucion.sh` deja la solución completa (y `scripts/reset-esqueleto.sh` vuelve al inicio).

Ficheros que editaremos (todos en `mi/synapse-configs/`):
`api/InventarioAPI.xml` · `endpoints/InventarioSOAP.xml` · `sequences/CorrelationSequence.xml` (nuevo) · `sequences/ErrorSequence.xml` (nuevo)

## Cronograma

| Min | Bloque | Transparencias |
|---|---|---|
| 0-5 | Contexto y objetivos | 1-3 |
| 5-13 | Introducción a SOAP/XML | 4-6 |
| 13-23 | ESB frente a microservicios; WSO2 MI | 7-10 |
| 23-27 | Arquitectura del caso | 11-12 |
| 27-65 | **Práctica (T0-T5 + ejercicio)** | 13-14 |
| 65-75 | Resultados, costes y conclusiones | 15-17 |
| 75-85 | Preguntas | |
| 85-90 | Margen ante retrasos | |

## Mini-introducción a SOAP/XML (para la transparencia 4-6)

SOAP es un protocolo de mensajería sobre XML, normalmente sobre HTTP `POST`. Un mensaje es un **Envelope** con un **Header** opcional y un **Body** obligatorio. El contrato lo describe un **WSDL**: tipos (XSD), mensajes, operaciones (`portType`), enlace (`binding`) y dirección (`service`).

```xml
<soapenv:Envelope xmlns:soapenv="http://schemas.xmlsoap.org/soap/envelope/" xmlns:inv="http://aos.unex.es/inventario">
  <soapenv:Body>
    <inv:GetStockRequest><inv:sku>MON-001</inv:sku></inv:GetStockRequest>
  </soapenv:Body>
</soapenv:Envelope>
```

| | REST/JSON | SOAP/XML |
|---|---|---|
| Contrato | Documentación REST del laboratorio | WSDL 1.1 en Inventario |
| Operaciones | Verbos HTTP sobre recursos | El Body identifica la operación. Inventario usa HTTP `POST` |
| Errores | Códigos HTTP | `soapenv:Fault` (HTTP 500 en SOAP 1.1) |
| Formato | JSON | XML con espacios de nombres |

---

## T0 · Arrancar el entorno (4 min)

```bash
docker compose up -d --wait --no-build --pull never
docker compose ps          # los 4 servicios en running/healthy
curl -s localhost:8290/inventario/stock/MON-001
```
**Esperado:** `{"mensaje":"MI funcionando","sku":"MON-001"}`

## T1 · Hablar SOAP "a mano" con el sistema heredado (4 min)

```bash
curl -s "127.0.0.1:8081/inventory?wsdl" | head -20          # el contrato (WSDL)
curl -s -X POST localhost:8081/inventory -H "Content-Type: text/xml" -H 'SOAPAction: "urn:GetStock"' -d @tests/soap-request.xml
```
**Esperado:** un `Envelope` con `<inv:quantity>15</inv:quantity>`. Prueba también con un SKU inexistente (edita `tests/soap-request.xml`) y observa el `soapenv:Fault`.
**Pregunta:** ¿qué tendría que saber un cliente REST para consumir esto sin MI?

## T2 · REST → SOAP (9 min)

**Fichero:** `api/InventarioAPI.xml`. Pega este bloque donde pone `TAREA 2`:

```xml
<payloadFactory media-type="xml">
    <format>
        <soapenv:Envelope xmlns:soapenv="http://schemas.xmlsoap.org/soap/envelope/" xmlns:inv="http://aos.unex.es/inventario">
            <soapenv:Body>
                <inv:GetStockRequest>
                    <inv:sku>$1</inv:sku>
                </inv:GetStockRequest>
            </soapenv:Body>
        </soapenv:Envelope>
    </format>
    <args>
        <arg evaluator="xml" expression="$ctx:uri.var.sku"/>
    </args>
</payloadFactory>
<header name="Action" value="urn:GetStock"/>
<property name="HTTP_METHOD" value="POST" scope="axis2"/>
<property name="NO_ENTITY_BODY" scope="axis2" action="remove"/>
<property name="DISABLE_CHUNKING" scope="axis2" value="true"/>
<property name="REST_URL_POSTFIX" scope="axis2" action="remove"/>
<call>
    <endpoint key="InventarioSOAP"/>
</call>
```

Guarda. MI ya llama a Inventario y sigue devolviendo el JSON provisional del bloque HOLA.
En T3 sustituirás esa respuesta por el JSON de existencias.

## T3 · SOAP/XML → JSON (5 min)

**Fichero:** `api/InventarioAPI.xml`. Borra el bloque entre `HOLA-INICIO` y `HOLA-FIN`, incluidas las marcas. Pega el siguiente fragmento justo después de `call`, donde pone `TAREA 3`, y guarda ambos cambios juntos.

```xml
<filter xpath="boolean(//soapenv:Fault)" xmlns:soapenv="http://schemas.xmlsoap.org/soap/envelope/">
    <then>
        <filter xpath="normalize-space(//soapenv:Fault/faultstring) = 'PRODUCT_NOT_FOUND'">
            <then>
                <property name="faultCode" value="PRODUCT_NOT_FOUND"/>
                <property name="faultMessage" value="Producto sin registro en inventario"/>
                <property name="HTTP_SC" value="404" scope="axis2"/>
            </then>
            <else>
                <property name="faultCode" value="INVENTORY_BAD_RESPONSE"/>
                <property name="faultMessage" value="Respuesta SOAP de Inventario no valida"/>
                <property name="HTTP_SC" value="503" scope="axis2"/>
            </else>
        </filter>
        <payloadFactory media-type="json">
            <format>{"error":{"code":"$1","message":"$2","correlationId":"$3"}}</format>
            <args>
                <arg evaluator="xml" expression="$ctx:faultCode"/>
                <arg evaluator="xml" expression="$ctx:faultMessage"/>
                <arg evaluator="xml" expression="$ctx:correlationId"/>
            </args>
        </payloadFactory>
    </then>
    <else>
        <payloadFactory media-type="json">
            <format>{"sku":"$1","quantity":$2,"warehouse":"$3"}</format>
            <args>
                <arg xmlns:inv="http://aos.unex.es/inventario" evaluator="xml" expression="//inv:sku/text()"/>
                <arg xmlns:inv="http://aos.unex.es/inventario" evaluator="xml" expression="//inv:quantity/text()"/>
                <arg xmlns:inv="http://aos.unex.es/inventario" evaluator="xml" expression="//inv:warehouse/text()"/>
            </args>
        </payloadFactory>
        <property name="HTTP_SC" value="200" scope="axis2"/>
    </else>
</filter>
<property name="X-Correlation-ID" expression="$ctx:correlationId" scope="transport"/>
<property name="messageType" value="application/json" scope="axis2"/>
<property name="ContentType" value="application/json" scope="axis2"/>
<respond/>
```

```bash
curl -s localhost:8290/inventario/stock/MON-001     # {"sku":"MON-001","quantity":15,"warehouse":"A1"}
curl -s -w ' [%{http_code}]\n' localhost:8290/inventario/stock/ZZZ-999   # 404 con error JSON
curl -s -X POST localhost:8080/orders -d '{"sku":"MON-001","quantity":2}' # Pedidos usa MI de extremo a extremo
```
El Fault `PRODUCT_NOT_FOUND` se traduce en HTTP 404. Los demás Fault SOAP se devuelven como HTTP 503 con `INVENTORY_BAD_RESPONSE`.

**Idea clave:** MI traduce interfaces; la **decisión de aceptar el pedido** sigue en Pedidos.

## T4 · Identificador de correlación (5 min)

1. **Crea** `sequences/CorrelationSequence.xml` con este contenido:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<sequence name="CorrelationSequence" xmlns="http://ws.apache.org/ns/synapse">
    <!-- Lee X-Correlation-ID; si no llega, genera uno a partir del MessageID de MI -->
    <property name="correlationId" expression="$trp:X-Correlation-ID" scope="default" type="STRING"/>
    <filter xpath="string-length($ctx:correlationId) = 0">
        <then>
            <property name="correlationId" expression="get-property('MessageID')" scope="default" type="STRING"/>
        </then>
        <else/>
    </filter>
    <!-- Se propaga hacia el backend SOAP en la cabecera HTTP -->
    <property name="X-Correlation-ID" expression="$ctx:correlationId" scope="transport"/>
    <log level="custom">
        <property name="evento" value="peticion-recibida"/>
        <property name="correlationId" expression="$ctx:correlationId"/>
        <property name="sku" expression="$ctx:uri.var.sku"/>
    </log>
</sequence>
```

2. En `api/InventarioAPI.xml`, donde pone `TAREA 4`, añade:

```xml
<sequence key="CorrelationSequence"/>
```

```bash
curl -s -H "X-Correlation-ID: clase-001" localhost:8290/inventario/stock/MON-001
docker compose logs --no-log-prefix | grep clase-001     # aparece en MI e Inventario
curl -s -X POST localhost:8080/orders -H "X-Correlation-ID: clase-002" -d '{"sku":"RAT-003","quantity":1}'
docker compose logs --no-log-prefix | grep clase-002     # aparece en Pedidos, Catálogo, MI e Inventario
```

## T5 · Validación, tiempos máximos y errores homogéneos (7 min)

**5a. Validación.** En `api/InventarioAPI.xml`, donde pone `TAREA 5a`:

```xml
<filter source="$ctx:uri.var.sku" regex="^[A-Z]{3}-[0-9]{3}$">
    <then/>
    <else>
        <payloadFactory media-type="json">
            <format>{"error":{"code":"BAD_REQUEST","message":"SKU con formato invalido","correlationId":"$1"}}</format>
            <args>
                <arg evaluator="xml" expression="$ctx:correlationId"/>
            </args>
        </payloadFactory>
        <property name="HTTP_SC" value="400" scope="axis2"/>
        <property name="messageType" value="application/json" scope="axis2"/>
        <property name="ContentType" value="application/json" scope="axis2"/>
        <respond/>
    </else>
</filter>
```

**5b. Timeout.** En `endpoints/InventarioSOAP.xml`, sustituye el comentario `TAREA 5b` por:

```xml
<timeout>
    <duration>3000</duration>
    <responseAction>fault</responseAction>
</timeout>
<suspendOnFailure>
    <initialDuration>1000</initialDuration>
    <progressionFactor>1.0</progressionFactor>
    <maximumDuration>1000</maximumDuration>
</suspendOnFailure>
<markForSuspension>
    <retriesBeforeSuspension>0</retriesBeforeSuspension>
</markForSuspension>
```

**5c. Error controlado.** **Crea** `sequences/ErrorSequence.xml`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<sequence name="ErrorSequence" xmlns="http://ws.apache.org/ns/synapse">
    <log level="custom">
        <property name="evento" value="error-en-integracion"/>
        <property name="correlationId" expression="$ctx:correlationId"/>
        <property name="codigo" expression="$ctx:ERROR_CODE"/>
        <property name="detalle" expression="$ctx:ERROR_MESSAGE"/>
    </log>
    <payloadFactory media-type="json">
        <format>{"error":{"code":"INVENTORY_UNAVAILABLE","message":"Inventario no disponible o fuera de tiempo","correlationId":"$1"}}</format>
        <args>
            <arg evaluator="xml" expression="$ctx:correlationId"/>
        </args>
    </payloadFactory>
    <property name="HTTP_SC" value="503" scope="axis2"/>
    <property name="X-Correlation-ID" expression="$ctx:correlationId" scope="transport"/>
    <property name="messageType" value="application/json" scope="axis2"/>
    <property name="ContentType" value="application/json" scope="axis2"/>
    <respond/>
</sequence>
```

y en `api/InventarioAPI.xml` cambia la etiqueta `<resource ...>` para que incluya `faultSequence="ErrorSequence"`:
`<resource methods="GET" uri-template="/stock/{sku}" faultSequence="ErrorSequence">`

**Pruebas:**
```bash
curl -s -w ' [%{http_code}]\n' localhost:8290/inventario/stock/abc            # 400 (validación)
docker compose stop inventario
curl -s -w ' [%{http_code}]\n' -X POST localhost:8080/orders -d '{"sku":"MON-001","quantity":1}'   # 503 controlado
curl -s -o /dev/null -w 'catalogo: %{http_code}\n' localhost:8082/products   # 200: aislamiento
docker compose start inventario
# Respuesta lenta del heredado (MI corta a los 3 s):
curl -s -X POST localhost:8081/admin/config -d '{"delay_ms":5000}'
time curl -s -w ' [%{http_code}]\n' localhost:8290/inventario/stock/MON-001   # 503 en ~3 s
curl -s -X POST localhost:8081/admin/config -d '{"delay_ms":0}'
```

## Ejercicio final (4 min, en parejas)

Añade al JSON que devuelve MI un campo booleano `"available"` que sea `true` cuando `quantity > 0`.
*Pista:* es un `payloadFactory` más con un cuarto `arg`; una expresión XPath puede devolver un booleano. Comprueba con `TEC-002` (stock 0) y `MON-001`.
La solución se comenta en voz alta al terminar; el equipo ponente la tiene preparada.

## Cierre de la práctica

```bash
docker compose down        # conserva datos; con -v también borra los volúmenes
```

## Para el equipo ponente (no se proyecta)

- Ensayar todo el guion de principio a fin con `scripts/reset-esqueleto.sh` la víspera, con las imágenes ya construidas.
- Al llegar al minuto 60, si parte del grupo sigue bloqueada, aplica la solución con `bash scripts/aplicar-solucion.sh` y muestra en directo el fallo controlado de T5.
- **Solución del ejercicio final** (también en `mi/fragmentos/EJ_available.xml`): en la rama `<else>` de la tarea 3, sustituir el `payloadFactory` JSON por:

```xml
<payloadFactory media-type="json">
    <format>{"sku":"$1","quantity":$2,"warehouse":"$3","available":$4}</format>
    <args>
        <arg xmlns:inv="http://aos.unex.es/inventario" evaluator="xml" expression="//inv:sku/text()"/>
        <arg xmlns:inv="http://aos.unex.es/inventario" evaluator="xml" expression="//inv:quantity/text()"/>
        <arg xmlns:inv="http://aos.unex.es/inventario" evaluator="xml" expression="//inv:warehouse/text()"/>
        <arg xmlns:inv="http://aos.unex.es/inventario" evaluator="xml" expression="boolean(//inv:quantity/text() &gt; 0)"/>
    </args>
</payloadFactory>
```

  Resultado esperado con `TEC-002`: `{"sku":"TEC-002","quantity":0,"warehouse":"B2","available":false}`. **Probarla en el ensayo de la víspera** antes de proyectarla. Alternativa si no sale: un `filter` con dos ramas (`quantity > 0`) que construyan el JSON con `true` o `false` escrito a mano.

- Comprobar que el proyector muestra bien los comandos (fuente grande) y que el aula tiene Docker o que los compañeros lo han instalado antes.
