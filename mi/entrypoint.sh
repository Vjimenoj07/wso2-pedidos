#!/bin/bash
# Copia los artefactos de /deploy (volumen del repositorio) al directorio de despliegue de MI
# cada 2 s. Asi los cambios hechos en el equipo anfitrion se despliegan en caliente
# sin depender de eventos del sistema de ficheros (que fallan en Docker Desktop).
SRC=/deploy
DST=${MI_HOME}/repository/deployment/server/synapse-configs/default

MANAGED=$MI_HOME/.lab-artifacts

sync_artifacts() {
  for d in api endpoints sequences; do
    mkdir -p "$DST/$d" "$MANAGED/$d"
    for marker in "$MANAGED/$d"/*.xml; do
      [ -e "$marker" ] || continue
      artifact=$(basename "$marker")
      if [ ! -e "$SRC/$d/$artifact" ]; then
        rm -f -- "$DST/$d/$artifact" "$marker"
        echo "[sync] retirado $d/$artifact"
      fi
    done
    for f in "$SRC/$d"/*.xml; do
      [ -e "$f" ] || continue
      artifact=$(basename "$f")
      if ! cmp -s "$f" "$DST/$d/$artifact"; then
        if cp "$f" "$DST/$d/$artifact.tmp" && mv -f "$DST/$d/$artifact.tmp" "$DST/$d/$artifact"; then
          touch "$MANAGED/$d/$artifact"
          echo "[sync] desplegado $d/$artifact"
        fi
      fi
    done
  done
}

sync_artifacts
( while true; do sleep 2; sync_artifacts; done ) &
exec "${MI_HOME}/bin/micro-integrator.sh"
