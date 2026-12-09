<#
.SYNOPSIS
    Gerador e Publicador em Lote de YouTube Shorts (9:16 1080x1920 60fps Pixel-Perfect) - Canal Skimboll2001
    - PROIBIDO referenciar "Nintendo", "Super Nintendo", "SNES", "Super Famicom" ou "Konami"
    - Renderiza moldura oficial Skimboll2001 (#D21D1D e #F4E600) com gameplay 16-bit nitido no centro
    - Publica/agenda automaticamente na fila (shorts-fila.json), salvando progresso e tratando cota diaria da API
#>

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("RenderizarFila", "PublicarFila", "StatusFila")]
    [string]$Acao,

    [int]$LimiteEnvios = 20,
    [int]$ApenasId = 0
)

$ErrorActionPreference = "Stop"
$RepoRoot   = Split-Path -Parent $PSScriptRoot
$FilaPath   = Join-Path $RepoRoot "shorts-fila.json"
$AgendaPath = Join-Path $RepoRoot "agenda-publicacoes.json"
$PendingCommentsPath = Join-Path $RepoRoot "comentarios-pendentes.json"
$ShortsDir  = Join-Path $RepoRoot "videos\shorts"
$OverlayDir = Join-Path $RepoRoot ".secrets\shorts-overlays"
$VaultPath  = Join-Path $RepoRoot ".secrets\youtube-vault.dpapi.xml"

$RomDownloadLinks = @{
    "FutebolBrasileiro2007" = "https://www.mediafire.com/file/9m5owdmf27ab75m/ISSD-Futbol+Brasileiro+2007.smc/file"
    "FutebolBrasileiro2008" = "https://www.mediafire.com/file/5lmd0pvki85r2c3/ISSD-Futbol+Brasileiro+2008.smc/file"
    "FutebolBrasileiro2011" = "https://www.mediafire.com/file/7cqy178r9zq3lxj/ISSD-Futbol+Brasileiro+2011.smc/file"
    "FutebolBrasileiro2015" = "https://www.mediafire.com/file/3xhpteji4oqk50o/ISSD-Futbol+Brasileiro+2015.smc/file"
    "Brasileirao2023"       = "https://www.mediafire.com/file/l9ai0m568uufzwa/International+Superstar+Soccer+Deluxe++Brasileirão+2023.smc/file"
    "FutbolArgentino96"     = "https://www.mediafire.com/file/f9d5d79mzw60pke/ISSD-Futbol+Argentino+96.smc/file"
    "WorldCup1998"          = "https://www.mediafire.com/file/qr15g6mgxlvh827/ISSD-World+cup+1998-Francia.smc/file"
}

function Get-RomDownloadLink([string]$Text) {
    if (-not $Text) { return $null }
    if ($Text -match "(?i)f[uú]t(?:e)?bol\s*brasileiro.*2007") { return $RomDownloadLinks["FutebolBrasileiro2007"] }
    if ($Text -match "(?i)f[uú]t(?:e)?bol\s*brasileiro.*2008") { return $RomDownloadLinks["FutebolBrasileiro2008"] }
    if ($Text -match "(?i)f[uú]t(?:e)?bol\s*brasileiro.*2011") { return $RomDownloadLinks["FutebolBrasileiro2011"] }
    if ($Text -match "(?i)f[uú]t(?:e)?bol\s*brasileiro.*2015") { return $RomDownloadLinks["FutebolBrasileiro2015"] }
    if ($Text -match "(?i)brasileir[aã]o.*2023") { return $RomDownloadLinks["Brasileirao2023"] }
    if ($Text -match "(?i)f[uú]t(?:e)?bol\s*argentino.*96|campeonato\s*argentino.*96") { return $RomDownloadLinks["FutbolArgentino96"] }
    if ($Text -match "(?i)world[\s_]*cup.*(1998|98)|copa[\s_]*do[\s_]*mundo.*(1998|98)|francia\s*98") { return $RomDownloadLinks["WorldCup1998"] }
    return $null
}

