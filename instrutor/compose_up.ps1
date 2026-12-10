# Sobe o MinIO do minicurso e faz a configuracao inicial
# (bucket, dataset publico e usuario dos alunos). Idempotente.
# Uso: powershell -ExecutionPolicy Bypass -File .\instrutor\subir_minio.ps1
. (Join-Path $PSScriptRoot "_common.ps1")
Set-Location $PSScriptRoot

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { Erro "Docker nao encontrado." }
docker compose version *> $null
if ($LASTEXITCODE -ne 0) { Erro "Docker Compose v2 nao encontrado (comando 'docker compose')." }
docker info *> $null
if ($LASTEXITCODE -ne 0) { Erro "O Docker nao esta rodando (abra o Docker Desktop)." }

if (-not (Test-Path ".env")) {
    Copy-Item ".env.example" ".env"
    Aviso "Criei instrutor\.env a partir do .env.example - revise as senhas."
}
$cfg = Ler-DotEnv ".env"
$Imagem = $cfg["MINIO_IMAGE"]
if (-not $Imagem) { Erro "MINIO_IMAGE nao definido em instrutor\.env" }

if (-not (Get-ChildItem -Path "dados" -Filter "*.csv" -ErrorAction SilentlyContinue)) {
    Aviso "Nenhum CSV em instrutor\dados\ - baixe o Titanic do Kaggle (veja o README)."
    Aviso "Vou seguir, mas os alunos nao conseguirao baixar o dataset do MinIO."
}

docker image inspect $Imagem *> $null
if ($LASTEXITCODE -eq 0) {
    Info "Imagem $Imagem ja existe."
} elseif ($Imagem -like "minicurso/*") {
    $Ref = $Imagem.Split(":")[-1]
    Info "Compilando $Imagem a partir do codigo-fonte oficial do MinIO."
    Info "Na primeira vez isso leva de 5 a 15 minutos..."
    docker build -t $Imagem --build-arg "MINIO_REF=$Ref" minio
    if ($LASTEXITCODE -ne 0) { Erro "Falha ao compilar a imagem." }
} else {
    Info "Baixando $Imagem ..."
    docker pull $Imagem
    if ($LASTEXITCODE -ne 0) { Erro "Falha ao baixar $Imagem." }
}

Info "Subindo o MinIO..."
docker compose up -d --wait minio
if ($LASTEXITCODE -ne 0) { Erro "O MinIO nao ficou saudavel. Veja: docker compose logs minio" }

Info "Configurando bucket, dataset e usuario dos alunos..."
docker compose run --rm -T setup
if ($LASTEXITCODE -ne 0) { Erro "Falha na configuracao inicial (veja as mensagens acima)." }

Write-Host ""
Info "Enderecos IPv4 desta maquina (use o da rede da sala):"
Mostrar-IPs

Write-Host ""
Write-Host "================  Para o slide / quadro  ================"
Write-Host "  Endpoint do MinIO : http://10.0.0.136:9000"
Write-Host ("  Bucket            : " + $cfg["BUCKET"])
Write-Host ("  Usuario           : " + $cfg["ALUNO_USER"])
Write-Host ("  Senha             : " + $cfg["ALUNO_PASSWORD"])
Write-Host "  Console (opcional): http://10.0.0.136:9001"
Write-Host "========================================================="
Write-Host ("Seu console de administrador: http://localhost:9001 (usuario " + $cfg["MINIO_ROOT_USER"] + ")")
