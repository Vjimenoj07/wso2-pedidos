#!/usr/bin/env bash
# Aplica la solucion completa (para el ponente o si alguien se atasca).
set -e
cd "$(dirname "$0")/.."
rm -f mi/synapse-configs/*/*.xml
cp -r mi/solucion/* mi/synapse-configs/
echo "Solucion aplicada. MI la desplegara en unos segundos."