function Invoke-PostShortRomComment {
    param([string]$Token, [string]$VideoId, [string]$DownloadUrl, [string]$PublishAt, [string]$Titulo)
    if (-not $DownloadUrl -or -not $VideoId) { return }
    $CommentObj = @{
        snippet = @{
            videoId         = $VideoId
            topLevelComment = @{ snippet = @{ textOriginal = $DownloadUrl } }
        }
    }
    $TmpC = Join-Path $RepoRoot ".secrets\temp-short-comment.json"
    $ResC = Join-Path $RepoRoot ".secrets\temp-short-comment-res.json"
    [System.IO.File]::WriteAllText($TmpC, ($CommentObj | ConvertTo-Json -Depth 6 -Compress), (New-Object System.Text.UTF8Encoding($false)))
    & curl.exe -s -S -X POST "https://www.googleapis.com/youtube/v3/commentThreads?part=snippet" `
        -H "Authorization: Bearer $Token" `
        -H "Content-Type: application/json; charset=UTF-8" `
        --data-binary "@$TmpC" `
        -o $ResC
    $Raw = Get-Content $ResC -Raw -ErrorAction SilentlyContinue
    Remove-Item $TmpC, $ResC -Force -ErrorAction SilentlyContinue
    if ($Raw -and $Raw -notmatch '"error"') {
        Write-Host "  [COMENTARIO ROM] Link postado em $VideoId" -ForegroundColor DarkCyan
    } else {
        $List = @()
        if (Test-Path $PendingCommentsPath) {
            try { $Ex = Get-Content $PendingCommentsPath -Raw -Encoding UTF8 | ConvertFrom-Json; if ($Ex) { $List = @($Ex) } } catch {}
        }
        if (-not ($List | Where-Object { $_.videoId -eq $VideoId })) {
            $List += [PSCustomObject]@{ videoId = $VideoId; downloadUrl = $DownloadUrl; publishAt = $PublishAt; titulo = $Titulo; status = "pending" }
            [System.IO.File]::WriteAllText($PendingCommentsPath, ($List | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
        }
    }
}

function Get-PeakShortSlotsForDay([DateTime]$Day) {
    # 2 melhores horarios de pico para YouTube Shorts no Brasil (-03:00), intercalados com os videos longos
    switch ($Day.DayOfWeek) {
        "Friday"   { return @((New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 15, 0, 0)), (New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 21, 0, 0))) }
        "Saturday" { return @((New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 14, 0, 0)), (New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 20, 0, 0))) }
        "Sunday"   { return @((New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 15, 0, 0)), (New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 20, 30, 0))) }
        default    { return @((New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 13, 0, 0)), (New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 20, 30, 0))) }
    }
}

function Find-Ffmpeg {
    $cmd = Get-Command "ffmpeg" -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $wingetPath = Get-ChildItem -Path "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Filter "ffmpeg.exe" -Recurse -ErrorAction SilentlyContinue |
        Select-Object -ExpandProperty FullName -First 1
    if ($wingetPath) { return $wingetPath }
    throw "ffmpeg nao encontrado."
}

function ConvertFrom-SecureToPlain([System.Security.SecureString]$Secure) {
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secure)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
}

function Get-AccessToken {
    $Vault = Import-Clixml -Path $VaultPath
    $ClientId     = $Vault.ClientId
    $ClientSecret = ConvertFrom-SecureToPlain $Vault.ClientSecret
    $RefreshToken = ConvertFrom-SecureToPlain $Vault.RefreshToken
    $resp = Invoke-RestMethod -Method Post -Uri "https://oauth2.googleapis.com/token" -Body @{
        client_id     = $ClientId
        client_secret = $ClientSecret
        refresh_token = $RefreshToken
        grant_type    = "refresh_token"
    }
    return $resp.access_token
}

function Save-AgendaEntry {
    param([string]$VideoId, [string]$Titulo, [string]$Arquivo, [string]$Status, [string]$PublishAt)
    $List = @()
    if (Test-Path $AgendaPath) {
        try {
            $Existing = Get-Content $AgendaPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($Existing) { $List = @($Existing) }
        } catch {}
    }
    $List += [PSCustomObject]@{
        videoId   = $VideoId
        url       = "https://youtube.com/shorts/$VideoId"
        titulo    = $Titulo
        arquivo   = $Arquivo
        status    = $Status
        publishAt = $PublishAt
        enviadoEm = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss-03:00")
    }
    $Json = $List | ConvertTo-Json -Depth 5
    [System.IO.File]::WriteAllText($AgendaPath, $Json, (New-Object System.Text.UTF8Encoding($false)))
}

