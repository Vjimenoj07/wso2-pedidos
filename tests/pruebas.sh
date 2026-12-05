#!/usr/bin/env bash
# Pruebas funcionales y de fallo. Requiere el entorno levantado con la SOLUCION aplicada
# (scripts/aplicar-solucion.sh). Deja la evidencia en tests/resultados/.
cd "$(dirname "$0")/.."
OUT=tests/resultados/pruebas-$(date +%Y%m%d-%H%M%S).txt
PED=http://localhost:8080; MI=http://localhost:8290/inventario
pass=0; fail=0
log(){ echo "$@" | tee -a "$OUT"; }
check(){ if [ "$2" = "$3" ]; then log "PASS | $1 | esperado=$2 obtenido=$3"; pass=$((pass+1)); else log "FAIL | $1 | esperado=$2 obtenido=$3"; fail=$((fail+1)); fi; }
BODY=$(mktemp)
trap 'rm -f -- "$BODY"' EXIT
code(){ curl -s --max-time 12 -o "$BODY" -w '%{http_code}' "$@"; }
esperar_inventario(){ for _ in $(seq 1 40); do curl -sf localhost:8081/health >/dev/null && break; sleep 1; done; sleep 2; }
order(){ code -X POST $PED/orders -H 'Content-Type: application/json' "$@"; }

log "# Pruebas $(date -Iseconds)"
log "## 1. Consulta valida"
check "pedido valido (MON-001 x1)" 201 "$(order -d '{"sku":"MON-001","quantity":1}')"; log "   cuerpo: $(cat "$BODY")"
check "pedido sin stock (TEC-002 x1)" 409 "$(order -d '{"sku":"TEC-002","quantity":1}')"
check "MI directo: JSON de existencias" 200 "$(code $MI/stock/MON-001)"; log "   cuerpo: $(cat "$BODY")"

log "## 2. Solicitud mal formada"
check "Pedidos: cuerpo invalido" 400 "$(order -d '{"sku":"x"}')"
check "MI directo: SKU invalido" 400 "$(code $MI/stock/abc)"; log "   cuerpo: $(cat "$BODY")"

log "## 3. Producto inexistente"
check "Pedidos: producto desconocido" 404 "$(order -d '{"sku":"ZZZ-999","quantity":1}')"
check "MI directo: SKU valido sin registro" 404 "$(code $MI/stock/ZZZ-999)"; log "   cuerpo: $(cat "$BODY")"

log "## 4. Inventario no disponible (aislamiento)"
docker compose stop inventario >/dev/null 2>&1
check "Pedidos con Inventario caido" 503 "$(order -d '{"sku":"MON-001","quantity":1}')"; log "   cuerpo: $(cat "$BODY")"
check "Catalogo sigue operativo" 200 "$(code localhost:8082/products)"
docker compose start inventario >/dev/null 2>&1; esperar_inventario

log "## 5. Respuesta fuera de tiempo (MI corta a los 3 s)"
curl -s -X POST localhost:8081/admin/config -d '{"delay_ms":5000}' >/dev/null
read -r c duracion <<< "$(curl -s --max-time 12 -o "$BODY" \
  -w '%{http_code} %{time_total}' "$MI/stock/MON-001")"
check "timeout -> 503 controlado por MI" 503 "$c"
log "   duracion: $duracion s (esperado ~3 s)"
curl -s -X POST localhost:8081/admin/config -d '{"delay_ms":0}' >/dev/null; sleep 2

log "## 6. Trazabilidad (X-Correlation-ID)"
ID="traza-$(date +%s)"
code -X POST $PED/orders -H "X-Correlation-ID: $ID" -d '{"sku":"RAT-003","quantity":1}' >/dev/null
sleep 1
for s in pedidos catalogo mi inventario; do
  n=$(docker compose logs "$s" 2>/dev/null | grep -c "$ID")
  [ "$n" -ge 1 ] && r=1 || r=0
  check "id $ID presente en logs de $s" 1 "$r"
done
log; log "RESUMEN: $pass OK, $fail fallos"; [ "$fail" -eq 0 ]
