# Para o MinIO. Com -Limpar, apaga tambem o volume (todo o conteudo do bucket).
# Uso: powershell -ExecutionPolicy Bypass -File .\instrutor\derrubar_minio.ps1 [-Limpar]
param([switch]$Limpar)
. (Join-Path $PSScriptRoot "_common.ps1")
Set-Location $PSScriptRoot
if ($Limpar) {
    Aviso "Removendo containers e volume: o conteudo do bucket sera apagado."
    docker compose down -v
} else {
    docker compose down
    Info "MinIO parado. Os dados continuam no volume (use -Limpar para apagar)."
}