function Get-FittedFont {
    param($Gfx, [string]$Text, [string]$FontFamily, [float]$MaxSize, [float]$MinSize, [float]$MaxWidth)
    for ($sz = $MaxSize; $sz -ge $MinSize; $sz -= 2) {
        $f = New-Object System.Drawing.Font($FontFamily, $sz, [System.Drawing.FontStyle]::Bold)
        $m = $Gfx.MeasureString($Text, $f)
        if ($m.Width -le $MaxWidth) { return $f }
        $f.Dispose()
    }
    return (New-Object System.Drawing.Font($FontFamily, $MinSize, [System.Drawing.FontStyle]::Bold))
}

function New-ShortOverlayPng {
    param($Item, [string]$OutPng)
    Add-Type -AssemblyName System.Drawing

    $Bmp = New-Object System.Drawing.Bitmap(1080, 1920, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $Gfx = [System.Drawing.Graphics]::FromImage($Bmp)
    $Gfx.SmoothingMode     = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $Gfx.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $Gfx.Clear([System.Drawing.Color]::Transparent)

    $ColRed    = [System.Drawing.Color]::FromArgb(255, 210, 29, 29)
    $ColYellow = [System.Drawing.Color]::FromArgb(255, 244, 230, 0)
    $ColDark   = [System.Drawing.Color]::FromArgb(255, 10, 12, 16)
    $ColDark2  = [System.Drawing.Color]::FromArgb(255, 22, 24, 30)
    $ColWhite  = [System.Drawing.Color]::FromArgb(255, 250, 250, 252)
    $ColBlack  = [System.Drawing.Color]::FromArgb(255, 12, 12, 14)
    $ColHype1  = [System.Drawing.Color]::FromArgb(255, 36, 6, 8)
    $ColHype2  = [System.Drawing.Color]::FromArgb(255, 14, 14, 18)

    $BrushRed    = New-Object System.Drawing.SolidBrush($ColRed)
    $BrushYellow = New-Object System.Drawing.SolidBrush($ColYellow)
    $BrushWhite  = New-Object System.Drawing.SolidBrush($ColWhite)
    $BrushBlack  = New-Object System.Drawing.SolidBrush($ColBlack)
    $PenYellow4  = New-Object System.Drawing.Pen($ColYellow, 5)
    $PenYellow2  = New-Object System.Drawing.Pen($ColYellow, 3)
    $PenRed3     = New-Object System.Drawing.Pen($ColRed, 4)

    $FmtCenter = New-Object System.Drawing.StringFormat
    $FmtCenter.Alignment     = [System.Drawing.StringAlignment]::Center
    $FmtCenter.LineAlignment = [System.Drawing.StringAlignment]::Center

    $IsHype       = ($Item.PSObject.Properties.Name -contains "style" -and $Item.style -eq "hype")
    $IsHighlights = ($Item.PSObject.Properties.Name -contains "style" -and $Item.style -eq "highlights")
    $TopAlertText = if ($Item.PSObject.Properties.Name -contains "topAlert" -and $Item.topAlert) { $Item.topAlert } elseif ($IsHighlights) { "★ MELHORES MOMENTOS • COMPILADO ★" } else { "20 ▽S 01  •  SKIMBOLL2001 OFFICIAL" }
    $CtaText = if ($Item.PSObject.Properties.Name -contains "ctaText" -and $Item.ctaText) { $Item.ctaText } else { "★ PARTIDA COMPLETA NO CANAL! ★" }

    # Area do gameplay fica em y = 488..1433 (altura 945px, largura 1080px).
    # TOPO (0..488)
    $ColHl1 = [System.Drawing.Color]::FromArgb(255, 24, 18, 6)
    $ColHl2 = [System.Drawing.Color]::FromArgb(255, 14, 14, 20)
    $TopGrad = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        (New-Object System.Drawing.Point(0, 0)),
        (New-Object System.Drawing.Point(0, 488)),
        $(if ($IsHype) { $ColHype1 } elseif ($IsHighlights) { $ColHl1 } else { $ColDark }),
        $(if ($IsHype) { $ColHype2 } elseif ($IsHighlights) { $ColHl2 } else { $ColDark2 })
    )
    $Gfx.FillRectangle($TopGrad, 0, 0, 1080, 488)
    $TopGrad.Dispose()

    if ($IsHype -or $IsHighlights) {
        # Estilo HYPE (lances sem gol) ou HIGHLIGHTS (Melhores Momentos multi-cortes)
        $Gfx.FillRectangle($BrushYellow, 160, 118, 760, 58)
        $Gfx.DrawRectangle($PenRed3, 160, 118, 760, 58)
        $FontTopAlert = Get-FittedFont -Gfx $Gfx -Text $TopAlertText -FontFamily "Arial Black" -MaxSize 24 -MinSize 16 -MaxWidth 720
        $Gfx.DrawString($TopAlertText, $FontTopAlert, $BrushBlack, (New-Object System.Drawing.RectangleF(160, 118, 760, 58)), $FmtCenter)
        $FontTopAlert.Dispose()

        $Gfx.FillRectangle($BrushRed, 190, 192, 700, 48)
        $FontBadge = Get-FittedFont -Gfx $Gfx -Text $Item.badge -FontFamily "Segoe UI" -MaxSize 22 -MinSize 15 -MaxWidth 660
        $Gfx.DrawString($Item.badge, $FontBadge, $BrushWhite, (New-Object System.Drawing.RectangleF(190, 192, 700, 48)), $FmtCenter)
        $FontBadge.Dispose()

        $FontHead = Get-FittedFont -Gfx $Gfx -Text $Item.headline -FontFamily "Arial Black" -MaxSize 44 -MinSize 24 -MaxWidth 730
        if ($IsHighlights) {
            $Gfx.DrawString($Item.headline, $FontHead, $BrushBlack, (New-Object System.Drawing.RectangleF(164, 260, 760, 116)), $FmtCenter)
            $Gfx.DrawString($Item.headline, $FontHead, $BrushYellow, (New-Object System.Drawing.RectangleF(160, 256, 760, 116)), $FmtCenter)
        } else {
            $Gfx.DrawString($Item.headline, $FontHead, $BrushRed, (New-Object System.Drawing.RectangleF(164, 260, 760, 116)), $FmtCenter)
            $Gfx.DrawString($Item.headline, $FontHead, $BrushWhite, (New-Object System.Drawing.RectangleF(160, 256, 760, 116)), $FmtCenter)
        }
        $FontHead.Dispose()

        $Gfx.FillRectangle($BrushBlack, 170, 392, 740, 68)
        $Gfx.DrawRectangle($PenYellow4, 170, 392, 740, 68)
        $FontMatch = Get-FittedFont -Gfx $Gfx -Text $Item.matchLabel -FontFamily "Arial Black" -MaxSize 29 -MinSize 17 -MaxWidth 700
        $Gfx.DrawString($Item.matchLabel, $FontMatch, $(if ($IsHighlights) { $BrushWhite } else { $BrushYellow }), (New-Object System.Drawing.RectangleF(170, 392, 740, 68)), $FmtCenter)
        $FontMatch.Dispose()
    } else {
        # Faixa superior vermelha Skimboll2001 (segura abaixo do notch do celular)
        $Gfx.FillRectangle($BrushRed, 140, 118, 800, 62)
        $Gfx.DrawRectangle($PenYellow2, 140, 118, 800, 62)
        $FontTopBrand = New-Object System.Drawing.Font("Consolas", 24, [System.Drawing.FontStyle]::Bold)
        $Gfx.DrawString($TopAlertText, $FontTopBrand, $BrushYellow, (New-Object System.Drawing.RectangleF(140, 118, 800, 62)), $FmtCenter)
        $FontTopBrand.Dispose()

        # Badge da ROMHACK / Jogo (area segura central para nao cortar no feed mobile!)
        $FontBadge = Get-FittedFont -Gfx $Gfx -Text $Item.badge -FontFamily "Segoe UI" -MaxSize 24 -MinSize 16 -MaxWidth 740
        $Gfx.DrawString($Item.badge, $FontBadge, $BrushWhite, (New-Object System.Drawing.RectangleF(160, 200, 760, 52)), $FmtCenter)
        $FontBadge.Dispose()

        # Headline chamativa do Gol (margem lateral segura de 160px de cada lado para feed mobile)
        $FontHead = Get-FittedFont -Gfx $Gfx -Text $Item.headline -FontFamily "Arial Black" -MaxSize 40 -MinSize 22 -MaxWidth 740
        $Gfx.DrawString($Item.headline, $FontHead, $BrushYellow, (New-Object System.Drawing.RectangleF(160, 272, 760, 100)), $FmtCenter)
        $FontHead.Dispose()

        # Barra de confronto logo acima do video
        $Gfx.FillRectangle($BrushRed, 170, 394, 740, 66)
        $Gfx.DrawRectangle($PenYellow2, 170, 394, 740, 66)
        $FontMatch = Get-FittedFont -Gfx $Gfx -Text $Item.matchLabel -FontFamily "Arial Black" -MaxSize 30 -MinSize 18 -MaxWidth 700
        $Gfx.DrawString($Item.matchLabel, $FontMatch, $BrushWhite, (New-Object System.Drawing.RectangleF(170, 394, 740, 66)), $FmtCenter)
        $FontMatch.Dispose()
    }

    # RODAPE (1433..1920)
    $BotGrad = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        (New-Object System.Drawing.Point(0, 1433)),
        (New-Object System.Drawing.Point(0, 1920)),
        $(if ($IsHype) { $ColHype2 } else { $ColDark2 }),
        $(if ($IsHype) { $ColHype1 } else { $ColDark })
    )
    $Gfx.FillRectangle($BotGrad, 0, 1433, 1080, 487)
    $BotGrad.Dispose()

    # Linhas douradas enquadrando o video 16-bit
    $Gfx.DrawLine($PenYellow4, 0, 486, 1080, 486)
    $Gfx.DrawLine($PenYellow4, 0, 1435, 1080, 1435)

    # Selo inferior (margem segura central 160..920 para nao cortar no feed mobile!)
    if ($IsHype -or $IsHighlights) {
        $Gfx.FillRectangle($BrushYellow, 160, 1475, 760, 74)
        $Gfx.DrawRectangle($PenRed3, 160, 1475, 760, 74)
        $FontCta = Get-FittedFont -Gfx $Gfx -Text $CtaText -FontFamily "Arial Black" -MaxSize 26 -MinSize 17 -MaxWidth 720
        $Gfx.DrawString($CtaText, $FontCta, $BrushBlack, (New-Object System.Drawing.RectangleF(160, 1475, 760, 74)), $FmtCenter)
        $FontCta.Dispose()
    } else {
        $Gfx.FillRectangle($BrushRed, 160, 1475, 760, 74)
        $Gfx.DrawRectangle($PenYellow2, 160, 1475, 760, 74)
        $FontCta = Get-FittedFont -Gfx $Gfx -Text $CtaText -FontFamily "Arial Black" -MaxSize 25 -MinSize 17 -MaxWidth 720
        $Gfx.DrawString($CtaText, $FontCta, $BrushYellow, (New-Object System.Drawing.RectangleF(160, 1475, 760, 74)), $FmtCenter)
        $FontCta.Dispose()
    }

    $FontSub = New-Object System.Drawing.Font("Consolas", 20, [System.Drawing.FontStyle]::Bold)
    $Gfx.DrawString("20 ▽S 01 • INSCREVA-SE EM @SKIMBOLL2001", $FontSub, $BrushWhite, (New-Object System.Drawing.RectangleF(160, 1568, 760, 46)), $FmtCenter)
    $FontSub.Dispose()

    $Bmp.Save($OutPng, [System.Drawing.Imaging.ImageFormat]::Png)
    $Gfx.Dispose()
    $Bmp.Dispose()
}

