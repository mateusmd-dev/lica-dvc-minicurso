# Ensaio geral: executa o roteiro inteiro do aluno numa pasta temporaria,
# contra o MinIO desta maquina, usando o usuario dos alunos.
# Uso: powershell -ExecutionPolicy Bypass -File .\instrutor\testar_fluxo.ps1 [-HostMinio localhost]
param([string]$HostMinio = "localhost")

. (Join-Path $PSScriptRoot "_common.ps1")
$Raiz = Split-Path -Parent $PSScriptRoot
$ArqEnv = Join-Path $PSScriptRoot ".env"
if (-not (Test-Path $ArqEnv)) { Erro "Rode antes: .\instrutor\compose_up.ps1" }
$cfg = Ler-DotEnv $ArqEnv
$Bucket = $cfg["BUCKET"]
$Usuario = $cfg["ALUNO_USER"]
$Senha = $cfg["ALUNO_PASSWORD"]

$VenvScripts = Join-Path $Raiz ".venv\Scripts"
if (Test-Path $VenvScripts) { $env:PATH = "$VenvScripts;$env:PATH" }
if (-not (Get-Command dvc -ErrorAction SilentlyContinue)) {
    Erro "dvc nao encontrado. Rode antes: .\scripts\alunos\preparar_ambiente.ps1"
}

$Tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("dvc-ensaio-" + [guid]::NewGuid().ToString("N").Substring(0, 8))
$Repo = Join-Path $Tmp "pratica"
$Colega = Join-Path $Tmp "colega"
$Semente = 4242
$Endpoint = "http://${HostMinio}:9000"
$Falhou = $false

function Passo([string]$Msg) { Write-Host ""; Write-Host "==> $Msg" -ForegroundColor Cyan }

New-Item -ItemType Directory -Path $Repo -Force | Out-Null
Copy-Item -Recurse -Path (Join-Path $Raiz "scripts"), (Join-Path $Raiz "src"), (Join-Path $Raiz "requirements.txt") -Destination $Repo

Push-Location $Repo
try {
    Passo "Preparando repositorio de teste em $Repo"
    Rodar { git init -q }
    Rodar { git config user.name "Ensaio DVC" }
    Rodar { git config user.email "ensaio@example.com" }
    Rodar { git add . }
    Rodar { git commit -qm "Estrutura inicial" }

    Passo "Parte 1 - dvc init"
    Rodar { dvc init -q }
    Rodar { git add .dvc .dvcignore }
    Rodar { git commit -qm "Inicializa o DVC" }

    Passo "Parte 2 - dvc remote add"
    Rodar { dvc remote add -d minio "s3://$Bucket/dvcstore" }
    Rodar { dvc remote modify minio endpointurl $Endpoint }
    Rodar { dvc remote modify --local minio access_key_id $Usuario }
    Rodar { dvc remote modify --local minio secret_access_key $Senha }
    Rodar { git add .dvc/config }
    Rodar { git commit -qm "Configura o remote MinIO" }

    Passo "Parte 3 - dvc add"
    Rodar { python scripts/baixar_dados.py --host $HostMinio --bucket $Bucket }
    Rodar { dvc add data/raw/titanic.csv }
    Rodar { git add data/raw/titanic.csv.dvc data/raw/.gitignore }
    Rodar { git commit -qm "Versiona o dataset bruto" }

    Passo "Parte 4 - dvc push"
    Rodar { dvc status --cloud }
    Rodar { dvc push }

    Passo "Parte 5 - dvc status / dvc diff"
    Rodar { python src/preparar_dados.py --semente $Semente }
    Rodar { dvc add data/processed/titanic_tratado.csv }
    Rodar { git add data/processed }
    Rodar { git commit -qm "Dados tratados v1" }
    Rodar { dvc diff HEAD~1 }
    Rodar { dvc push }
    Rodar { python src/preparar_dados.py --semente $Semente --com-features }
    Rodar { dvc status }
    Rodar { dvc diff }
    Rodar { dvc add data/processed/titanic_tratado.csv }
    Rodar { git add data/processed }
    Rodar { git commit -qm "Dados tratados v2" }
    Rodar { dvc status --cloud }
    Rodar { dvc push }

    Passo "Parte 6 - dvc pull num clone (colega)"
    Rodar { git clone -q $Repo $Colega }
    Set-Location $Colega
    Rodar { dvc remote modify --local minio access_key_id $Usuario }
    Rodar { dvc remote modify --local minio secret_access_key $Senha }
    Rodar { dvc pull }
    foreach ($arq in @("data/raw/titanic.csv", "data/processed/titanic_tratado.csv")) {
        $a = (Get-FileHash (Join-Path $Repo $arq)).Hash
        $b = (Get-FileHash (Join-Path $Colega $arq)).Hash
        if ($a -ne $b) { throw "Arquivo diferente apos o pull: $arq" }
    }

    Passo "Bonus - voltar para a v1"
    Rodar { git checkout -q HEAD~1 }
    Rodar { dvc pull }
    Get-Content data/processed/titanic_tratado.csv -TotalCount 1
    Rodar { git checkout -q - }
    Rodar { dvc checkout }

    Write-Host ""
    Write-Host "ENSAIO OK - o roteiro dos alunos funciona de ponta a ponta." -ForegroundColor Green
}
catch {
    Write-Host "xx $_" -ForegroundColor Red
    $Falhou = $true
}
finally {
    Pop-Location
    Remove-Item -Recurse -Force $Tmp -ErrorAction SilentlyContinue
}
if ($Falhou) { exit 1 }
