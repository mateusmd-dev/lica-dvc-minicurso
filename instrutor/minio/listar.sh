#!/bin/sh

set -eu
mc alias set minicurso "${MINIO_URL:-http://minio:9000}" "$MINIO_ROOT_USER" "$MINIO_ROOT_PASSWORD" >/dev/null

echo "== Conteúdo de $BUCKET =="
mc ls --recursive "minicurso/$BUCKET" || true
echo
total=$(mc ls --recursive "minicurso/$BUCKET/dvcstore" 2>/dev/null | wc -l | tr -d ' ')
echo "Objetos no remote DVC (dvcstore/): $total"
