#!/usr/bin/env bash
# Latencia (mediana, p95), errores y consumo: consulta directa al simulador vs. via MI.
# Uso: tests/bench.sh [N=200]. Mismo equipo, mismos datos, misma carga (peticiones secuenciales).
set -o pipefail
cd "$(dirname "$0")/.." || exit 1
N=${1:-200}
if ! [[ "$N" =~ ^[1-9][0-9]*$ ]]; then
  echo "Uso: bash tests/bench.sh [numero positivo de peticiones]" >&2
  exit 2
fi
OUT=tests/resultados/bench-$(date +%Y%m%d-%H%M%S).txt
SOAP="-X POST 127.0.0.1:8081/inventory -H Content-Type:text/xml -d @tests/soap-request.xml"
VIA_MI="127.0.0.1:8290/inventario/stock/MON-001"

run(){ # nombre, args de curl...
  name=$1; shift; f=$(mktemp); err=0
  for _ in $(seq 1 20); do curl -s --max-time 10 -o /dev/null "$@"; done            # calentamiento
  for _ in $(seq 1 "$N"); do
    o=$(curl -s --max-time 10 -o /dev/null -w '%{http_code} %{time_total}' "$@")
    [ "${o% *}" = 200 ] || err=$((err+1)); echo "${o#* }" >> "$f"
  done
  sort -n "$f" | awk -v name="$name" -v e="$err" '{a[NR]=$1} END{
    printf "%-22s n=%d  mediana=%.1f ms  p95=%.1f ms  errores=%d\n", name, NR, (a[int((NR+1)/2)]+a[int(NR/2)+1])*500, a[int(NR*0.95+0.999)]*1000, e}'
  rm -f "$f"
  [ "$err" -eq 0 ]
}
stats(){ docker stats --no-stream --format '  {{.Name}}: CPU {{.CPUPerc}}  MEM {{.MemUsage}}' wso2-pedidos-mi-1 wso2-pedidos-inventario-1; }

{
  echo "# Benchmark $(date -Iseconds)  (N=$N, secuencial, $(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo "?") CPUs)"
  fallo=0
  echo "## En reposo"; stats || fallo=1
  echo "## Latencia"
  run "directo-SOAP" $SOAP || fallo=1
  run "via-MI (REST->SOAP)" "$VIA_MI" || fallo=1
  echo "## Consumo durante carga directa"
  ( for _ in $(seq 1 300); do curl -s --max-time 10 -o /dev/null $SOAP; done ) &
  carga=$!; sleep 1; stats || fallo=1; wait "$carga" || fallo=1
  echo "## Consumo durante carga via MI"
  ( for _ in $(seq 1 300); do curl -s --max-time 10 -o /dev/null "$VIA_MI"; done ) &
  carga=$!; sleep 1; stats || fallo=1; wait "$carga" || fallo=1
  exit "$fallo"
} | tee "$OUT"
