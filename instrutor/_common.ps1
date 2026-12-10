function Info([string]$Msg)  { Write-Host ">> $Msg" -ForegroundColor Cyan }
function Aviso([string]$Msg) { Write-Host "!! $Msg" -ForegroundColor Yellow }
function Erro([string]$Msg)  { Write-Host "xx $Msg" -ForegroundColor Red; exit 1 }

# Executa um comando externo e lanca erro se ele falhar.
function Rodar([scriptblock]$Bloco) {
    $global:LASTEXITCODE = 0
    & $Bloco
    if ($LASTEXITCODE -ne 0) {
        throw "Falhou (codigo $LASTEXITCODE): $($Bloco.ToString().Trim())"
    }
}

# Le um .env simples (CHAVE=valor) e devolve um hashtable.
function Ler-DotEnv([string]$Caminho) {
    $vars = @{}
    foreach ($linha in Get-Content $Caminho) {
        $l = $linha.Trim()
        if (-not $l -or $l.StartsWith("#")) { continue }
        $i = $l.IndexOf("=")
        if ($i -lt 1) { continue }
        $vars[$l.Substring(0, $i).Trim()] = $l.Substring($i + 1).Trim().Trim('"')
    }
    return $vars
}

# Mostra os IPv4 desta maquina.
function Mostrar-IPs {
    if (Get-Command Get-NetIPAddress -ErrorAction SilentlyContinue) {
        Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Where-Object { $_.IPAddress -notmatch '^(127\.|169\.254\.)' -and
                           $_.InterfaceAlias -notmatch 'vEthernet|WSL|Docker|Loopback' } |
            ForEach-Object { Write-Host ("   {0}: {1}" -f $_.InterfaceAlias, $_.IPAddress) }
    } else {
        [System.Net.Dns]::GetHostAddresses([System.Net.Dns]::GetHostName()) |
            Where-Object { $_.AddressFamily -eq 'InterNetwork' -and -not $_.ToString().StartsWith('127.') } |
            ForEach-Object { Write-Host "   $_" }
    }
}
