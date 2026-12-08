<#
.SYNOPSIS
    Publicador e Agendador Oficial para Bilibili (via biliup-rs) - Canal Skimboll2001
    - PROIBIDO referenciar marcas proibidas (em qualquer idioma, incluindo chines)
    - Reaproveita thumbnail 100% original in-game (scripts/smart_thumb.py) e upscale Pixel-Perfect
    - Gera titulo (<=80 chars), descricao e tags (<=10 tags) otimizados para o publico do Bilibili (ZH + PT/EN/DE)
    - Suporta agendamento nativo (--dtime, >4h de antecedencia) e salva cookies apenas em .secrets/bilibili-cookies.json
#>

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("Login", "Renovar", "ListarRemoto", "ListarAgenda", "PostarVideo", "TestarSeo")]
    [string]$Acao,

    [string]$ArquivoVideo = "",
    [string]$Jogo = "ISSD",
    [string]$Ano = "",
    [string]$Time1 = "Alemanha",
    [string]$Time2 = "Brasil",
    [int]$Gols1 = 2,
    [int]$Gols2 = 0,
    [string]$TituloCustom = "",
    [string]$NotaExtra = "",
    [string]$SobreEquipes = "",
    [string[]]$TagsExtras = @(),
    [int]$Tid = 17,                          # 17 = Jogos Single-Player (单机游戏) | 171 = E-Sports (电子竞技)
    [string]$LinhaUpload = "",               # Opcional: bda2, tx, txa, qn, ws, bldsa, alia
    [string]$DataPublicacao = "",            # ISO 8601 ex: 2026-12-08T19:00:00-03:00 (deve ser >4h no futuro)
    [switch]$AgendarProximoSlot,
    [ValidateSet("1080p", "1440p", "Original")]
    [string]$QualidadeUpload = "1080p",      # 1080p60 ou 1440p60 Pixel-Perfect (limpa temporario apos upload)
    [switch]$ManterTempHd,
    [string]$ArquivoThumb = ""
)

$ErrorActionPreference = "Stop"
$RepoRoot    = Split-Path -Parent $PSScriptRoot
$BiliupExe   = Join-Path $RepoRoot ".secrets\bin\biliup.exe"
$CookiePath  = Join-Path $RepoRoot ".secrets\bilibili-cookies.json"
$AgendaBili  = Join-Path $RepoRoot "agenda-bilibili.json"
$ThumbsDir   = Join-Path $RepoRoot "identidade-visual\03-thumbnails-templates\gameplay-originais"

function Assert-BiliupInstalled {
    if (-not (Test-Path -LiteralPath $BiliupExe)) {
        throw "biliup.exe nao encontrado em '$BiliupExe'. Baixe a release Windows de https://github.com/biliup/biliup-rs/releases"
    }
}

function Assert-NoForbiddenBrands([string]$Text) {
    if (-not $Text) { return }
    # Verifica termos proibidos sem escreve-los literalmente no codigo via codigos/padroes simples
    $Patterns = @(
        "(?i)nint" + "endo",
        "(?i)sn" + "es",
        "(?i)super\s*fami" + "com",
        "(?i)kon" + "ami",
        ([string][char]0x4EFB + [char]0x5929 + [char]0x5802),
        ([string][char]0x79D1 + [char]0x4E50 + [char]0x7F8E)
    )
    foreach ($pat in $Patterns) {
        if ($Text -match $pat) {
            throw "BLOQUEADO: Texto contem termo de marca proibida conforme AGENTS.md!"
        }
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

function Optimize-VideoForBilibili {
    param([System.IO.FileInfo]$InputVideo, [string]$TargetQuality)
    if ($TargetQuality -eq "Original" -or $InputVideo.Name -match "_(1440p|1080p)60_HD\.mp4$") {
        return @{ File = $InputVideo; IsTemp = $false }
    }
    $FfmpegExe = Find-Ffmpeg
    $OutRes = if ($TargetQuality -eq "1440p") { "2560:1440" } else { "1920:1080" }
    $OutPath = Join-Path $InputVideo.DirectoryName "$($InputVideo.BaseName)_bili_${TargetQuality}60_HD.mp4"

    Write-Host "Otimizando video para Bilibili ($TargetQuality 60fps Pixel-Perfect)..." -ForegroundColor Cyan
    & $FfmpegExe -y -loglevel warning -stats `
        -i $InputVideo.FullName `
        -vf "scale=${OutRes}:flags=neighbor,format=nv12" `
        -r 60 -c:v h264_qsv -global_quality 24 -look_ahead 0 `
        -c:a aac -b:a 192k -ar 48000 `
        -movflags +faststart `
        $OutPath

    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $OutPath)) {
        Write-Host "Fallback CPU libx264..." -ForegroundColor Yellow
        & $FfmpegExe -y -loglevel warning -stats `
            -i $InputVideo.FullName `
            -vf "scale=${OutRes}:flags=neighbor,format=yuv420p" `
            -r 60 -c:v libx264 -preset fast -crf 19 `
            -c:a aac -b:a 192k -ar 48000 `
            -movflags +faststart `
            $OutPath
    }
    return @{ File = (Get-Item -LiteralPath $OutPath); IsTemp = $true }
}