function Build-ShortDescription($Item) {
    $Star = [char]0x2605
    $Line = ([string][char]0x2501) * 30
    $FullLinkLine = if ($Item.fullVideoId) { "PARTIDA COMPLETA EM 1440p60: https://youtu.be/$($Item.fullVideoId)" } else { "PARTIDAS COMPLETAS EM 1440p60 NO CANAL: https://www.youtube.com/@skimboll2001" }
    $Lines = @(
        "$($Item.headline) | $($Item.matchLabel) | $($Item.game) #Shorts",
        "",
        $FullLinkLine,
        "INSCREVA-SE NO CANAL SKIMBOLL2001: https://www.youtube.com/@skimboll2001?sub_confirmation=1",
        "",
        $Item.extraNote,
        "",
        $Line,
        "$Star SOBRE AS EQUIPES EM CAMPO $Star",
        $Line,
        $Item.teamsSummary,
        "",
        $Line,
        "$Star CANAL SKIMBOLL2001 $Star",
        $Line,
        "Partidas completas e Shorts todos os dias nos melhores horarios (2 por dia) de International Superstar Soccer Deluxe (ISSD, ISSD Extended, World Cup 2026, Futebol Brasileiro 2008/2010, Futbol Argentino 96, Charmoso Gaucho, Deutscher Fussball, Champions League, Ronaldinho Soccer), eFootball, EAFC e FIFA.",
        "",
        "#Shorts #YouTubeShorts #ISSD #ISSDeluxe #InternationalSuperstarSoccerDeluxe #FutebolRetro #16Bit #skimboll2001"
    )
    return ($Lines -join "`r`n")
}

