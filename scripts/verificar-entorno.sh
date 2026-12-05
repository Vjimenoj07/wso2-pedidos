#!/usr/bin/env bash
# Comprueba, ANTES de construir, que el equipo cumple los requisitos (ver docs/INSTALACION_Y_DEPENDENCIAS.md).
# Uso: bash scripts/verificar-entorno.sh      (en Windows: desde Git Bash o WSL2)
fallos=0; avisos=0
ok(){ echo "  [OK]    $*"; }
ko(){ echo "  [FALLO] $*"; fallos=$((fallos+1)); }
av(){ echo "  [AVISO] $*"; avisos=$((avisos+1)); }

echo "== Herramientas =="
[ -n "$BASH_VERSION" ] && ok "bash $BASH_VERSION" || ko "se necesita bash"
command -v curl >/dev/null 2>&1 && ok "curl $(curl --version | head -1 | cut -d' ' -f2)" || ko "curl no encontrado"
command -v docker >/dev/null 2>&1 && ok "$(docker --version)" || ko "docker no encontrado (instala Docker Desktop o Docker Engine)"
if command -v docker >/dev/null 2>&1; then
  docker compose version >/dev/null 2>&1 && ok "$(docker compose version)" || ko "falta el plugin 'docker compose' v2 (el comando antiguo 'docker-compose' no vale)"
  if docker info >/dev/null 2>&1; then
    ok "el demonio de Docker responde"
    mem=$(docker info --format '{{.MemTotal}}' 2>/dev/null)
    if [ -n "$mem" ] && [ "$mem" -gt 0 ] 2>/dev/null; then
      gb=$(( mem / 1024 / 1024 / 1024 ))
      [ "$mem" -ge 4000000000 ] && ok "memoria disponible para Docker: ~${gb} GB" || av "Docker solo dispone de ~${gb} GB; MI necesita >= 4 GB (Docker Desktop > Settings > Resources)"
    fi
  else
    ko "el demonio de Docker no responde (arranca Docker Desktop o 'sudo systemctl start docker')"
  fi
fi

echo "== Puertos libres (8080 Pedidos, 8081 Inventario, 8082 Catalogo, 8290 MI) =="
for p in 8080 8081 8082 8290; do
  if (exec 3<>/dev/tcp/127.0.0.1/$p) 2>/dev/null; then
    ko "el puerto $p ya esta en uso (cierra ese programa o cambia el puerto en docker-compose.yml)"
  else ok "puerto $p libre"; fi
done

echo "== Ficheros del repositorio =="
for f in docker-compose.yml mi/Dockerfile mi/entrypoint.sh contratos/inventario.wsdl; do
  [ -f "$f" ] && ok "$f" || ko "falta $f (ejecuta el script desde la carpeta wso2-pedidos)"
done
if [ -f mi/entrypoint.sh ] && grep -q $'\r' mi/entrypoint.sh; then
  ko "mi/entrypoint.sh tiene saltos de linea de Windows (CRLF): el contenedor 'mi' fallara. Ejecuta: sed -i 's/\\r$//' mi/entrypoint.sh (o 'dos2unix')"
fi

echo
[ $fallos -eq 0 ] && echo "Resultado: listo para 'docker compose build' ($avisos avisos)." || { echo "Resultado: $fallos fallos, $avisos avisos. Corrige los [FALLO] antes de continuar."; exit 1; }
