#!/usr/bin/env bash
# Deja MI en el estado inicial de la sesion (esqueleto con TAREAS).
set -e
cd "$(dirname "$0")/.."
rm -f mi/synapse-configs/*/*.xml
cp -r mi/esqueleto/* mi/synapse-configs/
echo "Esqueleto aplicado. MI lo desplegara en unos segundos."
