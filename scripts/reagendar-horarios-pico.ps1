<#
.SYNOPSIS
    Reagenda todos os videos e Shorts atualmente agendados no YouTube para os horarios mais movimentados
    de cada dia da semana (2 por dia, sem nenhum post de manha cedo), sincronizando agenda-publicacoes.json e shorts-fila.json.
#>
$ErrorActionPreference = "Stop"
$RepoRoot   = Split-Path -Parent $PSScriptRoot
$VaultPath  = Join-Path $RepoRoot ".secrets\youtube-vault.dpapi.xml"
$AgendaPath = Join-Path $RepoRoot "agenda-publicacoes.json"
$FilaPath   = Join-Path $RepoRoot "shorts-fila.json"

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

$Plan = @(
    # Video Longo agendado hoje (Domingo -> pico 18:30)
    @{ id = "g2ZQFpviWWI"; publishAt = "2026-12-06T18:30:00-03:00"; kind = "LONG";  label = "Independiente 6 x 1 Racing" },

    # 16 Shorts agendados (exatamente 2 por dia nos horarios de pico por dia da semana)
    @{ id = "L8yVivS7dfI"; publishAt = "2026-12-06T15:00:00-03:00"; kind = "SHORT"; label = "Short #17 - Sieke (Germany x UAE)" },
    @{ id = "aZ1upzTr8zs"; publishAt = "2026-12-06T20:30:00-03:00"; kind = "SHORT"; label = "Short #18 - Frohlich (Alemanha x Estonia)" },

    @{ id = "H9JzrECoCsM"; publishAt = "2026-12-07T13:00:00-03:00"; kind = "SHORT"; label = "Short #19 - Serrano (Alemanha x Panama)" },
    @{ id = "gbH5fpAs6ZA"; publishAt = "2026-12-07T20:30:00-03:00"; kind = "SHORT"; label = "Short #20 - 10 Gols (Germany x Antarctica)" },

    @{ id = "PvZl5H_B01g"; publishAt = "2026-12-08T13:00:00-03:00"; kind = "SHORT"; label = "Short #21 - Ortega x Taffarel (Brasil 97 x America B)" },
    @{ id = "6cF_xMdgVBk"; publishAt = "2026-12-08T20:30:00-03:00"; kind = "SHORT"; label = "Short #22 - Ronaldo Empate (Brasil 97 x America B)" },

    @{ id = "dBs7U5o6G0E"; publishAt = "2026-12-09T13:00:00-03:00"; kind = "SHORT"; label = "Short #23 - Ronaldo Virada (Brasil 97 x America B)" },
    @{ id = "MNb-dW6DN60"; publishAt = "2026-12-09T20:30:00-03:00"; kind = "SHORT"; label = "Short #24 - Poker Usuriaga (Independiente x Racing)" },

    @{ id = "h6TDkTK1gDg"; publishAt = "2026-12-10T13:00:00-03:00"; kind = "SHORT"; label = "Short #25 - Romario Virada (Rosario x Flamengo)" },
    @{ id = "JT97knwFRVc"; publishAt = "2026-12-10T20:30:00-03:00"; kind = "SHORT"; label = "Short #26 - Nilmar Empate (Sport x Inter)" },

    @{ id = "uade6IKrLZs"; publishAt = "2026-12-11T15:00:00-03:00"; kind = "SHORT"; label = "Short #27 - Romario Abre Placar (Rosario x Flamengo)" },
    @{ id = "U-vH3a715X4"; publishAt = "2026-12-11T21:00:00-03:00"; kind = "SHORT"; label = "Short #28 - Hat-Trick Usuriaga (Independiente x Racing)" },

    @{ id = "wqKaw9jStx0"; publishAt = "2026-12-12T14:00:00-03:00"; kind = "SHORT"; label = "Short #29 - Gil Virada (Sport x Inter)" },
    @{ id = "eIc75JdN0fY"; publishAt = "2026-12-12T20:00:00-03:00"; kind = "SHORT"; label = "Short #30 - Alex 3x1 (Sport x Inter)" },

    @{ id = "FWgLT_0yGcI"; publishAt = "2026-12-13T15:00:00-03:00"; kind = "SHORT"; label = "Short #31 - Rodrigo 13s (Rosario x Flamengo)" },
    @{ id = "Ph3HXhEKrlM"; publishAt = "2026-12-13T20:30:00-03:00"; kind = "SHORT"; label = "Short #32 - Guerrero 6x1 (Independiente x Racing)" }
)

$AgendaRaw = Get-Content $AgendaPath -Raw -Encoding UTF8 | ConvertFrom-Json
$Agenda    = if ($AgendaRaw -is [System.Array]) { $AgendaRaw } else { @($AgendaRaw) }
$FilaRaw   = Get-Content $FilaPath   -Raw -Encoding UTF8 | ConvertFrom-Json
$Fila      = if ($FilaRaw -is [System.Array]) { $FilaRaw } else { @($FilaRaw) }

$OkCount = 0
foreach ($p in $Plan) {
    $BodyObj = @{
        id     = $p.id
        status = @{
            privacyStatus           = "private"
            publishAt               = $p.publishAt
            selfDeclaredMadeForKids = $false
        }
    }
    $TmpIn  = Join-Path $RepoRoot ".secrets\temp-resched-in.json"
    $TmpOut = Join-Path $RepoRoot ".secrets\temp-resched-out.json"
    [System.IO.File]::WriteAllText($TmpIn, ($BodyObj | ConvertTo-Json -Depth 5 -Compress), (New-Object System.Text.UTF8Encoding($false)))

    & curl.exe -s -S -X PUT "https://www.googleapis.com/youtube/v3/videos?part=status" `
        -H "Authorization: Bearer $Token" `
        -H "Content-Type: application/json; charset=UTF-8" `
        --data-binary "@$TmpIn" `
        -o $TmpOut

    $Raw = Get-Content $TmpOut -Raw -ErrorAction SilentlyContinue
    Remove-Item $TmpIn, $TmpOut -Force -ErrorAction SilentlyContinue

    if ($Raw -and $Raw -notmatch '"error"') {
        $OkCount++
        Write-Host "[OK] $($p.kind.PadRight(5)) $($p.id) -> $($p.publishAt) | $($p.label)" -ForegroundColor Green

        foreach ($a in $Agenda) {
            if ($a.videoId -eq $p.id) {
                $a.publishAt = $p.publishAt
                $a.status    = "scheduled ($($p.publishAt))"
            }
        }
        foreach ($f in $Fila) {
            if ($f.youtubeId -eq $p.id) {
                $f.publishAt = $p.publishAt
                $f.status    = "scheduled"
            }
        }
    } else {
        Write-Warning "[ERRO] $($p.id): $Raw"
    }
}

[System.IO.File]::WriteAllText($AgendaPath, ($Agenda | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
[System.IO.File]::WriteAllText($FilaPath,   ($Fila   | ConvertTo-Json -Depth 6), (New-Object System.Text.UTF8Encoding($false)))
Write-Host "Reagendamento concluido com sucesso: $OkCount / $($Plan.Count)" -ForegroundColor Cyan
