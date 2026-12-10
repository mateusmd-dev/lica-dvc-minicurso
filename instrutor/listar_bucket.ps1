# Mostra o conteudo do bucket da turma (use na Parte 4 para mostrar a deduplicacao).
Set-Location $PSScriptRoot
docker compose run --rm -T --entrypoint /bin/sh setup /setup/listar.sh
