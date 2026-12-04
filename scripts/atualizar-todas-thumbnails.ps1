<#
.SYNOPSIS
    Substitui as thumbnails dos videos ja publicados no YouTube pelas novas thumbnails 100% originais in-game
    (frame real do jogo com jogadores + placar, gerado por scripts/smart_thumb.py).
#>
$ErrorActionPreference = "Stop"
$RepoRoot  = Split-Path -Parent $PSScriptRoot
$VaultPath = Join-Path $RepoRoot ".secrets\youtube-vault.dpapi.xml"
$ThumbsDir = Join-Path $RepoRoot "identidade-visual\03-thumbnails-templates\gameplay-originais"

function ConvertFrom-SecureToPlain([System.Security.SecureString]$Secure) {
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secure)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
}

$Vault = Import-Clixml -Path $VaultPath
$Token = (Invoke-RestMethod -Method Post -Uri "https://oauth2.googleapis.com/token" -Body @{
    client_id     = $Vault.ClientId
    client_secret = (ConvertFrom-SecureToPlain $Vault.ClientSecret)
    refresh_token = (ConvertFrom-SecureToPlain $Vault.RefreshToken)
    grant_type    = "refresh_token"
}).access_token

$Map = @(
    @{ id = "0uaHinUTsK0"; thumb = "thumb-germany-7x3-antarctica.png";     label = "Germany 7 x 3 Antarctica" },
    @{ id = "jXc-dNZ2_OQ"; thumb = "thumb-alemanha-5x2-panama.png";        label = "Alemanha 5 x 2 Panama" },
    @{ id = "cesLFeWOD9k"; thumb = "thumb-germany-2x0-uae.png";            label = "Germany 2 x 0 UAE" },
    @{ id = "E6OKcbK2-gY"; thumb = "thumb-barcelona-2x1-internacional.png";label = "Barcelona 2 x 1 Internacional" },
    @{ id = "XC-jg8_A_kM"; thumb = "thumb-gremio-0x2-internacional.png";   label = "Gremio 0 x 2 Internacional" },
    @{ id = "senhRrNHFMs"; thumb = "thumb-river-2x1-bayern.png";           label = "River Plate 2 x 1 Bayern" },
    @{ id = "WtDjngmKk1U"; thumb = "thumb-alemanha-2x0-estonia.png";       label = "Alemanha 2 x 0 Estonia" },
    @{ id = "qL4bPIfiQew"; thumb = "thumb-germany-2x0-uruguay.png";        label = "Germany 2 x 0 Uruguay" }
)

$Updated = 0
foreach ($m in $Map) {
    $ThumbPath = Join-Path $ThumbsDir $m.thumb
    if (-not (Test-Path -LiteralPath $ThumbPath)) {
        Write-Warning "Thumbnail nao encontrada: $ThumbPath"
        continue
    }
    Write-Host "Atualizando thumbnail de $($m.label) ($($m.id))..." -ForegroundColor Cyan
    $ResFile = Join-Path $RepoRoot ".secrets\temp-thumb-batch.json"
    & curl.exe -s -S -X POST "https://www.googleapis.com/upload/youtube/v3/thumbnails/set?videoId=$($m.id)&uploadType=media" `
        -H "Authorization: Bearer $Token" `
        -H "Content-Type: image/png" `
        --data-binary "@$ThumbPath" `
        -o $ResFile
    $Raw = Get-Content $ResFile -Raw -ErrorAction SilentlyContinue
    Remove-Item $ResFile -Force -ErrorAction SilentlyContinue
    if ($Raw -match '"error"') {
        Write-Warning "Erro em $($m.id): $Raw"
    } else {
        $Updated++
        Write-Host "  [OK] Thumbnail atualizada: https://youtu.be/$($m.id)" -ForegroundColor Green
    }
}
Write-Host "Concluido! Total de thumbnails atualizadas no YouTube: $Updated / $($Map.Count)" -ForegroundColor Yellow