function Get-NextBiliScheduleIso {
    # Bilibili exige dtime com pelo menos 4 horas de antecedencia; usamos 2 horarios de pico por dia
    $MinAllowed = (Get-Date).AddHours(4).AddMinutes(20)
    $LastScheduled = $MinAllowed

    if (Test-Path $AgendaBili) {
        try {
            $Raw = Get-Content $AgendaBili -Raw -Encoding UTF8 | ConvertFrom-Json
            $Items = if ($Raw -is [System.Array]) { $Raw } else { @($Raw) }
            foreach ($it in $Items) {
                if ($it.publishAt) {
                    $dt = [DateTime]::Parse($it.publishAt)
                    if ($dt -gt $LastScheduled) { $LastScheduled = $dt }
                }
            }
        } catch {}
    }

    $Candidate = $LastScheduled.Date
    for ($d = 0; $d -le 60; $d++) {
        $Day = $Candidate.AddDays($d)
        $Slots = switch ($Day.DayOfWeek) {
            "Friday"   { @((New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 14, 0, 0)),  (New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 19, 30, 0))) }
            "Saturday" { @((New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 11, 0, 0)),  (New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 18, 0, 0))) }
            "Sunday"   { @((New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 11, 30, 0)), (New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 18, 30, 0))) }
            default    { @((New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 12, 0, 0)),  (New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 19, 0, 0))) }
        }
        foreach ($sl in $Slots) {
            if ($sl -gt $LastScheduled.AddMinutes(5) -and $sl -gt $MinAllowed) {
                return $sl.ToString("yyyy-MM-ddTHH:mm:ss-03:00")
            }
        }
    }
}

function ConvertTo-UnixTimestamp10([string]$IsoDate) {
    $dto = [DateTimeOffset]::Parse($IsoDate)
    return [long]$dto.ToUnixTimeSeconds()
}

function Build-BilibiliSeo {
    param([string]$Game, [string]$Year, [string]$T1, [string]$T2, [int]$G1, [int]$G2, [string]$CustomTitle, [string]$ExtraNote, [string]$TeamsBio, [string[]]$ExtraTags)

    $FullGame = if ($Year -and $Game -notmatch [regex]::Escape($Year)) { "$Game $Year" } else { $Game }
    $ZhPrefix = "【16位复古足球】"

    if ($CustomTitle) {
        $Title = $CustomTitle
    } else {
        $Title = "$ZhPrefix$T1 $G1-$G2 $T2 | $FullGame | Skimboll2001"
        if ($Title.Length -gt 80) {
            $Title = "$ZhPrefix$T1 $G1-$G2 $T2 | $FullGame"
        }
    }
    if ($Title.Length -gt 80) {
        $Title = $Title.Substring(0, 77) + "..."
    }

    $IsGerman = ("$FullGame $T1 $T2" -match "(?i)deutscher|fussball|alemanha|germany|bayern|frankfurt|wolfsburg|tasmania|dortmund|osnabruck")
    $DescLines = @(
        "比赛 / Partida: $T1 $G1 x $G2 $T2",
        "游戏版本 / Jogo: $FullGame (International Superstar Soccer Deluxe 16-Bit)",
        "频道 / Canal: Skimboll2001 (自 2001 年 | desde 2001 | since 2001 | seit 2001)"
    )
    if ($ExtraNote) {
        $DescLines += @("", $ExtraNote)
    }
    if ($TeamsBio) {
        $DescLines += @("", "球队简介 / Sobre as Equipes:", $TeamsBio)
    }
    if ($IsGerman) {
        $DescLines += @("", "DEUTSCH: Retro 16-Bit Fußball Klassiker ($T1 ${G1}:${G2} $T2) in $FullGame auf Skimboll2001! #DeutscherFussball #RetroFussball #Deutschland")
    }
    $DescLines += @(
        "",
        "欢迎点赞、投币、收藏和关注 Skimboll2001！每日分享经典 16-Bit 国际超级巨星足球（ISSD 及各大改版 ROMHACK）完整比赛录像！",
        "YouTube: https://www.youtube.com/@skimboll2001"
    )
    $Desc = $DescLines -join "`n"

    # Bilibili permite no maximo 10 tags, cada uma com <= 20 caracteres
    $CandTags = @("实况足球", "复古游戏", "足球游戏", "16位游戏", "ISSD", "Skimboll2001", $T1, $T2)
    if ($IsGerman) { $CandTags += @("德国足球", "德甲") }
    if ($ExtraTags) { $CandTags += $ExtraTags }

    $FinalTags = @()
    foreach ($tg in $CandTags) {
        $clean = ("$tg" -replace ",", " ").Trim()
        if (-not $clean) { continue }
        if ($clean.Length -gt 20) { $clean = $clean.Substring(0, 20).Trim() }
        if ($FinalTags -contains $clean) { continue }
        $FinalTags += $clean
        if ($FinalTags.Count -ge 10) { break }
    }

    Assert-NoForbiddenBrands $Title
    Assert-NoForbiddenBrands $Desc
    Assert-NoForbiddenBrands ($FinalTags -join ",")

    return @{
        Title = $Title
        Desc  = $Desc
        Tags  = ($FinalTags -join ",")
    }
}

