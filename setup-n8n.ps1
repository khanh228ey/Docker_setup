$ErrorActionPreference = 'Stop'
Push-Location -LiteralPath $PSScriptRoot
try {
    if (-not (Test-Path -LiteralPath .env.n8n)) {
        $bytes = New-Object byte[] 32
        $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
        try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
        $token = [Convert]::ToBase64String($bytes)
        New-Item -ItemType File -Path .env.n8n -Value "N8N_RUNNERS_AUTH_TOKEN=$token" | Out-Null
    }
    if (-not (Select-String -LiteralPath .env.n8n -Pattern '^N8N_RUNNERS_AUTH_TOKEN=\S{32,}$' -Quiet)) {
        throw 'Missing or invalid N8N_RUNNERS_AUTH_TOKEN in .env.n8n'
    }

    docker compose up -d --wait --wait-timeout 180 n8n n8n-runners
    if ($LASTEXITCODE -ne 0) { throw 'Check docker compose logs n8n n8n-runners' }
    $port = (docker compose port n8n 5678).Split(':')[-1]
    Write-Host "n8n ready at http://localhost:$port"
} finally {
    Pop-Location
}
