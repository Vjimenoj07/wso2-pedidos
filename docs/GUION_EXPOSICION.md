# Guion de la exposición (notas del orador)

La sesión está prevista para 75 minutos, incluida la práctica. Se reservan 10 minutos para preguntas y 5 de margen.

## Diapositiva 1 · Portada

Hoy se presenta un caso de integración con un inventario SOAP y dos servicios REST. El guion prevé 27 minutos de explicación, 38 de práctica y 10 para resultados y conclusiones. Los últimos 15 minutos quedan disponibles para preguntas e imprevistos.

[1 min]

## Diapositiva 2 · El problema: contratos distintos

Idea central: las aplicaciones nuevas se escriben con REST y JSON, pero las empresas siguen teniendo sistemas heredados que exponen SOAP y XML. Si cada servicio nuevo tiene que aprender SOAP, el acoplamiento se dispersa por todas partes. La pregunta de la sesión: ¿quién traduce, y a qué coste? Adelantad que la respuesta no es gratis: introducir un middleware aporta cosas y cuesta otras, y lo mediremos. [2 min]

## Diapositiva 3 · Plan de la sesión

Recordad abrir Docker antes de empezar. La práctica parte del esqueleto y está en GUION.md. Víctor presenta la arquitectura y guía la mediación. Javier coordina el arranque, las pruebas de fallo y la presentación de los resultados.

[2 min]

## Diapositiva 4 · SOAP: anatomía de un mensaje

El ejemplo es el sobre que se envía en T1. El Envelope contiene un Body y puede incluir un Header. Los dos espacios de nombres aparecen completos para que el ejemplo se pueda copiar. El Fault va en el Body de una respuesta de error.

[3 min]

## Diapositiva 5 · WSDL: el contrato formal

El WSDL es el contrato legible por máquina del servicio SOAP. Cuatro bloques: types, donde el esquema XSD define los datos; message y portType, que nombran las operaciones; binding, que dice cómo viajan por HTTP; y service, que da la dirección. Es más rígido que REST, pero permite generar clientes automáticamente. En la tarea T1 lo descargáis con curl desde el simulador. Pregunta para la audiencia: ¿qué tendría que saber un cliente REST para consumir esto sin MI? [3 min]

## Diapositiva 6 · SOAP frente a REST

La comparación se refiere al laboratorio. Inventario usa SOAP 1.1 sobre HTTP POST y publica un WSDL 1.1. Pedidos y Catálogo usan rutas HTTP y JSON. El WSDL describe la operación y el formato de los mensajes de Inventario.

[2 min]

## Diapositiva 7 · ESB y microservicios: una tensión

El ESB clásico centraliza la integración y, con el tiempo, también lógica de negocio: se convierte en un punto único de fallo y de despliegue. Los microservicios defienden lo contrario: despliegue independiente, datos propios y, según Lewis y Fowler, extremos inteligentes y tuberías tontas. Nuestra decisión de diseño: usar MI solo para adaptar interfaces en una integración concreta, y dejar las reglas de negocio en los servicios. Este es el criterio que evaluaremos al final: cuánta autonomía cuesta la mediación. [3 min]

## Diapositiva 8 · WSO2 Micro Integrator 4.6.0

WSO2 Integrator: MI, antes Micro Integrator, es un runtime de integración de código abierto, basado en configuración XML, con herramientas para Visual Studio Code. Sirve para exponer APIs, enrutar, transformar y componer servicios, y conectar sistemas con distintos protocolos. Admite tanto un ESB centralizado como integraciones distribuidas. Usamos la versión 4.6.0, que requiere JDK 21 o 25. Como la imagen oficial de Docker Hub no publica la 4.6.0, construimos nuestra propia imagen a partir del ZIP oficial. [2 min]

## Diapositiva 9 · Piezas de MI

Cuatro conceptos bastan para seguir la práctica. API: la interfaz REST que MI expone, con recursos y plantillas de URI. Sequence: una lista reutilizable de pasos. Endpoint: el destino al que MI llama, con su formato, tiempos y reglas de suspensión. Mediator: cada paso individual, como transformar, filtrar o registrar. Abajo, el flujo: la petición entra por la API, pasa por una secuencia de mediadores y sale por un endpoint. Todo esto son ficheros XML que MI despliega en caliente. [3 min]

## Diapositiva 10 · Mediadores que usaremos

payloadFactory construye el sobre SOAP y el JSON de respuesta. call invoca al endpoint. filter valida el SKU y distingue el Fault de producto inexistente de otros fallos SOAP. property configura el transporte y el estado HTTP. log registra el identificador de correlación y respond envía la respuesta.

[2 min]

## Diapositiva 11 · Arquitectura del caso

Este es el sistema que vamos a construir. El cliente habla con Pedidos. Pedidos consulta directamente a Catálogo, porque ambos hablan REST, y accede a Inventario a través de una instancia de MI dedicada. MI expone una API REST, convierte la petición a SOAP y transforma la respuesta XML en JSON. La decisión de aceptar o rechazar el pedido es de Pedidos: la consulta de existencias no reserva stock ni implica transacción distribuida. Cada servicio vive en su contenedor con su propio almacenamiento, sin tablas compartidas. [2 min]

## Diapositiva 12 · Alcance: qué entra y qué no

Delimitar el alcance es parte del trabajo. Dentro: contratos explícitos, el adaptador en MI, servicios mínimos, el despliegue con Docker Compose y los scripts de prueba reproducibles. Fuera: una tienda completa, pagos, reservas de stock, consistencia transaccional entre servicios, mensajería asíncrona y operación en producción; tampoco desplegamos Kubernetes, API Manager ni Identity Server. Así podemos concentrarnos en la integración y el aislamiento en un único equipo. [2 min]

## Diapositiva 13 · Práctica: seis tareas

T0 y T1 duran cuatro minutos cada una. Reservad nueve para T2, cinco para T3, cinco para T4, siete para T5 y cuatro para el ejercicio. El artefacto puede tardar hasta 30 segundos. Confirmad el cambio con curl. A los 60 minutos, aplicad la solución si el grupo sigue atascado y mostrad el fallo en directo.

[34 min]

## Diapositiva 14 · Ejercicio final

Ejercicio en parejas. Ampliad el JSON con available y comprobad un SKU con stock cero y otro con stock. La primera línea fija la dirección base y la segunda ejecuta la consulta con curl. Un cuarto argumento del payloadFactory puede evaluar el XPath booleano.

[4 min]

## Diapositiva 15 · Cómo lo evaluamos

Enseñad los dos estados durante la caída de Inventario, 503 en Pedidos y 200 en Catálogo. La consulta lenta pasó tres veces por el timeout de MI. El benchmark hizo 200 consultas por ruta en el mismo equipo. Mostrad las cifras como una medida del laboratorio. El uso de CPU y memoria es una muestra puntual según docker stats.

Fuente: tests/resultados/ensayo-final.txt

[3 min]

## Diapositiva 16 · Ventajas y costes de mediar

El patrón concentra la traducción, la validación y la trazabilidad en MI. El paso adicional eleva la latencia observada y añade una JVM que desplegar y vigilar. La actualización de la imagen de Inventario sigue siendo independiente.

Fuente: tests/resultados/ensayo-final.txt

[3 min]

## Diapositiva 17 · Conclusiones

Recordad cómo el flujo mantiene la decisión de compra en Pedidos y la traducción en MI. La memoria reúne los contratos, los resultados y las limitaciones. Abrid el turno de preguntas si queda tiempo.

[4 min]