$Fila = Get-Content $FilaPath -Raw -Encoding UTF8 | ConvertFrom-Json

switch ($Acao) {
    "StatusFila" {
        $Fila | Select-Object id, status, publishAt, youtubeId, title | Format-Table -AutoSize
        return
    }

    "RenderizarFila" {
        $Ffmpeg = Find-Ffmpeg
        New-Item -ItemType Directory -Force -Path $ShortsDir, $OverlayDir | Out-Null
        foreach ($item in $Fila) {
            if ($ApenasId -gt 0 -and $item.id -ne $ApenasId) { continue }
            $OutMp4 = Join-Path $ShortsDir "$($item.slug).mp4"
            if ((Test-Path $OutMp4) -and (Get-Item $OutMp4).Length -gt 2MB) {
                Write-Host "[OK] Short #$($item.id) ja existe: $($item.slug).mp4" -ForegroundColor DarkGreen
                continue
            }
            $SrcPath = Join-Path $RepoRoot $item.sourceVideo
            if (-not (Test-Path -LiteralPath $SrcPath)) {
                throw "Video fonte nao encontrado: $SrcPath"
            }
            $OverlayPng = Join-Path $OverlayDir "$($item.slug).png"
            New-ShortOverlayPng -Item $item -OutPng $OverlayPng

            $HasClips = ($item.PSObject.Properties.Name -contains "clips" -and $item.clips -and $item.clips.Count -gt 0)
            if ($HasClips) {
                $ClipCount = $item.clips.Count
                Write-Host "Renderizando Short MELHORES MOMENTOS #$($item.id): $($item.slug) ($ClipCount cortes combinados)..." -ForegroundColor Magenta
                $FfInputs = @()
                $FilterParts = @()
                $ConcatInputs = ""
                for ($ci = 0; $ci -lt $ClipCount; $ci++) {
                    $c = $item.clips[$ci]
                    $FfInputs += @("-ss", "$($c.startSec)", "-t", "$($c.durationSec)", "-i", $SrcPath)
                    $FilterParts += "[$($ci):v]scale=1080:945:flags=neighbor,fps=60,setsar=1,setpts=PTS-STARTPTS[v$ci]"
                    $FilterParts += "[$($ci):a]aresample=48000,aformat=channel_layouts=stereo,asetpts=PTS-STARTPTS[a$ci]"
                    $ConcatInputs += "[v$ci][a$ci]"
                }
                $FfInputs += @("-i", $OverlayPng)
                $OvIdx = $ClipCount
                $FilterQsv = ($FilterParts -join ";") + ";${ConcatInputs}concat=n=${ClipCount}:v=1:a=1[cv][ca];[cv]pad=1080:1920:0:488:black[bg];[bg][$($OvIdx):v]overlay=0:0,format=nv12[v]"
                $FilterCpu = ($FilterParts -join ";") + ";${ConcatInputs}concat=n=${ClipCount}:v=1:a=1[cv][ca];[cv]pad=1080:1920:0:488:black[bg];[bg][$($OvIdx):v]overlay=0:0,format=yuv420p[v]"

                & $Ffmpeg -y -loglevel error @FfInputs `
                    -filter_complex $FilterQsv `
                    -map "[v]" -map "[ca]" `
                    -r 60 -c:v h264_qsv -global_quality 22 -look_ahead 0 `
                    -c:a aac -b:a 192k -ar 48000 `
                    -movflags +faststart `
                    $OutMp4

                if ($LASTEXITCODE -ne 0 -or -not (Test-Path $OutMp4) -or (Get-Item $OutMp4).Length -lt 500KB) {
                    Write-Host "  Fallback libx264 para Short Melhores Momentos #$($item.id)..." -ForegroundColor Yellow
                    & $Ffmpeg -y -loglevel error @FfInputs `
                        -filter_complex $FilterCpu `
                        -map "[v]" -map "[ca]" `
                        -r 60 -c:v libx264 -preset fast -crf 18 `
                        -c:a aac -b:a 192k -ar 48000 `
                        -movflags +faststart `
                        $OutMp4
                }
            } else {
                Write-Host "Renderizando Short #$($item.id): $($item.slug) ($($item.startSec)s + $($item.durationSec)s)..." -ForegroundColor Cyan
                & $Ffmpeg -y -loglevel error `
                    -ss $item.startSec -t $item.durationSec -i $SrcPath `
                    -i $OverlayPng `
                    -filter_complex "[0:v]scale=1080:945:flags=neighbor,pad=1080:1920:0:488:black[bg];[bg][1:v]overlay=0:0,format=nv12[v]" `
                    -map "[v]" -map "0:a" `
                    -r 60 -c:v h264_qsv -global_quality 22 -look_ahead 0 `
                    -c:a aac -b:a 192k -ar 48000 `
                    -movflags +faststart `
                    $OutMp4

                if ($LASTEXITCODE -ne 0 -or -not (Test-Path $OutMp4) -or (Get-Item $OutMp4).Length -lt 500KB) {
                    Write-Host "  Fallback libx264 para Short #$($item.id)..." -ForegroundColor Yellow
                    & $Ffmpeg -y -loglevel error `
                        -ss $item.startSec -t $item.durationSec -i $SrcPath `
                        -i $OverlayPng `
                        -filter_complex "[0:v]scale=1080:945:flags=neighbor,pad=1080:1920:0:488:black[bg];[bg][1:v]overlay=0:0,format=yuv420p[v]" `
                        -map "[v]" -map "0:a" `
                        -r 60 -c:v libx264 -preset fast -crf 18 `
                        -c:a aac -b:a 192k -ar 48000 `
                        -movflags +faststart `
                        $OutMp4
                }
            }
            $szMB = [math]::Round((Get-Item $OutMp4).Length / 1MB, 2)
            Write-Host "  -> Gerado: $($item.slug).mp4 ($szMB MB)" -ForegroundColor Green
        }
        Write-Host "Renderizacao da fila concluida!" -ForegroundColor Green
    }

    "PublicarFila" {
        $Token = Get-AccessToken
        $Enviados = 0
        $Now = Get-Date

        foreach ($item in $Fila) {
            if ($Enviados -ge $LimiteEnvios) { break }
            if ($ApenasId -gt 0 -and $item.id -ne $ApenasId) { continue }
            if ($item.status -eq "scheduled" -or $item.status -eq "public") { continue }

            $Mp4Path = Join-Path $ShortsDir "$($item.slug).mp4"
            if (-not (Test-Path $Mp4Path)) {
                throw "Short nao renderizado: $Mp4Path. Rode -Acao RenderizarFila primeiro."
            }
            $FileObj = Get-Item $Mp4Path

            # Se publishAt ja passou, publica agora; senao agenda
            $PubDt = [DateTime]::Parse($item.publishAt)
            $StatusObj = @{ selfDeclaredMadeForKids = $false }
            $UseSchedule = ($PubDt -gt $Now.AddMinutes(3))
            if ($UseSchedule) {
                $StatusObj["privacyStatus"] = "private"
                $StatusObj["publishAt"]     = $item.publishAt
                $StatusLabel = "scheduled ($($item.publishAt))"
            } else {
                $StatusObj["privacyStatus"] = "public"
                $StatusLabel = "public"
            }

            $Desc = Build-ShortDescription $item
            $MetaObj = @{
                snippet = @{
                    title                = $item.title
                    description          = $Desc
                    tags                 = @($item.tags)
                    categoryId           = "20"
                    defaultLanguage      = "pt-BR"
                    defaultAudioLanguage = "pt-BR"
                }
                status = $StatusObj
            }
            $MetaJson = $MetaObj | ConvertTo-Json -Depth 6 -Compress
            $TmpMeta  = Join-Path $RepoRoot ".secrets\temp-short-meta.json"
            $TmpHdr   = Join-Path $RepoRoot ".secrets\temp-short-hdr.txt"
            $TmpBody  = Join-Path $RepoRoot ".secrets\temp-short-body.txt"
            $TmpRes   = Join-Path $RepoRoot ".secrets\temp-short-res.json"

            [System.IO.File]::WriteAllText($TmpMeta, $MetaJson, (New-Object System.Text.UTF8Encoding($false)))

            Write-Host "[$($item.id)/20] Enviando Short '$($item.title)' -> $StatusLabel..." -ForegroundColor Cyan
            & curl.exe -s -S -D $TmpHdr -o $TmpBody -X POST `
                "https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status" `
                -H "Authorization: Bearer $Token" `
                -H "Content-Type: application/json; charset=UTF-8" `
                -H "X-Upload-Content-Length: $($FileObj.Length)" `
                -H "X-Upload-Content-Type: video/mp4" `
                --data-binary "@$TmpMeta"

            $HdrLines = Get-Content $TmpHdr -ErrorAction SilentlyContinue
            $LocLine  = $HdrLines | Where-Object { $_ -match "^(?i)Location:\s*(.+)$" } | Select-Object -Last 1

            if (-not $LocLine) {
                $ErrTxt = Get-Content $TmpBody -Raw -ErrorAction SilentlyContinue
                Remove-Item $TmpMeta, $TmpHdr, $TmpBody -Force -ErrorAction SilentlyContinue
                if ($ErrTxt -match "quotaExceeded|uploadLimitExceeded") {
                    Write-Warning "COTA DIARIA DA API DO YOUTUBE ATINGIDA apos $Enviados envios hoje! Progresso salvo em shorts-fila.json."
                    Write-Warning "Rode novamente amanha: powershell -ExecutionPolicy Bypass -File .\scripts\shorts.ps1 -Acao PublicarFila"
                    break
                }
                throw "Falha ao iniciar upload do Short #$($item.id): $ErrTxt"
            }

            $UploadUrl = ($LocLine -replace "^(?i)Location:\s*", "").Trim()
            Remove-Item $TmpMeta, $TmpHdr, $TmpBody -Force -ErrorAction SilentlyContinue

            & curl.exe -g -s -S -X PUT $UploadUrl `
                -H "Authorization: Bearer $Token" `
                -H "Content-Type: video/mp4" `
                -T $FileObj.FullName `
                -o $TmpRes

            $ResRaw = [System.IO.File]::ReadAllText($TmpRes, [System.Text.Encoding]::UTF8)
            Remove-Item $TmpRes -Force -ErrorAction SilentlyContinue

            $RespObj = $ResRaw | ConvertFrom-Json
            if (-not $RespObj.id) {
                if ($ResRaw -match "quotaExceeded|uploadLimitExceeded") {
                    Write-Warning "COTA DIARIA DA API DO YOUTUBE ATINGIDA apos $Enviados envios hoje!"
                    break
                }
                throw "Erro no upload do Short #$($item.id): $ResRaw"
            }

            $item.youtubeId = $RespObj.id
            $item.status    = if ($UseSchedule) { "scheduled" } else { "public" }
            $Enviados++

            # Salva progresso imediatamente a cada Short concluido
            $UpdatedJson = $Fila | ConvertTo-Json -Depth 6
            [System.IO.File]::WriteAllText($FilaPath, $UpdatedJson, (New-Object System.Text.UTF8Encoding($false)))

            Save-AgendaEntry -VideoId $RespObj.id -Titulo $item.title -Arquivo $FileObj.Name -Status $StatusLabel -PublishAt $(if ($UseSchedule) { $item.publishAt } else { "" })
            Write-Host "  [SUCESSO] https://youtube.com/shorts/$($RespObj.id) ($StatusLabel)" -ForegroundColor Green

            $RomUrl = Get-RomDownloadLink "$($item.game) $($item.sourceVideo) $($item.title)"
            if ($RomUrl) {
                Invoke-PostShortRomComment -Token $Token -VideoId $RespObj.id -DownloadUrl $RomUrl -PublishAt $(if ($UseSchedule) { $item.publishAt } else { "" }) -Titulo $item.title
            }
        }

        Write-Host "Total de Shorts enviados nesta execucao: $Enviados" -ForegroundColor Yellow
    }
}
