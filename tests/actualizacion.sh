#!/usr/bin/env bash
# Sustituye Inventario v1 por v2 manteniendo el contrato y los otros servicios.
set -euo pipefail
cd "$(dirname "$0")/.."

started(){
  local id
  id=$(docker compose ps -q "$1")
  docker inspect -f '{{.State.StartedAt}}' "$id"
}

version_inventario(){
  curl -fsS --max-time 8 -D - -o /dev/null http://127.0.0.1:8081/inventory \
    -H 'Content-Type: text/xml' -H 'SOAPAction: "urn:GetStock"' \
    --data-binary @tests/soap-request.xml \
    | awk 'tolower($1) == "x-inventario-version:" { sub(/\r$/, "", $2); print $2 }'
}

version=$(version_inventario)
echo "Version actual de Inventario: $version"
if [ "$version" != 1 ]; then
  echo "FALLO  La prueba requiere empezar con Inventario v1."
  exit 1
fi

servicios=(pedidos catalogo mi)
antes=()
for servicio in "${servicios[@]}"; do
  antes+=("$(started "$servicio")")
done

if ! docker image inspect aos/inventario:2 >/dev/null 2>&1; then
  INVENTARIO_VERSION=2 docker compose build inventario
fi
INVENTARIO_VERSION=2 docker compose up -d --no-deps --no-build --pull never \
  --wait --wait-timeout 60 inventario

version=$(version_inventario)
echo "Version nueva de Inventario: $version"
c=$(curl -sS --max-time 10 -o /dev/null -w '%{http_code}' http://127.0.0.1:8080/orders \
  -H 'Content-Type: application/json' --data '{"sku":"MON-001","quantity":1}')
echo "Pedido tras la actualizacion: HTTP $c (esperado 201)"

fallos=0
for i in "${!servicios[@]}"; do
  servicio=${servicios[i]}
  if [ "${antes[i]}" = "$(started "$servicio")" ]; then
    echo "OK  $servicio no se reinicio"
  else
    echo "FALLO  $servicio se reinicio"
    fallos=1
  fi
done
[ "$version" = 2 ] && [ "$c" = 201 ] && [ "$fallos" = 0 ]