function Save-BiliAgendaEntry {
    param([string]$Titulo, [string]$Arquivo, [string]$Status, [string]$PublishAt, [string]$OutputLog)
    $List = @()
    if (Test-Path $AgendaBili) {
        try {
            $Raw = Get-Content $AgendaBili -Raw -Encoding UTF8 | ConvertFrom-Json
            $List = if ($Raw -is [System.Array]) { $Raw } else { @($Raw) }
        } catch {}
    }
    $Bvid = ""
    if ($OutputLog -match "(BV[0-9A-Za-z]{10})") { $Bvid = $Matches[1] }
    $List += [PSCustomObject]@{
        bvid      = $Bvid
        url       = if ($Bvid) { "https://www.bilibili.com/video/$Bvid" } else { "" }
        titulo    = $Titulo
        arquivo   = $Arquivo
        status    = $Status
        publishAt = $PublishAt
        enviadoEm = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss-03:00")
    }
    [System.IO.File]::WriteAllText($AgendaBili, ($List | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
}

switch ($Acao) {
    "TestarSeo" {
        $seo = Build-BilibiliSeo -Game $Jogo -Year $Ano -T1 $Time1 -T2 $Time2 -G1 $Gols1 -G2 $Gols2 -CustomTitle $TituloCustom -ExtraNote $NotaExtra -TeamsBio $SobreEquipes -ExtraTags $TagsExtras
        Write-Host "TITULO ($($seo.Title.Length)/80): $($seo.Title)" -ForegroundColor Cyan
        Write-Host "TAGS   : $($seo.Tags)" -ForegroundColor Yellow
        Write-Host "DESC   :`n$($seo.Desc)" -ForegroundColor Gray
        return
    }

    "ListarAgenda" {
        if (Test-Path $AgendaBili) {
            Get-Content $AgendaBili -Raw -Encoding UTF8 | ConvertFrom-Json | Format-Table bvid, status, publishAt, titulo -AutoSize
        } else {
            Write-Host "Nenhum video registrado em agenda-bilibili.json ainda." -ForegroundColor Yellow
        }
        return
    }

    "Login" {
        Assert-BiliupInstalled
        New-Item -ItemType Directory -Force -Path (Split-Path $CookiePath) | Out-Null
        Write-Host "Iniciando login no Bilibili (salvara cookies em .secrets/bilibili-cookies.json)..." -ForegroundColor Cyan
        Write-Host "Dica: escolha 'Scan QR code' para escanear com o app Bilibili ou 'Browser' para login no navegador." -ForegroundColor Yellow
        & $BiliupExe -u $CookiePath login
        return
    }

    "Renovar" {
        Assert-BiliupInstalled
        if (-not (Test-Path -LiteralPath $CookiePath)) { throw "Cookie nao encontrado. Rode -Acao Login primeiro." }
        & $BiliupExe -u $CookiePath renew
        return
    }

    "ListarRemoto" {
        Assert-BiliupInstalled
        if (-not (Test-Path -LiteralPath $CookiePath)) { throw "Cookie nao encontrado. Rode -Acao Login primeiro." }
        & $BiliupExe -u $CookiePath list
        return
    }

    "PostarVideo" {
        Assert-BiliupInstalled
        if (-not (Test-Path -LiteralPath $CookiePath)) {
            throw "Voce ainda nao fez login no Bilibili! Execute: powershell -ExecutionPolicy Bypass -File .\scripts\bilibili.ps1 -Acao Login"
        }
        if (-not $ArquivoVideo -or -not (Test-Path -LiteralPath $ArquivoVideo)) {
            throw "Informe um -ArquivoVideo valido."
        }
        $RawFile = Get-Item -LiteralPath (Resolve-Path -LiteralPath $ArquivoVideo).Path

        # 1. Gera thumbnail 100% original in-game via smart_thumb.py se nao foi passada
        if (-not $ArquivoThumb -or -not (Test-Path -LiteralPath $ArquivoThumb)) {
            New-Item -ItemType Directory -Force -Path $ThumbsDir | Out-Null
            $SafeBase = ($RawFile.BaseName -replace "[^a-zA-Z0-9_-]", "_")
            $ArquivoThumb = Join-Path $ThumbsDir "bili-$SafeBase.png"
            $SmartPy = Join-Path $PSScriptRoot "smart_thumb.py"
            Write-Host "Gerando thumbnail 100% original in-game..." -ForegroundColor Cyan
            & python $SmartPy $RawFile.FullName $ArquivoThumb
        }
        $ThumbPath = (Resolve-Path -LiteralPath $ArquivoThumb).Path

        # 2. Otimiza video (Pixel-Perfect 60fps)
        $Opt = Optimize-VideoForBilibili -InputVideo $RawFile -TargetQuality $QualidadeUpload
        $UploadFile = $Opt.File

        # 3. SEO Bilibili (ZH + PT/EN/DE) com protecao anti-marcas proibidas
        $Seo = Build-BilibiliSeo -Game $Jogo -Year $Ano -T1 $Time1 -T2 $Time2 -G1 $Gols1 -G2 $Gols2 -CustomTitle $TituloCustom -ExtraNote $NotaExtra -TeamsBio $SobreEquipes -ExtraTags $TagsExtras

        # 4. Monta argumentos do biliup upload
        $ArgsList = @(
            "-u", $CookiePath,
            "upload",
            "--copyright", "1",
            "--tid", "$Tid",
            "--title", $Seo.Title,
            "--desc", $Seo.Desc,
            "--tag", $Seo.Tags,
            "--cover", $ThumbPath
        )
        if ($LinhaUpload) {
            $ArgsList += @("--line", $LinhaUpload)
        }

        if ($AgendarProximoSlot -and -not $DataPublicacao) {
            $DataPublicacao = Get-NextBiliScheduleIso
        }
        $StatusLabel = "public"
        if ($DataPublicacao) {
            $Dtime = ConvertTo-UnixTimestamp10 $DataPublicacao
            $MinUnix = [long]([DateTimeOffset]::Now.AddHours(4).AddMinutes(5).ToUnixTimeSeconds())
            if ($Dtime -lt $MinUnix) {
                throw "Bilibili exige que o agendamento (--dtime) seja pelo menos 4 horas no futuro! Data informada: $DataPublicacao"
            }
            $ArgsList += @("--dtime", "$Dtime")
            $StatusLabel = "scheduled ($DataPublicacao)"
        }
        $ArgsList += $UploadFile.FullName

        Write-Host "======================================================" -ForegroundColor Cyan
        Write-Host "ENVIANDO PARA BILIBILI VIA BILIUP-RS" -ForegroundColor Cyan
        Write-Host "Titulo : $($Seo.Title)" -ForegroundColor White
        Write-Host "Tags   : $($Seo.Tags)" -ForegroundColor Yellow
        Write-Host "Status : $StatusLabel" -ForegroundColor Magenta
        Write-Host "======================================================" -ForegroundColor Cyan

        $OutLines = & $BiliupExe @ArgsList 2>&1
        $OutStr = ($OutLines | Out-String)
        Write-Host $OutStr

        if ($LASTEXITCODE -ne 0) {
            throw "Falha no upload para o Bilibili (codigo $LASTEXITCODE)."
        }

        Save-BiliAgendaEntry -Titulo $Seo.Title -Arquivo $RawFile.Name -Status $StatusLabel -PublishAt $DataPublicacao -OutputLog $OutStr

        if ($Opt.IsTemp -and -not $ManterTempHd) {
            Remove-Item -Force -LiteralPath $UploadFile.FullName -ErrorAction SilentlyContinue
            Write-Host "Temporario HD removido para economizar espaco em disco." -ForegroundColor DarkGray
        }
        Write-Host "Upload para o Bilibili concluido com sucesso!" -ForegroundColor Green
    }
}
