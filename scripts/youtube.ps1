<#
.SYNOPSIS
    Publicador e Agendador Oficial Multi-Jogos & ROMHACKs - Canal Skimboll2001
    - PROIBIDO referenciar "Nintendo", "Super Nintendo", "SNES", "Super Famicom" ou "Konami"
    - Suporta agendamento nativo na API do YouTube (publishAt) sempre nos horarios 06:00 e 17:30 (-03:00)
    - Suporta todo o catalogo de ISSD + ROMHACKs, eFootball, EAFC e FIFA
#>

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("Login", "Status", "AtualizarCanal", "ExtrairFrames", "PostarVideo", "AtualizarVideo", "DeletarVideo", "GerarThumb", "GerarModelosJogos", "ListarAgenda", "PostarComentariosPendentes")]
    [string]$Acao,

    [string]$Jogo = "Auto",
    [string]$Ano = "",

    [string]$ArquivoVideo,
    [string]$VideoId,
    [Parameter(Mandatory = $false)]
    [string]$Time1 = "Alemanha",
    [Parameter(Mandatory = $false)]
    [string]$Time2 = "Japão",
    [int]$Gols1 = 3,
    [int]$Gols2 = 0,
    [string]$ModoJogo = "International Cup Deluxe",
    [string]$VersaoRom = "",
    [string]$Privacidade = "public",
    [string]$DataPublicacao = "",       # Formato ISO 8601 ex: 2026-11-17T06:00:00-03:00
    [switch]$AgendarProximoSlot,        # Calcula automaticamente o proximo slot 06:00 ou 17:30
    [string]$TituloCustom = "",         # Opcional para treinos/especiais
    [string]$TextoBarraCustom = "",     # Opcional para barra inferior da thumb
    [string]$NotaExtra = "",            # Nota adicional em destaque no topo da descricao
    [string]$Goleadores = "",           # Lista dos autores dos gols da partida (SEMPRE preencher!)
    [string]$SobreEquipes = "",         # Texto descritivo extra sobre a historia/tradicao das equipes da partida
    [string[]]$TagsExtras = @(),        # Tags adicionais de alto alcance para SEO no YouTube
    [ValidateSet("PT", "EN")]
    [string]$Idioma = "PT",             # Idioma do titulo, descricao e etiquetas da thumbnail (PT ou EN)
    [ValidateSet("1080p", "1440p", "Original")]
    [string]$QualidadeUpload = "1440p", # Upscale Pixel-Perfect (NearestNeighbor) automatico para 1440p60 (VP9) ou 1080p60
    [string]$ArquivoThumb,
    [string]$ArquivoBoxArt,
    [string]$ImagemLance,
    [string]$ImagemPlacar
)

$ErrorActionPreference = "Stop"
$VaultPath  = Join-Path $PSScriptRoot "..\.secrets\youtube-vault.dpapi.xml"
$VideosDir  = Join-Path $PSScriptRoot "..\videos"
$FramesDir  = Join-Path $PSScriptRoot "..\.secrets\frames"
$LogoPath   = Join-Path $PSScriptRoot "..\identidade-visual\01-logos-e-avatar\logo-oficial-skimboll2001.png"
$ThumbsDir  = Join-Path $PSScriptRoot "..\identidade-visual\03-thumbnails-templates"
$AgendaPath = Join-Path $PSScriptRoot "..\agenda-publicacoes.json"
$PendingCommentsPath = Join-Path $PSScriptRoot "..\comentarios-pendentes.json"

# Links oficiais de download das ROMs (quando houver post dessa ROM, comenta-se APENAS o link)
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

function Save-PendingRomComment {
    param([string]$VideoId, [string]$DownloadUrl, [string]$PublishAt, [string]$Titulo)
    $List = @()
    if (Test-Path $PendingCommentsPath) {
        try {
            $Ex = Get-Content $PendingCommentsPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($Ex) { $List = @($Ex) }
        } catch {}
    }
    if ($List | Where-Object { $_.videoId -eq $VideoId }) { return }
    $List += [PSCustomObject]@{
        videoId     = $VideoId
        downloadUrl = $DownloadUrl
        publishAt   = $PublishAt
        titulo      = $Titulo
        status      = "pending"
    }
    [System.IO.File]::WriteAllText($PendingCommentsPath, ($List | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
}

function Invoke-PostRomDownloadComment {
    param([string]$Token, [string]$VideoId, [string]$DownloadUrl, [string]$PublishAt = "", [string]$Titulo = "")
    if (-not $DownloadUrl -or -not $VideoId) { return $false }

    $CommentObj = @{
        snippet = @{
            videoId         = $VideoId
            topLevelComment = @{
                snippet = @{
                    textOriginal = $DownloadUrl
                }
            }
        }
    }
    $TmpFile = Join-Path $PSScriptRoot "..\.secrets\temp-comment.json"
    $ResFile = Join-Path $PSScriptRoot "..\.secrets\temp-comment-res.json"
    [System.IO.File]::WriteAllText($TmpFile, ($CommentObj | ConvertTo-Json -Depth 6 -Compress), (New-Object System.Text.UTF8Encoding($false)))

    & curl.exe -s -S -X POST "https://www.googleapis.com/youtube/v3/commentThreads?part=snippet" `
        -H "Authorization: Bearer $Token" `
        -H "Content-Type: application/json; charset=UTF-8" `
        --data-binary "@$TmpFile" `
        -o $ResFile

    $Raw = Get-Content $ResFile -Raw -ErrorAction SilentlyContinue
    Remove-Item $TmpFile, $ResFile -Force -ErrorAction SilentlyContinue

    if ($Raw -and $Raw -notmatch '"error"') {
        Write-Host "Comentario automatico com link da ROM postado em $VideoId ($DownloadUrl)" -ForegroundColor Green
        return $true
    } else {
        Write-Warning "Nao foi possivel comentar agora em $VideoId (provavelmente agendado/privado ou escopo): salvo em comentarios-pendentes.json"
        Save-PendingRomComment -VideoId $VideoId -DownloadUrl $DownloadUrl -PublishAt $PublishAt -Titulo $Titulo
        return $false
    }
}

function Get-PeakLongVideoSlotsForDay([DateTime]$Day) {
    # Melhores horarios de pico no YouTube Brasil (-03:00) por dia da semana (2 por dia, sem madrugada/manha cedo)
    switch ($Day.DayOfWeek) {
        "Friday"   { return @((New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 14, 0, 0)),  (New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 19, 30, 0))) }
        "Saturday" { return @((New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 11, 0, 0)),  (New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 18, 0, 0))) }
        "Sunday"   { return @((New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 11, 30, 0)), (New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 18, 30, 0))) }
        default    { return @((New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 12, 0, 0)),  (New-Object DateTime($Day.Year, $Day.Month, $Day.Day, 19, 0, 0))) }
    }
}

function Get-NextScheduleSlot {
    # Horarios de pico da agenda oficial de partidas completas (2 por dia conforme o dia da semana, horario de Brasilia -03:00)
    $Now = Get-Date
    $LastScheduled = $Now

    if (Test-Path $AgendaPath) {
        try {
            $AgendaItems = Get-Content $AgendaPath -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($item in $AgendaItems) {
                if ($item.publishAt) {
                    # Ignora YouTube Shorts no calculo da fila de partidas completas
                    if ($item.url -match "/shorts/" -or $item.titulo -match "(?i)#shorts") { continue }
                    $dt = [DateTime]::Parse($item.publishAt)
                    if ($dt -gt $LastScheduled) {
                        $LastScheduled = $dt
                    }
                }
            }
        } catch {}
    }

    # Encontrar o proximo slot de pico estritamente apos $LastScheduled
    $CandidateDate = $LastScheduled.Date
    for ($d = 0; $d -le 60; $d++) {
        $Day = $CandidateDate.AddDays($d)
        foreach ($Slot in (Get-PeakLongVideoSlotsForDay $Day)) {
            if ($Slot -gt $LastScheduled.AddMinutes(5)) {
                return $Slot.ToString("yyyy-MM-ddTHH:mm:ss-03:00")
            }
        }
    }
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
    $NewEntry = [PSCustomObject]@{
        videoId    = $VideoId
        url        = "https://youtu.be/$VideoId"
        titulo     = $Titulo
        arquivo    = $Arquivo
        status     = $Status
        publishAt  = $PublishAt
        enviadoEm  = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss-03:00")
    }
    $List += $NewEntry
    $Json = $List | ConvertTo-Json -Depth 5
    [System.IO.File]::WriteAllText($AgendaPath, $Json, (New-Object System.Text.UTF8Encoding($false)))
}

function Get-GameProfile {
    param([string]$InputJogo, [string]$InputAno, [string]$InputRom, [string]$VideoFileName)

    $Combined = "$InputJogo $InputRom $VideoFileName".Trim()
    $AnoFinal = $InputAno
    if (-not $AnoFinal -and $Combined -match "\b(20[0-2][0-9]-[0-9]{2}|199[5-9]|20[0-2][0-9]|9[5-9]|2[4-9])\b") {
        $AnoFinal = $Matches[1]
    }
    $SufixoAno = if ($AnoFinal) { " $AnoFinal" } else { "" }

    if ($InputJogo -eq "eFootball" -or $Combined -match "(?i)\befootball\b") {
        return @{
            Key            = "eFootball"
            NomeCurto      = "eFOOTBALL$SufixoAno"
            NomeCompleto   = "eFootball$SufixoAno"
            SubtituloThumb = "eFOOTBALL • MATCHPLAY & TOURNAMENTS"
            CorBadge       = @(0, 56, 168)
            CorDestaque    = @(244, 230, 0)
            PixelArt       = $false
            SeoKeywords    = "eFootball, eFootball Gameplay, Dream Team, Partida Completa eFootball, Futebol Virtual, eFootball Torneio, Skimboll2001"
            HashtagsBase   = "#eFootball #eFootballGameplay #skimboll2001 #FutebolVirtual #DreamTeam"
            TagsBase       = @("eFootball", "eFootball Gameplay", "Dream Team", "skimboll2001", "Futebol Virtual")
        }
    }

    if ($InputJogo -eq "EAFC" -or $Combined -match "(?i)\beafc\b|ea\s*sports\s*fc|\bfc\s*2[456]\b") {
        return @{
            Key            = "EAFC"
            NomeCurto      = "EA SPORTS FC$SufixoAno"
            NomeCompleto   = "EA Sports FC$SufixoAno"
            SubtituloThumb = "EA SPORTS FC • MATCHPLAY & TOURNAMENTS"
            CorBadge       = @(18, 22, 28)
            CorDestaque    = @(0, 255, 135)
            PixelArt       = $false
            SeoKeywords    = "EA Sports FC, EAFC, EA FC 25, EA FC 26, EA FC 24, EA Sports FC Gameplay, Ultimate Team, Career Mode, Champions League, Partida Completa EAFC, Skimboll2001"
            HashtagsBase   = "#EASportsFC #EAFC #UltimateTeam #skimboll2001 #FutebolVirtual #GameplayEAFC"
            TagsBase       = @("EA Sports FC", "EAFC", "EA FC", "EA Sports FC Gameplay", "Ultimate Team", "skimboll2001", "Futebol")
        }
    }

    if ($InputJogo -eq "FIFA" -or $Combined -match "(?i)\bfifa\b") {
        return @{
            Key            = "FIFA"
            NomeCurto      = "FIFA$SufixoAno"
            NomeCompleto   = "FIFA$SufixoAno"
            SubtituloThumb = "FIFA • CLASSIC & MODERN TOURNAMENTS"
            CorBadge       = @(18, 42, 94)
            CorDestaque    = @(244, 230, 0)
            PixelArt       = $false
            SeoKeywords    = "FIFA, FIFA Gameplay, FIFA World Cup, FIFA Classic, Partida Completa FIFA, Torneio FIFA, Futebol Gameplay, Skimboll2001"
            HashtagsBase   = "#FIFA #FIFAGameplay #WorldCup #skimboll2001 #FutebolVirtual"
            TagsBase       = @("FIFA", "FIFA Gameplay", "FIFA World Cup", "skimboll2001", "Futebol")
        }
    }

    $NomeCurto     = "ISS DELUXE • 16-BIT"
    $NomeCompleto  = "International Superstar Soccer Deluxe"
    $SubThumb      = "INTERNATIONAL CUP DELUXE • 16-BIT"
    $BoxArtBg      = "bg-boxart-issd-universal.png"
    $BoxTitleLines = @("INTERNATIONAL", "SUPERSTAR", "SOCCER")
    $ExtraSeo      = "International Superstar Soccer Deluxe, ISS Deluxe, ISSD, ninjaissd, angelo salles, international cup deluxe tournaments, Futebol 16-bit, Retro Gaming"
    $ExtraHash     = "#ISSDeluxe #ISSD #InternationalSuperstarSoccerDeluxe #ninjaissd #InternationalCupDeluxe #skimboll2001 #FutebolRetro #16Bit"
    $ExtraTags     = @("International Superstar Soccer Deluxe", "ISS Deluxe", "ISSD", "ninjaissd", "angelo salles", "international cup deluxe", "skimboll2001", "Futebol Retro", "16-bit")

    if ($Combined -match "(?i)gauch[aã]o|charmoso") {
        $NomeCurto     = "ISSD CHARMOSO GAUCHAO$SufixoAno"
        $NomeCompleto  = "ISSD Charmoso Gauchão$SufixoAno"
        $SubThumb      = "CAMPEONATO GAUCHO ROMHACK$SufixoAno • ISSD"
        $BoxArtBg      = "bg-boxart-charmoso-gauchao.png"
        $BoxTitleLines = @()
        $ExtraSeo     += ", ISSD Charmoso Gaucho, Campeonato Gaucho ISSD, Gauchao ROMHACK, Gremio, Internacional, Juventude, Caxias, Pelotas, Brasil de Pelotas, Inter-SM, Riograndense-SM, Gandense, Classico Rio-Nal, Rional"
        $ExtraHash    += " #CampeonatoGaucho #Gauchao #CharmosoGauchao #ROMHACK"
        $ExtraTags    += @("ISSD Charmoso Gaucho", "Campeonato Gaucho ISSD", "Gauchao ROMHACK")
    }
    elseif ($Combined -match "(?i)deutscher|fussball|alem[aã]o|bundesliga") {
        $NomeCurto     = "ISSD DEUTSCHER FUSSBALL$SufixoAno"
        $NomeCompleto  = "ISSD Deutscher Fussball$SufixoAno"
        $SubThumb      = "DEUTSCHER FUSSBALL ROMHACK$SufixoAno • ISSD"
        $BoxArtBg      = "bg-boxart-deutscher-fussball.png"
        $BoxTitleLines = @()
        $ExtraSeo     += ", ISSD Deutscher Fussball, Deutscher Fußball, Bundesliga Retro, Bundesliga 16-Bit, Fußball Klassiker, Retro Fußball Deutschland, DFB Pokal, 2. Bundesliga, FC Bayern München, Eintracht Frankfurt, VfL Wolfsburg, Tasmania Berlin, Fußballspiel, Tore, Highlights Deutsch, International Superstar Soccer Deluxe Deutsch"
        $ExtraHash    += " #DeutscherFussball #Bundesliga #Fussball #RetroFussball #Deutschland #ISSDDeutsch #ROMHACK"
        $ExtraTags    += @("ISSD Deutscher Fussball", "Deutscher Fussball", "Bundesliga Retro", "Fussball Deutschland", "Retro Fussball", "16-Bit Fussball", "ISSD Deutsch")
    }
    elseif ($Combined -match "(?i)champions\s*league|\bcl\s*2[0-9]\b") {
        $NomeCurto     = "ISSD CHAMPIONS LEAGUE$SufixoAno"
        $NomeCompleto  = "ISSD Champions League$SufixoAno"
        $SubThumb      = "CHAMPIONS LEAGUE ROMHACK$SufixoAno • ISSD"
        $BoxTitleLines = @("ISSD:", "CHAMPIONS", "LEAGUE", $(if ($AnoFinal) { $AnoFinal } else { "DELUXE" }))
        $ExtraSeo     += ", ISSD Champions League, Champions League ISSD, UEFA Champions League 16-bit, Champions League ROMHACK"
        $ExtraHash    += " #ChampionsLeague #ISSDChampionsLeague #ROMHACK"
        $ExtraTags    += @("ISSD Champions League", "Champions League ISSD", "Champions League ROMHACK")
    }
    elseif ($Combined -match "(?i)mundial\s*de\s*clubes|club\s*world\s*cup") {
        $NomeCurto     = "ISSD MUNDIAL DE CLUBES$SufixoAno"
        $NomeCompleto  = "ISSD Mundial de Clubes$SufixoAno"
        $SubThumb      = "MUNDIAL DE CLUBES ROMHACK$SufixoAno • ISSD"
        $BoxTitleLines = @("ISSD:", "MUNDIAL DE", "CLUBES", $(if ($AnoFinal) { $AnoFinal } else { "DELUXE" }))
        $ExtraSeo     += ", ISSD Mundial de Clubes, Club World Cup Deluxe, Mundial de Clubes ISSD, Angelo Salles Mundial, ROMHACK"
        $ExtraHash    += " #MundialDeClubes #ClubWorldCupDeluxe #ISSDMundial #ROMHACK"
        $ExtraTags    += @("ISSD Mundial de Clubes", "Club World Cup Deluxe", "Mundial de Clubes ISSD")
    }
    elseif ($Combined -match "(?i)world[\s_]*cup|copa[\s_]*do[\s_]*mundo|falconteam|falcon\s*team") {
        if (-not $AnoFinal) { $AnoFinal = "2026"; $SufixoAno = " 2026" }
        $NomeCurto     = "ISSD WORLD CUP$SufixoAno"
        $NomeCompleto  = "ISSD World Cup$SufixoAno"
        $SubThumb      = "WORLD CUP$SufixoAno ROMHACK (FALCON TEAM) • ISSD"
        $BoxArtBg      = "bg-boxart-world-cup-2026.png"
        $BoxTitleLines = @()
        $ExtraSeo     += ", ISSD World Cup 2026, World Cup 2026 International Superstar Soccer Deluxe, Copa do Mundo 2026 ISSD, Equipe Falcon, Falcon Team ROMHACK, Romhacking.net 9771, World Cup 2026 ROMHACK"
        $ExtraHash    += " #WorldCup2026 #CopaDoMundo2026 #ISSDWorldCup2026 #FalconTeam #EquipeFalcon #ROMHACK"
        $ExtraTags    += @("ISSD World Cup 2026", "World Cup 2026 ISSD", "Copa do Mundo 2026 ISSD", "Equipe Falcon", "Falcon Team")
    }
    elseif ($Combined -match "(?i)extended\s*brasil\s*popular|brasil\s*popular") {
        $NomeCurto     = "ISSD EXTENDED BRASIL$SufixoAno"
        $NomeCompleto  = "ISSD Extended Brasil Popular$SufixoAno"
        $SubThumb      = "EXTENDED BRASIL POPULAR$SufixoAno • ROMHACK"
        $BoxTitleLines = @("ISSD:", "BRASIL", "POPULAR", $(if ($AnoFinal) { $AnoFinal } else { "EXTENDED" }))
        $ExtraSeo     += ", ISSD Extended Brasil Popular, Campeonato Brasileiro ISSD Extended, Brasil Popular ROMHACK"
        $ExtraHash    += " #ISSDExtended #BrasilPopular #CampeonatoBrasileiro #ROMHACK"
        $ExtraTags    += @("ISSD Extended Brasil Popular", "ISSD Extended", "Brasil Popular ROMHACK")
    }
    elseif ($Combined -match "(?i)\bextended\b|deluxe_master") {
        $NomeCurto     = "ISSD EXTENDED$SufixoAno"
        $NomeCompleto  = "ISSD Extended$SufixoAno"
        $SubThumb      = "ISSD EXTENDED$SufixoAno • UPDATED NATIONAL TEAMS"
        $BoxArtBg      = "bg-boxart-issd-extended.png"
        $BoxTitleLines = @()
        $ExtraSeo     += ", ISSD Extended, International Superstar Soccer Deluxe Extended, ISSD Escalacoes Atualizadas, ISSD Selecoes Atualizadas, ISSD Deluxe Master, World National Teams"
        $ExtraHash    += " #ISSDExtended #InternationalSuperstarSoccerExtended #ROMHACK"
        $ExtraTags    += @("ISSD Extended", "ISS Deluxe Extended", "ISSD Atualizado")
    }
    elseif ($Combined -match "(?i)campeonato\s*brasileiro") {
        $NomeCurto     = "CAMPEONATO BRASILEIRO$SufixoAno"
        $NomeCompleto  = "ISSD Campeonato Brasileiro$SufixoAno"
        $SubThumb      = "ISSD CAMPEONATO BRASILEIRO$SufixoAno • 16-BIT"
        $BoxTitleLines = @("ISSD:", "CAMPEONATO", "BRASILEIRO", $(if ($AnoFinal) { $AnoFinal } else { "96" }))
        $ExtraSeo     += ", ISSD Campeonato Brasileiro$SufixoAno, Campeonato Brasileiro $AnoFinal, Forte e Campeao, Futebol Brasileiro 16-bit, Brasileirao Anos 90"
        $ExtraHash    += " #CampeonatoBrasileiro #Brasileirao$AnoFinal #ForteECampeao #ROMHACK"
        $ExtraTags    += @("ISSD Campeonato Brasileiro$SufixoAno", "Campeonato Brasileiro $AnoFinal", "Forte e Campeao")
    }
    elseif ($Combined -match "(?i)libertadores|\blb2020\b") {
        if (-not $AnoFinal) { $AnoFinal = "2020"; $SufixoAno = " 2020" }
        $NomeCurto     = "ISSD LIBERTADORES$SufixoAno"
        $NomeCompleto  = "ISSD Libertadores$SufixoAno"
        $SubThumb      = "COPA LIBERTADORES ROMHACK$SufixoAno • ISSD"
        $BoxArtBg      = "bg-boxart-futebol-brasileiro-2010.png"
        $BoxTitleLines = @()
        $ExtraSeo     += ", ISSD Libertadores$SufixoAno, Copa Libertadores$SufixoAno, Libertadores 16-bit, LB2020, Flamengo, Gremio, Maracana, Gabigol, Bruno Henrique, Arrascaeta, Everton Ribeiro, Futebol Sul-Americano, ROMHACK"
        $ExtraHash    += " #Libertadores$AnoFinal #ISSDLibertadores #CopaLibertadores #ROMHACK"
        $ExtraTags    += @("ISSD Libertadores$SufixoAno", "Copa Libertadores$SufixoAno", "Libertadores 16-bit", "LB2020")
    }
    elseif ($Combined -match "(?i)brasileir[aã]o") {
        $NomeCurto     = "ISSD BRASILEIRAO$SufixoAno"
        $NomeCompleto  = "ISSD Brasileirão$SufixoAno"
        $SubThumb      = "ISSD BRASILEIRAO$SufixoAno • 16-BIT"
        $BoxArtBg      = "bg-boxart-futebol-brasileiro-2010.png"
        $BoxTitleLines = @()
        $ExtraSeo     += ", ISSD Brasileirao$SufixoAno, Brasileirao$SufixoAno, Campeonato Brasileiro$SufixoAno, Flamengo, Fluminense, Fla-Flu, Gabigol, Arrascaeta, Marcelo, Fabio, Ayrton Lucas, Futebol Brasileiro 16-bit, ROMHACK"
        $ExtraHash    += " #Brasileirao$AnoFinal #ISSDBrasileirao #FutebolBrasileiro #ROMHACK"
        $ExtraTags    += @("ISSD Brasileirao$SufixoAno", "Brasileirao$SufixoAno", "Campeonato Brasileiro$SufixoAno", "ISS Deluxe Brasileirao")
    }
    elseif ($Combined -match "(?i)f[uú]t(?:e)?bol\s*brasileiro") {
        $NomeCurto     = "FUTEBOL BRASILEIRO$SufixoAno"
        $NomeCompleto  = "ISSD Futebol Brasileiro$SufixoAno"
        $SubThumb      = "ISSD FUTEBOL BRASILEIRO$SufixoAno • 16-BIT"
        if ($AnoFinal -eq "98") {
            $BoxArtBg      = "bg-boxart-futebol-brasileiro-98.png"
            $ExtraSeo     += ", ISSD Futebol Brasileiro 98, Futebol Brasileiro 98, Futbol Brasileiro 98, Cleber Machado, Narracao Cleber Machado, Brasil 97, America B, Ronaldo Fenomeno, Futebol Anos 90, ROMHACK"
            $ExtraHash    += " #FutebolBrasileiro98 #CleberMachado #Brasil97 #RonaldoFenomeno #ROMHACK"
            $ExtraTags    += @("ISSD Futebol Brasileiro 98", "Futebol Brasileiro 98", "Cleber Machado ISSD", "Brasil 97")
        } elseif ($AnoFinal -eq "2008") {
            $BoxArtBg      = "bg-boxart-futebol-brasileiro-2008.png"
            $ExtraSeo     += ", ISSD Futebol Brasileiro 2008, Futebol Brasileiro 2008, Futbol Brasileiro 2008, Cleber Machado, Narracao Cleber Machado, Brasileirao 2008, Campeonato Brasileiro 2008, ROMHACK"
            $ExtraHash    += " #FutebolBrasileiro2008 #Brasileirao2008 #CleberMachado #ROMHACK"
            $ExtraTags    += @("ISSD Futebol Brasileiro 2008", "Futebol Brasileiro 2008", "Brasileirao 2008", "Cleber Machado ISSD")
        } else {
            $BoxArtBg      = "bg-boxart-futebol-brasileiro-2010.png"
            $ExtraSeo     += ", ISSD Futebol Brasileiro$SufixoAno, Futebol Brasileiro $AnoFinal, Campeonato Brasileiro ISSD, Brasileirao, Futbol Brasileiro $AnoFinal, ROMHACK"
            $ExtraHash    += " #FutebolBrasileiro #FutebolBrasileiro$AnoFinal #Brasileirao #ROMHACK"
            $ExtraTags    += @("ISSD Futebol Brasileiro$SufixoAno", "Futebol Brasileiro $AnoFinal", "Campeonato Brasileiro ISSD")
        }
        $BoxTitleLines = @()
    }
    elseif ($Combined -match "(?i)f[uú]t(?:e)?bol\s*argentino|campeonato\s*argentino") {
        $NomeCurto     = "FUTBOL ARGENTINO$SufixoAno"
        $NomeCompleto  = "ISSD Fútbol Argentino$SufixoAno"
        $SubThumb      = "ISSD FUTBOL ARGENTINO$SufixoAno • 16-BIT"
        $BoxArtBg      = "bg-boxart-futbol-argentino-96.png"
        $BoxTitleLines = @()
        $ExtraSeo     += ", ISSD Futbol Argentino$SufixoAno, Futbol Argentino $AnoFinal, Campeonato Argentino ISSD, River Plate, Boca Juniors, Superliga Argentina, ROMHACK"
        $ExtraHash    += " #FutbolArgentino #FutbolArgentino$AnoFinal #RiverPlate #ROMHACK"
        $ExtraTags    += @("ISSD Futbol Argentino$SufixoAno", "Futbol Argentino $AnoFinal", "Campeonato Argentino ISSD")
    }
    elseif ($Combined -match "(?i)ronaldinho") {
        $NomeCurto     = "RONALDINHO SOCCER$SufixoAno"
        $NomeCompleto  = "ISSD Ronaldinho Soccer$SufixoAno"
        $SubThumb      = "ISSD RONALDINHO SOCCER$SufixoAno • 16-BIT"
        $BoxTitleLines = @("ISSD:", "RONALDINHO", "SOCCER", $(if ($AnoFinal) { $AnoFinal } else { "99" }))
        $ExtraSeo     += ", ISSD Ronaldinho Soccer$SufixoAno, Ronaldinho Soccer $AnoFinal, Ronaldinho Campeonato Brasileiro, Futebol 16-bit"
        $ExtraHash    += " #RonaldinhoSoccer #RonaldinhoSoccer$AnoFinal #ISSD #ROMHACK"
        $ExtraTags    += @("ISSD Ronaldinho Soccer$SufixoAno", "Ronaldinho Soccer $AnoFinal", "Ronaldinho Soccer")
    }

    return @{
        Key            = "ISSD"
        NomeCurto      = $NomeCurto
        NomeCompleto   = $NomeCompleto
        SubtituloThumb = $SubThumb
        BoxArtBg       = $BoxArtBg
        BoxTitleLines  = $BoxTitleLines
        CorBadge       = @(210, 29, 29)
        CorDestaque    = @(244, 230, 0)
        PixelArt       = $true
        SeoKeywords    = $ExtraSeo
        HashtagsBase   = $ExtraHash
        TagsBase       = $ExtraTags
    }
}

$IssdTeamKeywords = @{
    "China"           = "China, Sun Hao, Liu Kun, Luo Ning, Selecao Chinesa, Team China, ISSD Extended"
    "Islandia"        = "Iceland, Islandia, Magnus, Bjarni, Selecao Islandesa, ISSD Extended"
    "Brasil"          = "Brazil, Allejo, Gomez, Beranco, Pardilla, Ferreira, Cicero, Roca, Santos, Silva, Ronaldo, Rivaldo, Roberto Carlos"
    "Brasil99"        = "Brazil 1999, Brasil 99, Ronaldo, Rivaldo, Christian, Roberto Carlos, Cafu, Dida, Emerson, Ze Roberto"
    "Brasil97"        = "Brasil 97, Brazil 1997, Selecao Brasileira 97, Ronaldo, Ronaldo Fenomeno, Cafu, Roberto Carlos, Dunga, Giovanni, Juninho, Savio, Ze Elias, Marcio Santos, Antonio Carlos, Cleber Machado, Futebol Brasileiro 98"
    "AmericaB"        = "America B, Selecao das Americas B, Americas All-Star, All Stars Americas, Ariel Ortega, Faustino Asprilla, Alexi Lalas, Futebol Brasileiro 98, Cleber Machado, ISSD"
    "Franca98"        = "France 1998, Franca 98, Zidane, Deschamps, Henry, Trezeguet, Barthez, Blanc, Thuram, Petit, Vieira"
    "Alemanha"        = "Germany, Deutschland, Deutsche Nationalmannschaft, DFB, Fußball, Retro Fußball, Länderspiel, Weltmeister, Kolle, Sieke, Kuhnert, Klahold, Guenther, Kleimann, Stranz, Bock, Lachmann, Schmiedl, Gibhardt, Frohlich, ISSD Deutsch"
    "Germany"            = "Germany, Deutschland, Deutsche Nationalmannschaft, DFB, Fußball, Retro Fußball, Länderspiel, Weltmeister, Sieke, Kolle, Frohlich, Kuhnert, Klahold, Guenther, Kleimann, Stranz, Bock, German National Team, ISSD Deutsch"
    "TasmaniaBerlin"     = "Tasmania Berlin, SV Tasmania Berlin, SC Tasmania 1900 Berlin, Berlin Neukolln, Bundesliga Kultklub, Bundesliga 1965/66, Deutscher Fussball, Retro Fussball Deutschland"
    "VfLWolfsburg"       = "VfL Wolfsburg, Wolfsburg, Die Wolfe, Volkswagen Arena, Niedersachsen, Bundesliga, Deutscher Fussball, Retro Fussball Deutschland, Eintracht Frankfurt vs Wolfsburg"
    "FCBayernMunchen"    = "FC Bayern Munchen, Bayern Munchen, Bayern Munich, Rekordmeister, Allianz Arena, Mia San Mia, Serge Gnabry, Karl, Bundesliga, Deutscher Fussball, Retro Fussball"
    "RepublicaTcheca" = "Czech Republic, Czech, Blazek, Nedved, Poborsky, Berger, Koller, Smicer"
    "Japao"           = "Japan, Fujimoto, Paz, Hasebe, Takeda, Moriyama, Sato, Kojima, Blue Samurai"
    "Italia"          = "Italy, Galfano, Carboni, Premoli, Pagani, Rossi, Conti, Azzurra"
    "Argentina"       = "Argentina, Capitale, Redonda, Fuerte, Ayala, Galvez, Albiceleste"
    "Inglaterra"      = "England, Milner, Wright, Bruce, Clarke, Baker"
    "Holanda"         = "Netherlands, Holland, Van Wijk, Rijkaard, De Vries, Koppers"
    "Franca"          = "France, Dubois, Moreau, Girard, Blanc, Laurent"
    "BayernDeMunique" = "Bayern Munchen, Bayern Munich, Harry Kane, Goretzka, Alphonso Davies, Urbig, Musiala, Kimmich"
    "BorussiaDortmund"= "Borussia Dortmund, BVB, Ryerson, Der Klassiker, Bundesliga, Champions League"
    "InterSM"            = "Inter de Santa Maria, Inter-SM, Internacional de Santa Maria, Alvirrubro, Baixada Melancólica, Santa Maria RS, Classico Rio-Nal, Rional"
    "Gandense"           = "Riograndense-SM, Riograndense de Santa Maria, Gandense, Periquito da Estacao, Eucaliptos, Santa Maria RS, Classico Rio-Nal, Rional, Ceninha, G Gross"
    "RiograndenseSM"     = "Riograndense-SM, Riograndense de Santa Maria, Gandense, Periquito da Estacao, Eucaliptos, Santa Maria RS, Classico Rio-Nal, Rional"
    "EintrachtFrankfurt" = "Eintracht Frankfurt, SGE, Die Adler, Waldstadion, Deutsche Bank Park, Frankfurt am Main, Hessen, Burkardt, Can Uzun, Ebnoutalib, Aseko, Bundesliga, Deutscher Fussball, Retro Fussball"
    "VFL1899Osnabruck"   = "VfL 1899 Osnabruck, VfL Osnabruck, Die Lila-Weissen, Bremer Brucke, Niedersachsen, Sauter, Jacobsen, Beck, Deutscher Fussball"
    "Antarctica"         = "Antarctica, Antarct, Antarctic National Team, South Pole Football, McMurdo, Rothera, Esperanza Base, Hawker, Solberg, Sarmien, Calder, ISSD Extended"
    "Antartida"          = "Antarctica, Antarct, Antarctic National Team, South Pole Football, Hawker, Solberg, Sarmien, Calder, ISSD Extended"
    "Panama"             = "Panama, Selecao do Panama, Seleccion de Panama, Los Canaleros, La Marea Roja, FEPAFUT, Concacaf, Estadio Rommel Fernandez, Tejada, Gaitan, Serrano, ISSD Extended"
    "UAE"                = "UAE, United Arab Emirates, Emirados Arabes Unidos, Al Abyad, The Whites, UAEFA, Zayed Sports City, Abu Dhabi, Dubai, Hamadi, Shamsi, AFC Asian Cup, World Cup 1990, ISSD Extended"
    "EmiradosArabes"     = "UAE, United Arab Emirates, Emirados Arabes Unidos, Al Abyad, The Whites, UAEFA, Zayed Sports City, Abu Dhabi, Dubai, Hamadi, Shamsi, ISSD Extended"
    "Barcelona"          = "FC Barcelona, Barcelona, Barca, Blaugrana, Camp Nou, Catalunha, David Villa, Iniesta, Messi, Xavi, Guardiola, Barcelona 2010"
    "Internacional"      = "Sport Club Internacional, Internacional, Inter-RS, Colorado, Beira-Rio, Porto Alegre, Tinga, Alecsandro, Leandro Damiao, Derley, D'Alessandro, Gre-Nal, Libertadores 2010"
    "Gremio"             = "Gremio, Gremio FBPA, Imortal Tricolor, Tricolor Gaucho, Estadio Olimpico, Arena do Gremio, Porto Alegre, Fabio Rochemback, Classico Gre-Nal, Grenal"
    "RiverPlate"         = "Club Atletico River Plate, River Plate, Los Millonarios, La Banda Roja, Estadio Monumental, Buenos Aires, Enzo Francescoli, Hernan Diaz, Roberto Monserrat, Ortega, Crespo, Libertadores 1996"
    "Flamengo"           = "Clube de Regatas do Flamengo, Flamengo, Mengao, Rubro-Negro, Maracana, Rio de Janeiro, Gabigol, Ayrton Lucas, Arrascaeta, Everton Ribeiro, David Luiz, Romario, Fla-Flu, Brasileirao 2023, Futebol Brasileiro, ISSD"
    "Fluminense"         = "Fluminense Football Club, Fluminense, Tricolor das Laranjeiras, Fluzao, Maracana, Rio de Janeiro, Fabio, Marcelo, Keno, Manoel, Cano, Fla-Flu, Brasileirao 2023, ISSD"
    "Santos"             = "Santos Futebol Clube, Santos, Peixe, Alvinegro Praiano, Vila Belmiro, Santos SP, Neymar, Neymar Jr, Paulo Henrique Ganso, Arouca, Borges, Durval, Para, Possebon, Alan Patrick, Classico Alvinegro, Libertadores 2011, Futebol Brasileiro 2011"
    "Corinthians"        = "Sport Club Corinthians Paulista, Corinthians, Timao, Todo Poderoso Timao, Parque Sao Jorge, Pacaembu, Neo Quimica Arena, Sao Paulo SP, Guerrero, Paolo Guerrero, Ronaldo, Danilo, Jorge Henrique, Cassio, Chicao, Ralf, Alex, Alessandro, Fabio Santos, Adriano Imperador, Derby Paulista, Futebol Brasileiro 2012"
    "Palmeiras"          = "Sociedade Esportiva Palmeiras, Palmeiras, Verdao, Alviverde Imponente, Parque Antarctica, Allianz Parque, Sao Paulo SP, Derby Paulista, Futebol Brasileiro 2012, ISSD"
    "RosarioCentral"     = "Club Atletico Rosario Central, Rosario Central, Los Canallas, Gigante de Arroyito, Rosario, Argentina, Boasso, Loeschbor, Diaz, Futbol Argentino 96, ISSD"
    "Independiente"      = "Club Atletico Independiente, Independiente, El Rojo, Rey de Copas, Avellaneda, Estadio Libertadores de America, Albeiro Usuriaga, Molina, Guerrero, Classico de Avellaneda, Futbol Argentino 96"
    "Racing"             = "Racing Club de Avellaneda, Racing Club, La Academia, El Cilindro, Presidente Peron, Avellaneda, Esteban Fuertes, Brusco, Classico de Avellaneda, Futbol Argentino 96"
    "Sport"              = "Sport Club do Recife, Sport Recife, Leao da Ilha, Ilha do Retiro, Recife, Pernambuco, Enilton, Igor, Copa do Brasil 2008, Brasileirao 2008, Futebol Brasileiro 2008"
    "Estonia"            = "Estonia, Selecao da Estonia, Eesti Jalgpallikoondis, Sinisargid, Tallinn, A. Le Coq Arena, Jorvik, Farsten, ISSD Extended"
    "Uruguay"            = "Uruguay, Uruguai, La Celeste, Seleccion Uruguaya, AUF, Estadio Centenario, Montevideo, F. Valverde, D. Nunez, Darwin Nunez, Federico Valverde, World Cup 2026"
    "Uruguai"            = "Uruguay, Uruguai, La Celeste, Seleccion Uruguaya, AUF, Estadio Centenario, Montevideo, F. Valverde, D. Nunez, Darwin Nunez, Federico Valverde, World Cup 2026"
    "Israel"             = "Israel, Selecao de Israel, Israel National Team, Nivheret Yisrael, IFA, The Blue and Whites, Bloomfield Stadium, Teddy Stadium, Omrani, Talmon, Nadron, ISSD Extended"
}

$IssdTeamProfiles = @{
    "Barcelona"          = "FC BARCELONA (Blaugrana - Catalunha, Espanha): Fundado em 1899 e mandando seus jogos no lendario Camp Nou, o Barcelona de 2010 e lembrado como um dos maiores esquadroes da historia do futebol mundial (multicampeao espanhol, europeu e mundial). Na partida pelo ISSD Futebol Brasileiro 2010, veste seu tradicional manto azul-grená e conta com craques como Andres Iniesta (camisa 8) e David Villa (autor do primeiro gol da partida no 1o tempo)."
    "Internacional"      = "SPORT CLUB INTERNACIONAL (Colorado / Clube do Povo - Porto Alegre-RS): Fundado em 4 de abril de 1909 e sediado no Estadio Beira-Rio, o Internacional e campeao mundial (2006), bicampeao da Libertadores (2006 e 2010), tricampeao brasileiro e campeao da Copa Sul-Americana de 2008. Vestindo seu classico manto vermelho e branco, brilha tanto em 2008 (com Nilmar, Alex camisa 10 e Gil, virando sobre o Sport com 20 chutes a gol) quanto em 2010 (com Tinga, Alecsandro e Leandro Damiao)."
    "Sport"              = "SPORT CLUB DO RECIFE (Leao da Ilha - Recife-PE): Fundado em 13 de maio de 1905 e mandando suas partidas na vibrante Ilha do Retiro, o Sport e um dos maiores clubes do Nordeste, campeao brasileiro de 1987 e campeao da Copa do Brasil exatamente em 2008! Vestindo suas tradicionais listras horizontais rubro-negras, abre o placar contra o Internacional com Enilton no ISSD Futebol Brasileiro 2008 (Narracao Cleber Machado)."
    "Flamengo"           = "CLUBE DE REGATAS DO FLAMENGO (Mengao / Rubro-Negro - Rio de Janeiro-RJ): Fundado em 17 de novembro de 1895 e casa da maior torcida do Brasil no lendario Maracana, o Flamengo e multicampeao brasileiro, da Copa do Brasil, tricampeao da Libertadores e campeao mundial (1981). Vestindo seu tradicional manto rubro-negro em listras horizontais, brilha tanto nos elencos classicos dos anos 90/2010 quanto na versao ISSD Brasileirao 2023 (com Gabigol, Arrascaeta, Everton Ribeiro, Ayrton Lucas, David Luiz e Fabricio Bruno)."
    "Fluminense"         = "FLUMINENSE FOOTBALL CLUB (Tricolor das Laranjeiras / Fluzao - Rio de Janeiro-RJ): Fundado em 21 de julho de 1902 nas Laranjeiras e mandando seus grandes classicos no Maracana, o Fluminense veste suas iconicas listras verticais em grena, verde e branco. Tetracampeao brasileiro, campeao da Copa do Brasil (2007) e campeao da Copa Libertadores em 2023, protagoniza com o Flamengo o lendario Classico Fla-Flu com nomes como Fabio, Marcelo, Keno, Manoel e Marrony."
    "Santos"             = "SANTOS FUTEBOL CLUBE (Peixe / Alvinegro Praiano - Santos-SP): Fundado em 14 de abril de 1912 e sediado na lendaria Vila Belmiro (Urbano Caldeira), o Santos veste seu tradicional uniforme todo branco e e um dos clubes mais vitoriosos do futebol mundial — bicampeao mundial, tricampeao da Libertadores (incluindo o esquadrao magico de 2011!) e octacampeao brasileiro. No ISSD Futebol Brasileiro 2011, entra em campo com o lendario elenco liderado por Neymar (camisa 11), Paulo Henrique Ganso, Arouca, Borges, Durval, Para, Possebon e Alan Patrick."
    "Corinthians"        = "SPORT CLUB CORINTHIANS PAULISTA (Timao / Alvinegro do Parque Sao Jorge - Sao Paulo-SP): Fundado em 1o de setembro de 1910 no Bom Retiro, o Corinthians e bicampeao mundial (2000 e 2012), campeao invicto da Copa Libertadores (2012) e heptacampeao brasileiro. Vestindo tradicionalmente branco e preto, protagoniza grandes classicos paulistas com craques como Paolo Guerrero, Alex, Jorge Henrique, Danilo, Chicao, Ralf, Alessandro, Fabio Santos, Cassio e Adriano Imperador."
    "Palmeiras"          = "SOCIEDADE ESPORTIVA PALMEIRAS (Verdao / Alviverde Imponente - Sao Paulo-SP): Fundado em 26 de agosto de 1914 por imigrantes italianos (Palestra Italia) e sediado no Parque Antarctica / Allianz Parque, o Palmeiras veste seu tradicional manto verde e branco, sendo o maior campeao brasileiro e tricampeao da Copa Libertadores, alem de campeao da Copa do Brasil de 2012, protagonizando com o Corinthians o historico Derby Paulista."
    "RosarioCentral"     = "CLUB ATLETICO ROSARIO CENTRAL (Los Canallas - Rosario, Argentina): Fundado em 24 de dezembro de 1889 na cidade de Rosario e sediado no fervente Gigante de Arroyito, o Rosario Central veste suas classicas listras verticais em azul e amarelo, e multicampeao argentino e campeao da Copa Conmebol de 1995. No ISSD Futbol Argentino 96, da trabalho ao Flamengo com dois gols de Boasso (MF #9) ainda no 1o tempo."
    "Independiente"      = "CLUB ATLETICO INDEPENDIENTE (El Rojo / Rey de Copas - Avellaneda, Argentina): Fundado em 1o de janeiro de 1905 em Avellaneda (Grande Buenos Aires) e sediado no Estadio Libertadores de America, o Independiente e o maior campeao da historia da Copa Libertadores (7 titulos) e bicampeao mundial. No Classico de Avellaneda pelo ISSD Futbol Argentino 96, protagoniza um massacre historico de 6 a 1 sobre o Racing com 33 finalizacoes, puxado por um poker (4 gols!) do colombiano Albeiro 'El Palomo' Usuriaga, alem de gols de Molina e Guerrero."
    "Racing"             = "RACING CLUB DE AVELLANEDA (La Academia - Avellaneda, Argentina): Fundado em 25 de marco de 1903 e sediado no historico Estadio Presidente Peron ('El Cilindro'), a poucos metros do rival Independiente, o Racing veste azul celeste e branco, foi o primeiro clube argentino campeao mundial (1967) e campeao da Supercopa Sul-Americana. No Classico de Avellaneda pelo ISSD Futbol Argentino 96, conta com Esteban Fuertes (FW #11, autor do gol de honra) e o defensor Brusco."
    "Gremio"             = "GREMIO FOOT-BALL PORTO ALEGRENSE (Imortal Tricolor - Porto Alegre-RS): Fundado em 15 de setembro de 1903 em Porto Alegre, o Gremio (Tricampeao da Libertadores, Campeao Mundial em 1983 e Pentacampeao da Copa do Brasil) veste suas tradicionais listras verticais em azul celeste, preto e branco e protagoniza com o Internacional o lendario Classico Gre-Nal. Na partida pelo ISSD Futebol Brasileiro 2010, conta com o meio-campista Fabio Rochemback (camisa 8) e finaliza 12 vezes ao gol."
    "RiverPlate"         = "CLUB ATLETICO RIVER PLATE (Los Millonarios / La Banda Roja - Buenos Aires, Argentina): Fundado em 25 de maio de 1901 e mandando seus jogos no historico Estadio Monumental de Nunez, o River Plate e o maior campeao do Campeonato Argentino e tetracampeao da Libertadores (incluindo o lendario titulo de 1996!). No ISSD Futbol Argentino 96, veste sua iconica camisa branca com a faixa diagonal vermelha e conta com lendas como o Principe Enzo Francescoli (camisa 10), Roberto 'El Diablo' Monserrat (camisa 8) e Hernan Diaz (camisa 2)."
    "Estonia"            = "ESTONIA (Eesti Jalgpallikoondis - Sinisargid / The Blueshirts): Fundada em 1921 (EJL) e sediada em Tallinn (A. Le Coq Arena), a Selecao da Estonia representa o pais baltico com as tradicionais cores azul, preto e branco de sua bandeira nacional. Estreando como selecao expandida no projeto ISSD Extended, a equipe estoniana entra em campo liderada pelo atacante Jorvik (camisa 10) e pelo meio-campista Farsten (camisa 6), somando 6 finalizacoes diante da Selecao Alema."
    "UAE"                = "UAE / EMIRADOS ARABES UNIDOS (United Arab Emirates - Al Abyad / The Whites): Fundada em 1971 (UAEFA) e sediada em Abu Dhabi e Dubai (mandando jogos historicos no Zayed Sports City Stadium), a selecao dos Emirados Arabes Unidos veste tradicionalmente branco e vermelho (com as cores pan-arabes vermelho, verde, branco e preto na bandeira). Participante da Copa do Mundo de 1990 (onde enfrentou justamente a Alemanha na fase de grupos!), vice-campea da Copa da Asia da AFC (1996) e bicampea da Copa do Golfo (2007 e 2013), conta no ISSD Extended com jogadores como Hamadi (camisa 5) e Shamsi (camisa 8)."
    "Alemanha"           = "ALEMANHA (Deutschland / Die Nationalmannschaft - DFB): Tetracampea da Copa do Mundo (1954, 1974, 1990 e 2014) e tricampea da Eurocopa (1972, 1980 e 1996), a Selecao Alema veste sua lendaria camisa branca com detalhes em preto, vermelho e dourado. No International Superstar Soccer Deluxe (ISSD Extended), e uma das selecoes mais poderosas do jogo, comandada pelos classicos craques 16-bit Sieke (camisa 11), Kolle, Klahold (camisa 5), Rilke (camisa 15) e Kuhnert, empilhando 30 finalizacoes na partida sob chuva."
    "Panama"             = "PANAMA (Seleccion de Futbol de Panama - Los Canaleros / La Marea Roja): Fundada em 1937 (FEPAFUT) e sediada na Cidade do Panama, a selecao panamenha manda seus jogos no historico Estadio Rommel Fernandez e veste seu vibrante uniforme vermelho ('La Marea Roja') com detalhes em azul e branco. Grande forca emergente da CONCACAF (vice-campea da Copa Ouro em 2005, 2013 e 2023 e participante da Copa do Mundo de 2018), conta no ISSD Extended com destaques como o zagueiro/artilheiro Tejada, o meia Gaitan (camisa 7) e Serrano."
    "Germany"            = "GERMANY / ALEMANHA (Die Nationalmannschaft - DFB): Tetracampea da Copa do Mundo (1954, 1974, 1990 e 2014) e tricampea da Eurocopa (1972, 1980 e 1996) | Four-time World Cup champions and three-time European champions. Na ROMHACK World Cup 2026 da Equipe Falcon (Falcon Team), a Alemanha entra em campo com elenco atualizado liderado por Florian Wirtz (MF #17, autor do 2o gol no fim do 1o tempo), Nick Woltemade (autor do 1o gol logo aos 0:13 do 1oT), Deniz Undav (FW #9) e Leroy Sane (MF #19), finalizando 17 vezes para vencer o Uruguai por 2 a 0. Ja no ISSD Extended, e liderada pelos classicos craques 16-bit Sieke (FW #11), Kuhnert (FW #9) e Bock (MF #7)."
    "Uruguay"            = "URUGUAY / URUGUAI (La Celeste - AUF): Fundada em 1900 e sediada no lendario Estadio Centenario em Montevideu, a Selecao Uruguaia e tetracampea mundial reconhecida (Olimpiadas de 1924 e 1928 + Copas do Mundo de 1930 e 1950) e 15 vezes campea da Copa America, vestindo sua iconica camisa azul celeste ('La Celeste') com calcao preto. Na ROMHACK World Cup 2026 da Equipe Falcon (Falcon Team), conta com estrelas atuais como Federico Valverde (MF #8) e Darwin Nunez (FW #9), pressionando com 13 finalizacoes e 10 faltas sofridas diante da Alemanha."
    "Uruguai"            = "URUGUAI / URUGUAY (La Celeste - AUF): Fundada em 1900 e sediada no lendario Estadio Centenario em Montevideu, a Selecao Uruguaia e tetracampea mundial reconhecida (Olimpiadas de 1924 e 1928 + Copas do Mundo de 1930 e 1950) e 15 vezes campea da Copa America, vestindo sua iconica camisa azul celeste ('La Celeste') com calcao preto. Na ROMHACK World Cup 2026 da Equipe Falcon (Falcon Team), conta com estrelas atuais como Federico Valverde (MF #8) e Darwin Nunez (FW #9), pressionando com 13 finalizacoes diante da Alemanha."
    "Israel"             = "ISRAEL (Nivheret Yisrael / The Blue and Whites - IFA): Fundada em 1928 e mandando suas partidas em estadios como o Teddy Stadium (Jerusalem), Sammy Ofer Stadium (Haifa) e Bloomfield Stadium (Tel Aviv), a Selecao de Israel veste tradicionalmente azul e branco. Campea da Copa da Asia em 1964 e participante da Copa do Mundo de 1970, integra o catalogo expandido do ISSD Extended com jogadores como Omrani (FW #11), Nadron (MF #7) e o defensor Talmon (DF #5)."
    "Brasil97"           = "BRASIL 97 (Selecao Brasileira de 1997 - Canarinho / Pentacampea Mundial): Sediada no Rio de Janeiro (CBF) e dona da lendaria camisa amarela com calcao azul e meiao branco, a Selecao Brasileira de 1997 foi campea da Copa America e da Copa das Confederacoes daquele ano, embalada pela genialidade de Ronaldo Fenomeno (camisa 9, melhor jogador do mundo). No ISSD Futebol Brasileiro 98 (Narracao Cleber Machado), o Brasil 97 entra em campo com Cafu, Antonio Carlos, Marcio Santos, Roberto Carlos, Dunga, Ze Elias, Giovanni, Ronaldo, Juninho e Savio, bombardeando com 20 finalizacoes e virando o placar para 2 a 1 com dois gols de Ronaldo (1oT 4:17 e 2oT 2:07) mesmo com um jogador expulso!"
    "AmericaB"           = "AMERICA B (Selecao de Estrelas das Americas B - All-Star Team): Equipe especial de estrelas do continente americano presente na classica ROMHACK ISSD Futebol Brasileiro 98 (Narracao Cleber Machado). Vestindo seu marcante uniforme todo preto com detalhes em rosa/magenta e escudo verde e branco, reune craques lendarios das Americas dos anos 90 como o argentino Ariel Ortega (autor do primeiro gol da partida logo aos 0:50 do 1o tempo), o atacante colombiano Faustino Asprilla (FW #10) e o zagueiro norte-americano Alexi Lalas (DF #2)."
    "Antarctica"         = "ANTARCTICA (Antarctic Selection / Polar Continent XI): Representing the southernmost continent on Earth in ISSD Extended, wearing icy polar blue and white with the white continent silhouette flag. Drawing inspiration from real-life matches played by scientific research stations across the Antarctic ice (such as McMurdo, Rothera, and Esperanza Base), Antarctica features players like Hawker (MF #7), Solberg (DF #4), Sarmien, and Calder, firing 14 shots and scoring 3 goals in a thrilling 10-goal snow match."
    "EintrachtFrankfurt" = "EINTRACHT FRANKFURT: Fundado em 1899 em Frankfurt am Main (Hessen, Alemanha), o Eintracht Frankfurt (conhecido como 'Die Adler' - As Aguias - ou pela sigla SGE) manda seus jogos no tradicional Waldstadion (Deutsche Bank Park) e veste vermelho, preto e branco. E um dos clubes mais historicos da Alemanha, campeao alemao (1959), pentacampeao da Copa da Alemanha (DFB-Pokal) e bicampeao da Copa da UEFA / Europa League (1980 e 2022). Na partida, destaca-se com jogadores como Burkardt, Can Uzun e Ebnoutalib."
    "VFL1899Osnabruck"   = "VFL 1899 OSNABRUCK: Fundado em 17 de abril de 1899 na cidade de Osnabruck (Baixa Saxonia / Niedersachsen), o VfL 1899 Osnabruck e conhecido em toda a Alemanha como 'Die Lila-Weissen' (Os Lilas e Brancos) por seu iconico uniforme roxo e branco. Manda suas partidas no lendario estadio Bremer Brucke, famoso pela atmosfera vibrante de sua torcida. Na partida, conta com nomes como o goleiro Sauter, o meio-campista Jacobsen e Beck."
    "InterSM"            = "INTER-SM (Esporte Clube Internacional de Santa Maria): Fundado em 1928 no coracao do Rio Grande do Sul, o Alvirrubro da Baixada Melancolica (Estadio Presidente Vargas) e um dos clubes mais tradicionais do interior gaucho, protagonista do historico Classico Rio-Nal."
    "Gandense"           = "GANDENSE / RIOGRANDENSE-SM (Riograndense Futebol Clube): Fundado em 1912 em Santa Maria-RS, o tradicional 'Periquito da Estacao' manda seus jogos no Estadio dos Eucaliptos, vestindo verde, vermelho e amarelo, e faz com o Inter-SM o centenario Classico Rio-Nal."
    "GandenseRiograndenseSM" = "GANDENSE / RIOGRANDENSE-SM (Riograndense Futebol Clube): Fundado em 1912 em Santa Maria-RS, o tradicional 'Periquito da Estacao' manda seus jogos no Estadio dos Eucaliptos, vestindo verde, vermelho e amarelo, e faz com o Inter-SM o centenario Classico Rio-Nal."
    "BayernDeMunique"    = "FC BAYERN MUNCHEN / BAYERN DE MUNIQUE (Der Rekordmeister - Munchen, Bayern): Fundado em 1900 em Munique e sediado na Allianz Arena ('Mia san mia'), e o maior campeao da historia da Bundesliga e hexacampeao europeu. | Der deutsche Rekordmeister aus Munchen dominiert in ISSD Deutscher Fussball 2026-27 mit 48 Torschussen gegen Tasmania Berlin (u.a. Tore durch Serge Gnabry und Karl)!"
    "FCBayernMunchen"    = "FC BAYERN MUNCHEN / BAYERN DE MUNIQUE (Der Rekordmeister - Munchen, Bayern): Fundado em 1900 em Munique e sediado na Allianz Arena ('Mia san mia'), e o maior campeao da historia da Bundesliga e hexacampeao europeu. | Der deutsche Rekordmeister aus Munchen dominiert in ISSD Deutscher Fussball 2026-27 mit 48 Torschussen gegen Tasmania Berlin (u.a. Tore durch Serge Gnabry und Karl)!"
    "TasmaniaBerlin"     = "TASMANIA BERLIN (SV Tasmania Berlin / SC Tasmania 1900 Berlin - Neukolln, Berlin): Fundado em 1900 no bairro de Neukolln, em Berlim, o Tasmania e um dos clubes cult mais folcloricos da historia do futebol alemao, eternizado por sua historica participacao na Bundesliga de 1965/66. | Kultklub aus Berlin-Neukolln in blau-weiss, weltberuhmt aus der Bundesliga-Saison 1965/66, hier im Duell gegen den FC Bayern in ISSD Deutscher Fussball 2026-27."
    "VfLWolfsburg"       = "VFL WOLFSBURG (Die Wolfe - Wolfsburg, Niedersachsen): Fundado em 12 de setembro de 1945 na Baixa Saxonia e mandando seus jogos na Volkswagen Arena vestindo verde e branco, o Wolfsburg e campeao da Bundesliga (2008/09) e da DFB-Pokal (2015). | Die Wolfe aus der Autostadt Wolfsburg (Deutscher Meister 2009, DFB-Pokalsieger 2015) treten im Bundesliga-Duell gegen Eintracht Frankfurt an."
    "BorussiaDortmund"   = "BORUSSIA DORTMUND (BVB 09): Fundado em 1909 na regiao do Ruhr, famoso pela Muralha Amarela do Signal Iduna Park (Westfalenstadion), multicampeao alemao e campeao europeu em 1997."
}

function Resolve-TargetVideo([string]$InputPath) {
    if ($InputPath -and (Test-Path -LiteralPath $InputPath)) {
        return (Get-Item -LiteralPath (Resolve-Path -LiteralPath $InputPath).Path)
    }
    $Latest = Get-ChildItem -Path "$VideosDir\*", (Join-Path $PSScriptRoot "..\*") -Include "*.mkv", "*.mp4" -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1
    if (-not $Latest) {
        throw "Nenhum arquivo de video (.mkv ou .mp4) encontrado na pasta 'videos/' ou na raiz."
    }
    return $Latest
}

function Find-Ffmpeg {
    $cmd = Get-Command "ffmpeg" -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $wingetPath = Get-ChildItem -Path "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Filter "ffmpeg.exe" -Recurse -ErrorAction SilentlyContinue |
        Select-Object -ExpandProperty FullName -First 1
    if ($wingetPath) { return $wingetPath }
    throw "ffmpeg nao encontrado. Instale com: winget install Gyan.FFmpeg"
}

function Optimize-VideoForYouTube {
    param(
        [System.IO.FileInfo]$InputVideo,
        [string]$TargetQuality = "1440p"
    )
    if ($TargetQuality -eq "Original" -or $InputVideo.Name -match "_(1440p|1080p)60_HD\.mp4$") {
        return $InputVideo
    }

    $FfmpegExe = Find-Ffmpeg
    $OldEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $ProbeOut = (& $FfmpegExe -i $InputVideo.FullName 2>&1 | Out-String)
    $ErrorActionPreference = $OldEap
    $Width = 0; $Height = 0
    if ($ProbeOut -match "Stream #\d+:\d+.*Video:.*,\s*(\d+)x(\d+)") {
        $Width  = [int]$Matches[1]
        $Height = [int]$Matches[2]
    }

    # Se o video ja estiver em 1080p ou superior, nao precisa recodificar
    if ($Height -ge 1080) {
        Write-Host "Video ja esta em alta resolucao (${Width}x${Height}). Mantendo arquivo original." -ForegroundColor Green
        return $InputVideo
    }

    $OutRes = if ($TargetQuality -eq "1440p") { "2560:1440" } else { "1920:1080" }
    $OutFileName = "$($InputVideo.BaseName)_${TargetQuality}60_HD.mp4"
    $OutFilePath = Join-Path $InputVideo.DirectoryName $OutFileName

    if (Test-Path -LiteralPath $OutFilePath) {
        $Existing = Get-Item -LiteralPath $OutFilePath
        if ($Existing.Length -gt 10MB) {
            Write-Host "Arquivo otimizado em ${TargetQuality}60 ja existe: $($Existing.Name) ($([math]::Round($Existing.Length / 1MB, 2)) MB)" -ForegroundColor Green
            return $Existing
        }
    }

    Write-Host "==================================================================" -ForegroundColor Magenta
    Write-Host "OTIMIZANDO QUALIDADE DE VIDEO PARA YOUTUBE ($TargetQuality 60FPS PIXEL-PERFECT)" -ForegroundColor Magenta
    Write-Host "Origem : $($InputVideo.Name) (${Width}x${Height} -> causava 240p no YouTube)" -ForegroundColor Yellow
    Write-Host "Destino: $OutFileName ($OutRes @ 60fps com filtro NearestNeighbor nítido)" -ForegroundColor Cyan
    Write-Host "==================================================================" -ForegroundColor Magenta

    # Usa aceleracao de hardware Intel Quick Sync (h264_qsv) com fallback automatico para libx264
    & $FfmpegExe -y -loglevel warning -stats `
        -i $InputVideo.FullName `
        -vf "scale=${OutRes}:flags=neighbor,format=nv12" `
        -r 60 `
        -c:v h264_qsv -global_quality 25 -look_ahead 0 `
        -c:a aac -b:a 192k -ar 48000 `
        -movflags +faststart `
        $OutFilePath

    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $OutFilePath)) {
        Write-Host "Usando encoder CPU libx264 superfast..." -ForegroundColor Yellow
        & $FfmpegExe -y -loglevel warning -stats `
            -i $InputVideo.FullName `
            -vf "scale=${OutRes}:flags=neighbor,format=yuv420p" `
            -r 60 `
            -c:v libx264 -preset superfast -crf 19 `
            -c:a aac -b:a 320k -ar 48000 `
            -movflags +faststart `
            $OutFilePath
    }

    return (Get-Item -LiteralPath $OutFilePath)
}

function Invoke-ExtractMatchFrames([System.IO.FileInfo]$VideoFile) {
    $FfmpegExe = Find-Ffmpeg
    New-Item -ItemType Directory -Force -Path $FramesDir | Out-Null
    Get-ChildItem $FramesDir -File -ErrorAction SilentlyContinue | Remove-Item -Force

    Write-Host "Extraindo quadros da partida e placar final de '$($VideoFile.Name)'..." -ForegroundColor Cyan
    foreach ($offset in @(25, 15, 10, 8, 5, 2)) {
        $outImg = Join-Path $FramesDir "final_menos_${offset}s.png"
        & $FfmpegExe -y -loglevel error -sseof "-$offset" -i $VideoFile.FullName -frames:v 1 $outImg
    }
    foreach ($sec in @(60, 180, 300)) {
        $actImg = Join-Path $FramesDir "lance_${sec}s.png"
        & $FfmpegExe -y -loglevel error -ss $sec -i $VideoFile.FullName -frames:v 1 $actImg
    }
    $mainLance = Join-Path $FramesDir "lance_180s.png"
    if (-not (Test-Path $mainLance)) { $mainLance = Join-Path $FramesDir "lance_60s.png" }
    $destLance = Join-Path $FramesDir "lance_partida.png"
    if (Test-Path $mainLance) { Copy-Item $mainLance $destLance -Force }
}

function ConvertFrom-SecureToPlain([System.Security.SecureString]$Secure) {
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secure)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
}

function Remove-Accents([string]$Text) {
    if (-not $Text) { return "" }
    $norm = $Text.Normalize([System.Text.NormalizationForm]::FormD)
    $sb = New-Object System.Text.StringBuilder
    foreach ($c in $norm.ToCharArray()) {
        if ([System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($c) -ne [System.Globalization.UnicodeCategory]::NonSpacingMark) {
            [void]$sb.Append($c)
        }
    }
    return ($sb.ToString() -replace "[^a-zA-Z0-9]", "")
}

function Build-MatchSeoData {
    param(
        [hashtable]$Profile, [string]$T1, [string]$T2, [int]$G1, [int]$G2, [string]$Modo, [string]$Rom, [string]$CustomTitle, [string]$ExtraNote, [string]$TeamsBio, [string]$Goalscorers
    )

    $NomeJogo = if ($Rom) { $Rom } else { $Profile.NomeCompleto }

    if ($CustomTitle) {
        $Titulo = $CustomTitle
    } else {
        $Titulo = "$T1 $G1 x $G2 $T2 | $($Profile.NomeCompleto) | skimboll2001"
        if ($Titulo.Length -gt 100) {
            $Titulo = "$T1 $G1 x $G2 $T2 | $($Profile.NomeCurto) | skimboll2001"
        }
    }

    $TagT1 = Remove-Accents $T1
    $TagT2 = Remove-Accents $T2
    if ($T2) {
        $HashtagsPartida = "#${TagT1}x${TagT2} #$TagT1 #$TagT2 $($Profile.HashtagsBase)"
        $LinhaTopo = "PARTIDA: $T1 vs $T2 | RESULTADO FINAL: $T1 $G1 x $G2 $T2"
        $ConfrontoDesc = "$T1 x $T2"
        $PlacarDesc = "$T1 $G1 x $G2 $T2"
    } else {
        $HashtagsPartida = "#$TagT1 #TrainingSession $($Profile.HashtagsBase)"
        $LinhaTopo = "TREINO / GAMEPLAY: $T1 ($Modo) | $NomeJogo"
        $ConfrontoDesc = "$T1 ($Modo)"
        $PlacarDesc = $Modo
    }

    $ExtrasT1 = $IssdTeamKeywords[$TagT1]
    $ExtrasT2 = $IssdTeamKeywords[$TagT2]
    $ExtrasLine = (@($ExtrasT1, $ExtrasT2) | Where-Object { $_ }) -join ", "

    $BioT1 = $IssdTeamProfiles[$TagT1]
    $BioT2 = $IssdTeamProfiles[$TagT2]
    $BlocoEquipes = @()
    if ($TeamsBio) {
        $BlocoEquipes += $TeamsBio
    } else {
        if ($BioT1) { $BlocoEquipes += "- $BioT1" } else { $BlocoEquipes += "- ${T1}: Equipe em destaque na disputa de $NomeJogo ($Modo)." }
        if ($T2) {
            if ($BioT2) { $BlocoEquipes += "- $BioT2" } else { $BlocoEquipes += "- ${T2}: Adversario no confronto direto pelo $NomeJogo ($Modo)." }
        }
    }

    $Star = [char]0x2605
    $LineSep = ([string][char]0x2501) * 34

    if ($Idioma -eq "EN") {
        $LinhaTopoEn = if ($T2) { "MATCH: $T1 vs $T2 | FINAL SCORE: $T1 $G1 x $G2 $T2" } else { "TRAINING / GAMEPLAY: $T1 ($Modo) | $NomeJogo" }
        $LinhasDesc = @(
            $LinhaTopoEn,
            "SUBSCRIBE TO SKIMBOLL2001 CHANNEL: https://www.youtube.com/@skimboll2001?sub_confirmation=1"
        )
        if ($ExtraNote) {
            $LinhasDesc += @(
                "",
                "IMPORTANT NOTE (PROJECT IN DEVELOPMENT / PREVIEW):",
                $ExtraNote
            )
        }
        $LinhasDesc += @(
            "Leave a Like and subscribe to follow all full matches and retro tournaments on Skimboll2001 (2 new videos every day at peak hours)!",
            "",
            $LineSep,
            "$Star MATCH DETAILS & FINAL SCORE $Star",
            $LineSep,
            "- Matchup: $ConfrontoDesc",
            "- Final Score / Mode: $PlacarDesc",
            "- Game / Version: $NomeJogo",
            "- Tournament / Mode: $Modo",
            "- Channel: Skimboll2001 (Skimboll since 2001 | desde 2001 | seit 2001)"
        )
        if ($Goalscorers) {
            $LinhasDesc += @(
                "",
                $LineSep,
                "$Star GOALSCORERS (PLAYERS WHO SCORED) $Star",
                $LineSep,
                $Goalscorers
            )
        }
        $LinhasDesc += @(
            "",
            $LineSep,
            "$Star ABOUT THE TEAMS ON THE PITCH (HISTORY & FACTS) $Star",
            $LineSep
        )
        $LinhasDesc += $BlocoEquipes
        $LinhasDesc += @(
            "",
            $LineSep,
            "$Star SUBSCRIBE TO THE CHANNEL $Star",
            $LineSep,
            "Subscribe here: https://www.youtube.com/channel/UCR1UuLEs-n55oz85e7Lc5gg?sub_confirmation=1",
            "Full matches and tournaments of International Superstar Soccer Deluxe (ISSD, ISSD Extended, Deutscher Fussball, Charmoso Gaucho, Champions League, Club World Cup, Ronaldinho Soccer, Brazilian Championship 95-99), eFootball, EA Sports FC, and FIFA.",
            "",
            $LineSep,
            "$Star SEO KEYWORDS & SEARCH TERMS $Star",
            $LineSep,
            "$T1, $T2, $ConfrontoDesc, $PlacarDesc, $T1 $($Profile.NomeCompleto), $($Profile.SeoKeywords), $ExtrasLine, Skimboll2001, skimboll 2001.",
            "",
            $HashtagsPartida
        )
    } else {
        $LinhasDesc = @(
            $LinhaTopo,
            "INSCREVA-SE NO CANAL SKIMBOLL2001: https://www.youtube.com/@skimboll2001?sub_confirmation=1"
        )
        if ($ExtraNote) {
            $LinhasDesc += @(
                "",
                "AVISO IMPORTANTE (PROJETO EM DESENVOLVIMENTO):",
                $ExtraNote
            )
        }
        $LinhasDesc += @(
            "Deixe o Like e inscreva-se para acompanhar todas as partidas e torneios no canal Skimboll2001 (2 videos novos todos os dias nos melhores horarios)!",
            "",
            $LineSep,
            "$Star FICHA DA PARTIDA & RESULTADO $Star",
            $LineSep,
            "- Confronto: $ConfrontoDesc",
            "- Resultado / Modo: $PlacarDesc",
            "- Jogo / Versao: $NomeJogo",
            "- Torneio / Modo: $Modo",
            "- Canal: Skimboll2001 (Skimboll desde 2001 | seit 2001 | since 2001)"
        )
        if ($Goalscorers) {
            $LinhasDesc += @(
                "",
                $LineSep,
                "$Star GOLS DA PARTIDA (GOLEADORES) $Star",
                $LineSep,
                $Goalscorers
            )
        }
        $LinhasDesc += @(
            "",
            $LineSep,
            "$Star SOBRE AS EQUIPES EM CAMPO (HISTORIA & TRADICAO) $Star",
            $LineSep
        )
        $LinhasDesc += $BlocoEquipes
        $LinhasDesc += @(
            "",
            $LineSep,
            "$Star INSCREVA-SE NO CANAL $Star",
            $LineSep,
            "Inscreva-se aqui: https://www.youtube.com/channel/UCR1UuLEs-n55oz85e7Lc5gg?sub_confirmation=1",
            "Gameplays e torneios de International Superstar Soccer Deluxe (ISSD, Charmoso Gaucho, Deutscher Fussball, Champions League, Mundial de Clubes, Campeonato Brasileiro 95-99, Futebol Brasileiro 95-99, Ronaldinho Soccer, ISSD Extended), eFootball, EA Sports FC e FIFA.",
            "",
            $LineSep,
            "$Star PALAVRAS-CHAVE E TERMOS DE BUSCA (SEO) $Star",
            $LineSep,
            "$T1, $T2, $ConfrontoDesc, $PlacarDesc, $T1 $($Profile.NomeCompleto), $($Profile.SeoKeywords), $ExtrasLine, Skimboll2001, skimboll 2001.",
            "",
            $HashtagsPartida
        )
    }
    $Descricao = $LinhasDesc -join "`r`n"

    $CandidateTags = @(
        $T1,
        "$T1 $($Profile.NomeCurto)"
    )
    if ($T2) {
        $CandidateTags += @($T2, "$T1 x $T2", "$T1 vs $T2", "$T1 $G1 x $G2 $T2")
    }
    if ($TagsExtras -and $TagsExtras.Count -gt 0) {
        $CandidateTags += $TagsExtras
    }
    $CandidateTags += $Profile.TagsBase
    $CandidateTags += @(
        "Futebol Retro",
        "Retro Gaming",
        "16-bit Soccer",
        "Classic Football",
        "Allejo",
        "Sieke",
        "Gameplay Futebol",
        "Copa do Mundo",
        "World Cup"
    )

    # Empacota o maximo de tags unicas respeitando o limite de 500 caracteres da API do YouTube
    $Tags = @()
    $TotalChars = 0
    foreach ($tg in $CandidateTags) {
        $cleanTg = "$tg".Trim()
        if (-not $cleanTg) { continue }
        if ($Tags -contains $cleanTg) { continue }
        $addedLen = $cleanTg.Length + $(if ($cleanTg -match "\s") { 3 } else { 1 })
        if (($TotalChars + $addedLen) -le 475) {
            $Tags += $cleanTg
            $TotalChars += $addedLen
        }
    }

    return @{
        Titulo    = $Titulo
        Descricao = $Descricao
        Tags      = $Tags
    }
}

function Get-FittedFont {
    param(
        [System.Drawing.Graphics]$Gfx,
        [string]$Text,
        [string]$FontFamily,
        [float]$MaxSize,
        [float]$MinSize,
        [float]$MaxWidth
    )
    for ($sz = $MaxSize; $sz -ge $MinSize; $sz -= 2) {
        $f = New-Object System.Drawing.Font($FontFamily, $sz, [System.Drawing.FontStyle]::Bold)
        $measured = $Gfx.MeasureString($Text, $f)
        if ($measured.Width -le $MaxWidth) {
            return $f
        }
        $f.Dispose()
    }
    return (New-Object System.Drawing.Font($FontFamily, $MinSize, [System.Drawing.FontStyle]::Bold))
}

function New-MatchThumbnail {
    param(
        [hashtable]$Profile,
        [string]$T1, [string]$T2, [int]$G1, [int]$G2,
        [string]$Modo, [string]$OutPath,
        [string]$ActionImgPath, [string]$ScoreboardImgPath,
        [string]$CustomBarText
    )

    Add-Type -AssemblyName System.Drawing

    $Bmp = New-Object System.Drawing.Bitmap(1280, 720)
    $Gfx = [System.Drawing.Graphics]::FromImage($Bmp)
    $Gfx.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $Gfx.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit

    $ColorSkimRed    = [System.Drawing.Color]::FromArgb(255, 210, 29, 29)
    $ColorSkimYellow = [System.Drawing.Color]::FromArgb(255, 244, 230, 0)
    $ColorWhite      = [System.Drawing.Color]::FromArgb(255, 248, 249, 250)
    $ColorMuted      = [System.Drawing.Color]::FromArgb(255, 200, 205, 212)
    $ColorBarBg      = [System.Drawing.Color]::FromArgb(218, 12, 14, 18)

    $BrushSkimRed    = New-Object System.Drawing.SolidBrush($ColorSkimRed)
    $BrushSkimYellow = New-Object System.Drawing.SolidBrush($ColorSkimYellow)
    $BrushWhite      = New-Object System.Drawing.SolidBrush($ColorWhite)
    $BrushMuted      = New-Object System.Drawing.SolidBrush($ColorMuted)
    $BrushBarBg      = New-Object System.Drawing.SolidBrush($ColorBarBg)

    $PenYellowThin   = New-Object System.Drawing.Pen($ColorSkimYellow, 2)
    $PenSubtleBorder = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(180, 244, 230, 0), 2)

    $FormatCenter = New-Object System.Drawing.StringFormat
    $FormatCenter.Alignment = [System.Drawing.StringAlignment]::Center
    $FormatCenter.LineAlignment = [System.Drawing.StringAlignment]::Center
    $FormatCenter.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap

    $FormatLeft = New-Object System.Drawing.StringFormat
    $FormatLeft.Alignment = [System.Drawing.StringAlignment]::Near
    $FormatLeft.LineAlignment = [System.Drawing.StringAlignment]::Center
    $FormatLeft.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap

    $FormatRight = New-Object System.Drawing.StringFormat
    $FormatRight.Alignment = [System.Drawing.StringAlignment]::Far
    $FormatRight.LineAlignment = [System.Drawing.StringAlignment]::Center
    $FormatRight.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap

    if (-not $ActionImgPath) {
        $CandidateLance = Join-Path $FramesDir "lance_partida.png"
        if (Test-Path $CandidateLance) { $ActionImgPath = $CandidateLance }
    } elseif ($ActionImgPath -eq "none") {
        $ActionImgPath = $null
    }
    if (-not $ScoreboardImgPath) {
        $CandidateScore = Join-Path $FramesDir "final_menos_8s.png"
        if (-not (Test-Path $CandidateScore)) { $CandidateScore = Join-Path $FramesDir "final_menos_10s.png" }
        if (Test-Path $CandidateScore) { $ScoreboardImgPath = $CandidateScore }
    } elseif ($ScoreboardImgPath -eq "none") {
        $ScoreboardImgPath = $null
    }

    # 1. FUNDO ESTILO BOX-ART 16-BIT (De acordo com cada jogo/ROMHACK)
    $BoxArtLoaded = $false
    $ChosenBoxArt = if ($ArquivoBoxArt) { $ArquivoBoxArt } else { $Profile.BoxArtBg }
    if ($ChosenBoxArt) {
        $CandidateBoxBg = if (Test-Path $ChosenBoxArt) { $ChosenBoxArt } else { Join-Path $ThumbsDir $ChosenBoxArt }
        if (Test-Path $CandidateBoxBg) {
            $BgImg = [System.Drawing.Image]::FromFile((Resolve-Path $CandidateBoxBg).Path)
            $Gfx.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $Gfx.DrawImage($BgImg, 0, 0, 1280, 720)
            $BgImg.Dispose()
            $BoxArtLoaded = $true
        }
    }

    if (-not $BoxArtLoaded) {
        if ($ActionImgPath -and (Test-Path $ActionImgPath)) {
            $ActImg = [System.Drawing.Image]::FromFile((Resolve-Path $ActionImgPath).Path)
            if ($Profile.PixelArt) {
                $Gfx.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
                $Gfx.PixelOffsetMode   = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
            } else {
                $Gfx.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            }
            $Gfx.DrawImage($ActImg, 0, 0, 1280, 720)
            $ActImg.Dispose()
        } else {
            $GradBg = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
                (New-Object System.Drawing.Point(0, 0)),
                (New-Object System.Drawing.Point(1280, 720)),
                ([System.Drawing.Color]::FromArgb(255, 18, 28, 22)),
                ([System.Drawing.Color]::FromArgb(255, 10, 14, 18))
            )
            $Gfx.FillRectangle($GradBg, 0, 0, 1280, 720)
        }
    }

    # 1.B. TITULO 3D METALICO INCLINADO NA FAIXA VERMELHA (Para jogos usando o template universal 16-bit)
    if ($BoxArtLoaded -and $Profile.BoxTitleLines -and $Profile.BoxTitleLines.Count -gt 0) {
        $State = $Gfx.Save()
        $Gfx.TranslateTransform(765, 365)
        $Gfx.RotateTransform(-8.5)
        $LineCount = $Profile.BoxTitleLines.Count
        $StartY = -($LineCount * 34)
        for ($i = 0; $i -lt $LineCount; $i++) {
            $LineStr = $Profile.BoxTitleLines[$i].ToUpper()
            $FontSz = if ($i -eq 0 -and $LineStr.Length -le 6) { 46 } elseif ($LineStr.Length -gt 11) { 38 } else { 44 }
            $Path3D = New-Object System.Drawing.Drawing2D.GraphicsPath
            $Fam = New-Object System.Drawing.FontFamily("Arial Black")
            $Path3D.AddString($LineStr, $Fam, [int]([System.Drawing.FontStyle]::Bold -bor [System.Drawing.FontStyle]::Italic), $FontSz, (New-Object System.Drawing.PointF(0, ($StartY + ($i * 58)))), $FormatCenter)

            # Sombra 3D preta profunda
            $MatShadow = New-Object System.Drawing.Drawing2D.Matrix
            $MatShadow.Translate(5, 6)
            $ShadowPath = $Path3D.Clone()
            $ShadowPath.Transform($MatShadow)
            $Gfx.FillPath((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(230, 5, 10, 22))), $ShadowPath)
            $ShadowPath.Dispose()
            $MatShadow.Dispose()

            # Contorno externo azul-escuro (desenhado ANTES do preenchimento para nao afinar a fonte!)
            $PenOutline = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 8, 22, 58), 10)
            $PenOutline.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
            $Gfx.DrawPath($PenOutline, $Path3D)

            # Preenchimento Cromado Azul/Branco estilo 16-bit
            $RectBounds = New-Object System.Drawing.RectangleF(-280, ($StartY + ($i * 58) - 10), 560, 70)
            $ChromeBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
                $RectBounds,
                ([System.Drawing.Color]::FromArgb(255, 255, 255, 255)),
                ([System.Drawing.Color]::FromArgb(255, 110, 185, 255)),
                [System.Drawing.Drawing2D.LinearGradientMode]::Vertical
            )
            $Gfx.FillPath($ChromeBrush, $Path3D)

            $ChromeBrush.Dispose()
            $PenOutline.Dispose()
            $Path3D.Dispose()
            $Fam.Dispose()
        }
        $Gfx.Restore($State)
    }

    # Limpa faixa preta inferior da moldura 16-bit antes de desenhar o placar
    $Gfx.FillRectangle([System.Drawing.Brushes]::Black, 0, 672, 1230, 48)

    # 2. ELEMENTOS CLASSICOS DA CAIXA 16-BIT (Grelha listrada direita + Selo Oficial Skimboll 2001)
    $GrillPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(140, 120, 120, 125), 3)
    for ($gy = 540; $gy -le 642; $gy += 7) {
        $Gfx.DrawLine($GrillPen, 1162, $gy, 1272, $gy)
    }
    $GrillPen.Dispose()

    # Selo Oficial Skimboll 2001 no topo direito da moldura preta
    $SealRect = New-Object System.Drawing.RectangleF(880, 5, 272, 28)
    $Gfx.FillRectangle((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(235, 210, 29, 29))), $SealRect)
    $Gfx.DrawRectangle($PenYellowThin, 880, 5, 272, 28)
    $FontSeal = New-Object System.Drawing.Font("Consolas", 11, [System.Drawing.FontStyle]::Bold)
    $Gfx.DrawString("20 ▽S 01 • SKIMBOLL OFFICIAL", $FontSeal, $BrushSkimYellow, $SealRect, $FormatCenter)

    # 3. QUADRO IN-GAME DO PLACAR FINAL E ESCUDOS (Canto Direito da Arte, abaixo da bola DELUXE)
    if ($ScoreboardImgPath -and (Test-Path $ScoreboardImgPath)) {
        $PipX = 948
        $PipY = 472
        $PipW = 200
        $PipH = 148
        $ShadowBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(210, 0, 0, 0))
        $Gfx.FillRectangle($ShadowBrush, ($PipX - 4), ($PipY - 4), ($PipW + 8), ($PipH + 8))

        $ScoreImg = [System.Drawing.Image]::FromFile((Resolve-Path $ScoreboardImgPath).Path)
        if ($Profile.PixelArt) {
            $Gfx.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
        }
        $Gfx.DrawImage($ScoreImg, $PipX, $PipY, $PipW, $PipH)
        $ScoreImg.Dispose()
        $Gfx.DrawRectangle((New-Object System.Drawing.Pen($ColorSkimYellow, 3)), $PipX, $PipY, $PipW, $PipH)
    }

    # 4. SELO RETRO "K-A / 16-BIT" E LOGO SKIMBOLL NO CANTO INFERIOR ESQUERDO (Estilo Capa 16-Bit)
    $KaX = 20; $KaY = 562; $KaW = 86; $KaH = 144
    $Gfx.FillRectangle((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 250, 250, 250))), $KaX, $KaY, $KaW, $KaH)
    $Gfx.FillRectangle((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 12, 12, 14))), ($KaX + 4), ($KaY + 22), ($KaW - 8), ($KaH - 44))
    $Gfx.DrawRectangle((New-Object System.Drawing.Pen([System.Drawing.Color]::Black, 3)), $KaX, $KaY, $KaW, $KaH)
    $FontKaTop = New-Object System.Drawing.Font("Arial", 7, [System.Drawing.FontStyle]::Bold)
    $BrushBlack = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Black)
    $Gfx.DrawString("SKIMBOLL 2001", $FontKaTop, $BrushBlack, (New-Object System.Drawing.RectangleF($KaX, ($KaY + 3), $KaW, 18)), $FormatCenter)
    $Gfx.DrawString("16-BIT SERIES", $FontKaTop, $BrushBlack, (New-Object System.Drawing.RectangleF($KaX, ($KaY + $KaH - 19), $KaW, 18)), $FormatCenter)

    # Triangulo Oficial ▽S dentro do selo inferior esquerdo
    $TriPts = @(
        (New-Object System.Drawing.PointF(($KaX + 14), ($KaY + 34))),
        (New-Object System.Drawing.PointF(($KaX + $KaW - 14), ($KaY + 34))),
        (New-Object System.Drawing.PointF(($KaX + ($KaW / 2)), ($KaY + 112)))
    )
    $Gfx.FillPolygon($BrushSkimRed, $TriPts)
    $PenTriSmall = New-Object System.Drawing.Pen($ColorSkimYellow, 3)
    $Gfx.DrawPolygon($PenTriSmall, $TriPts)
    $FontTriS = New-Object System.Drawing.Font("Arial Black", 20, [System.Drawing.FontStyle]::Bold)
    $Gfx.DrawString("S", $FontTriS, $BrushSkimYellow, (New-Object System.Drawing.RectangleF(($KaX + 14), ($KaY + 36), ($KaW - 28), 46)), $FormatCenter)

    # 5. FAIXA INFERIOR DA CAIXA 16-BIT COM O PLACAR FINAL EM DESTAQUE ABSOLUTO
    $BarX = 118
    $BarY = 636
    $BarW = 1034
    $BarH = 78
    $Gfx.FillRectangle((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(245, 8, 8, 10))), $BarX, $BarY, $BarW, $BarH)

    # Sub-badge superior (Nome do Classico / Torneio + Placar Final)
    $ScoreWord = if ($Idioma -eq "EN") { "FINAL SCORE" } else { "PLACAR FINAL" }
    $ModoLabel = if ($Modo) { "★  $($Modo.ToUpper())  •  $ScoreWord  ★" } else { "★  $ScoreWord  •  $($Profile.NomeCurto)  ★" }
    $BadgeW = 540
    $BadgeX = $BarX + (($BarW - $BadgeW) / 2)
    $Gfx.FillRectangle($BrushSkimRed, $BadgeX, ($BarY - 14), $BadgeW, 24)
    $Gfx.DrawRectangle($PenYellowThin, $BadgeX, ($BarY - 14), $BadgeW, 24)
    $FontBadge = Get-FittedFont -Gfx $Gfx -Text $ModoLabel -FontFamily "Segoe UI" -MaxSize 11 -MinSize 9 -MaxWidth ($BadgeW - 16)
    $Gfx.DrawString($ModoLabel, $FontBadge, $BrushSkimYellow, (New-Object System.Drawing.RectangleF($BadgeX, ($BarY - 14), $BadgeW, 24)), $FormatCenter)

    # Placar Principal em Tipografia Arcade Gigante (Time 1  [ G1 x G2 ]  Time 2)
    if ($CustomBarText) {
        $MatchString = $CustomBarText.ToUpper()
        $FontMatch = Get-FittedFont -Gfx $Gfx -Text $MatchString -FontFamily "Arial Black" -MaxSize 30 -MinSize 18 -MaxWidth ($BarW - 30)
        $Gfx.DrawString($MatchString, $FontMatch, $BrushSkimYellow, (New-Object System.Drawing.RectangleF($BarX, ($BarY + 10), $BarW, 46)), $FormatCenter)
    } else {
        $T1Upper = $T1.ToUpper()
        $T2Upper = $T2.ToUpper()
        $ScoreBoxW = 176
        $ScoreBoxH = 44
        $ScoreBoxX = $BarX + (($BarW - $ScoreBoxW) / 2)
        $ScoreBoxY = $BarY + 13

        # Caixa Central do Placar Final (Vermelho e Amarelo #F4E600)
        $Gfx.FillRectangle($BrushSkimRed, $ScoreBoxX, $ScoreBoxY, $ScoreBoxW, $ScoreBoxH)
        $Gfx.DrawRectangle((New-Object System.Drawing.Pen($ColorSkimYellow, 3)), $ScoreBoxX, $ScoreBoxY, $ScoreBoxW, $ScoreBoxH)
        $ScoreStr = "$G1  X  $G2"
        $FontScore = New-Object System.Drawing.Font("Arial Black", 26, [System.Drawing.FontStyle]::Bold)
        $Gfx.DrawString($ScoreStr, $FontScore, $BrushSkimYellow, (New-Object System.Drawing.RectangleF($ScoreBoxX, ($ScoreBoxY - 2), $ScoreBoxW, $ScoreBoxH)), $FormatCenter)

        # Time 1 (Esquerda do Placar)
        $TeamAreaW = (($BarW - $ScoreBoxW) / 2) - 18
        $FontT1 = Get-FittedFont -Gfx $Gfx -Text $T1Upper -FontFamily "Arial Black" -MaxSize 26 -MinSize 15 -MaxWidth $TeamAreaW
        $Gfx.DrawString($T1Upper, $FontT1, $BrushWhite, (New-Object System.Drawing.RectangleF(($BarX + 8), $ScoreBoxY, $TeamAreaW, $ScoreBoxH)), $FormatRight)

        # Time 2 (Direita do Placar)
        $FontT2 = Get-FittedFont -Gfx $Gfx -Text $T2Upper -FontFamily "Arial Black" -MaxSize 26 -MinSize 15 -MaxWidth $TeamAreaW
        $Gfx.DrawString($T2Upper, $FontT2, $BrushWhite, (New-Object System.Drawing.RectangleF(($ScoreBoxX + $ScoreBoxW + 14), $ScoreBoxY, $TeamAreaW, $ScoreBoxH)), $FormatLeft)
    }

    # Faixa Vermelha Classica Inferior (16-BIT ENTERTAINMENT SYSTEM)
    $RedRuleY = 696
    $Gfx.FillRectangle($BrushSkimRed, $BarX, $RedRuleY, $BarW, 18)
    $BottomSubText = "$($Profile.NomeCompleto.ToUpper())   •   16-BIT DELUXE ENTERTAINMENT SYSTEM   •   SKIMBOLL2001"
    $FontBottomSub = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
    $Gfx.DrawString($BottomSubText, $FontBottomSub, $BrushSkimYellow, (New-Object System.Drawing.RectangleF($BarX, $RedRuleY, $BarW, 18)), $FormatCenter)

    $Bmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $Gfx.Dispose()
    $Bmp.Dispose()
}

function New-OriginalGameplayThumbnail {
    param(
        [string]$VideoPath,
        [string]$OutPath
    )
    $SmartScript = Join-Path $PSScriptRoot "smart_thumb.py"
    if ($VideoPath -and (Test-Path -LiteralPath $VideoPath) -and (Test-Path $SmartScript)) {
        Write-Host "Selecionando automaticamente o melhor frame real in-game (jogadores + placar)..." -ForegroundColor Cyan
        $pyOut = & python $SmartScript $VideoPath $OutPath
        if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $OutPath)) {
            Write-Host "Thumbnail original in-game gerada: $pyOut" -ForegroundColor Green
            return $true
        }
    }
    return $false
}

switch ($Acao) {
    "ListarAgenda" {
        if (Test-Path $AgendaPath) {
            Get-Content $AgendaPath -Raw -Encoding UTF8 | ConvertFrom-Json | Format-Table videoId, status, publishAt, titulo -AutoSize
        } else {
            Write-Host "Nenhum video registrado em agenda-publicacoes.json ainda." -ForegroundColor Yellow
        }
        return
    }

    "ExtrairFrames" {
        $VideoFile = Resolve-TargetVideo $ArquivoVideo
        Invoke-ExtractMatchFrames $VideoFile
        Get-ChildItem $FramesDir | Select-Object Name, Length
        return
    }

    "GerarThumb" {
        $Profile = Get-GameProfile -InputJogo $Jogo -InputAno $Ano -InputRom $VersaoRom -VideoFileName $ArquivoVideo
        if (-not $ArquivoThumb) {
            $ArquivoThumb = Join-Path $ThumbsDir "thumb-ultima-partida.png"
        }
        $UsedSmart = $false
        if ($ArquivoVideo -and (Test-Path -LiteralPath $ArquivoVideo) -and -not $ArquivoBoxArt) {
            $UsedSmart = New-OriginalGameplayThumbnail -VideoPath (Resolve-Path -LiteralPath $ArquivoVideo).Path -OutPath $ArquivoThumb
        }
        if (-not $UsedSmart) {
            New-MatchThumbnail -Profile $Profile -T1 $Time1 -T2 $Time2 -G1 $Gols1 -G2 $Gols2 -Modo $ModoJogo -OutPath $ArquivoThumb -ActionImgPath $ImagemLance -ScoreboardImgPath $ImagemPlacar -CustomBarText $TextoBarraCustom
        }
        $Seo = Build-MatchSeoData -Profile $Profile -T1 $Time1 -T2 $Time2 -G1 $Gols1 -G2 $Gols2 -Modo $ModoJogo -Rom $VersaoRom -CustomTitle $TituloCustom -ExtraNote $NotaExtra -TeamsBio $SobreEquipes -Goalscorers $Goleadores
        $DescPath = Join-Path $PSScriptRoot "..\descricao-video.txt"
        [System.IO.File]::WriteAllText($DescPath, $Seo.Descricao, (New-Object System.Text.UTF8Encoding($false)))
        Write-Host "Thumbnail ($($Profile.NomeCompleto)) gerada em: $ArquivoThumb" -ForegroundColor Green
        Write-Host "Titulo SEO: $($Seo.Titulo)" -ForegroundColor Cyan
        return
    }

    "GerarModelosJogos" {
        New-Item -ItemType Directory -Force -Path $ThumbsDir | Out-Null

        $P1 = Get-GameProfile -InputJogo "ISSD" -InputAno "" -InputRom "" -VideoFileName ""
        $OutIssd = Join-Path $ThumbsDir "modelo-thumb-ISSD.png"
        New-MatchThumbnail -Profile $P1 -T1 "Alemanha" -T2 "Japão" -G1 3 -G2 0 -Modo "International Cup Deluxe" -OutPath $OutIssd
        Copy-Item $OutIssd (Join-Path $ThumbsDir "thumb-ultima-partida.png") -Force

        $P2 = Get-GameProfile -InputJogo "eFootball" -InputAno "" -InputRom "" -VideoFileName ""
        $OutEf = Join-Path $ThumbsDir "modelo-thumb-eFootball.png"
        New-MatchThumbnail -Profile $P2 -T1 "Brasil" -T2 "Argentina" -G1 2 -G2 1 -Modo "eFootball International Cup" -OutPath $OutEf -ActionImgPath "none" -ScoreboardImgPath "none"

        $P3 = Get-GameProfile -InputJogo "EAFC" -InputAno "" -InputRom "" -VideoFileName ""
        $OutEafc = Join-Path $ThumbsDir "modelo-thumb-EAFC.png"
        New-MatchThumbnail -Profile $P3 -T1 "Real Madrid" -T2 "Bayern" -G1 3 -G2 2 -Modo "Champions Tournament" -OutPath $OutEafc -ActionImgPath "none" -ScoreboardImgPath "none"

        $P4 = Get-GameProfile -InputJogo "FIFA" -InputAno "" -InputRom "" -VideoFileName ""
        $OutFifa = Join-Path $ThumbsDir "modelo-thumb-FIFA.png"
        New-MatchThumbnail -Profile $P4 -T1 "França" -T2 "Itália" -G1 1 -G2 0 -Modo "World Cup Classic" -OutPath $OutFifa -ActionImgPath "none" -ScoreboardImgPath "none"

        Write-Host "Todos os modelos de Thumbnails foram gerados em: $ThumbsDir" -ForegroundColor Green
        Get-ChildItem $ThumbsDir -Filter "*.png" | Select-Object Name, Length
        return
    }
}

if (-not (Test-Path $VaultPath)) {
    throw "Cofre DPAPI nao encontrado em: $VaultPath"
}

$Vault = Import-Clixml -Path $VaultPath
$ClientId = $Vault.ClientId
$ClientSecret = ConvertFrom-SecureToPlain $Vault.ClientSecret

function Get-AccessToken {
    if (-not $Vault.RefreshToken) {
        throw "RefreshToken nao encontrado."
    }
    $RefreshToken = ConvertFrom-SecureToPlain $Vault.RefreshToken
    $body = @{
        client_id     = $ClientId
        client_secret = $ClientSecret
        refresh_token = $RefreshToken
        grant_type    = "refresh_token"
    }
    $resp = Invoke-RestMethod -Method Post -Uri "https://oauth2.googleapis.com/token" -Body $body
    return $resp.access_token
}

function Invoke-OAuthLogin {
    $RedirectUri = "http://localhost:8085/"
    $Scopes = "https://www.googleapis.com/auth/youtube.upload https://www.googleapis.com/auth/youtube https://www.googleapis.com/auth/youtube.force-ssl"
    $AuthUrl = "https://accounts.google.com/o/oauth2/v2/auth?client_id=$ClientId&redirect_uri=$([uri]::EscapeDataString($RedirectUri))&response_type=code&scope=$([uri]::EscapeDataString($Scopes))&access_type=offline&prompt=select_account%20consent"

    $Listener = [System.Net.HttpListener]::new()
    $Listener.Prefixes.Add($RedirectUri)
    $Listener.Start()

    Write-Host "Aguardando autorizacao no navegador em: $AuthUrl" -ForegroundColor Yellow
    Start-Process $AuthUrl

    $Context = $Listener.GetContext()
    $Code = $Context.Request.QueryString["code"]

    $Html = [System.Text.Encoding]::UTF8.GetBytes("<html><body style='background:#D21D1D;color:#F4E600;font-family:monospace;text-align:center;padding-top:80px;'><h1>SKIMBOLL2001 AUTORIZADO!</h1><p style='color:#fff;'>Pode fechar esta aba e voltar ao VS Code.</p></body></html>")
    $Context.Response.ContentLength64 = $Html.Length
    $Context.Response.OutputStream.Write($Html, 0, $Html.Length)
    $Context.Response.OutputStream.Close()
    $Listener.Stop()

    $TokenResp = Invoke-RestMethod -Method Post -Uri "https://oauth2.googleapis.com/token" -Body @{
        code          = $Code
        client_id     = $ClientId
        client_secret = $ClientSecret
        redirect_uri  = $RedirectUri
        grant_type    = "authorization_code"
    }

    $script:Vault["RefreshToken"] = ($TokenResp.refresh_token | ConvertTo-SecureString -AsPlainText -Force)
    $script:Vault | Export-Clixml -Path $VaultPath
    Write-Host "Novo RefreshToken criptografado via DPAPI!" -ForegroundColor Green
}

switch ($Acao) {
    "Login" {
        Invoke-OAuthLogin
    }

    "Status" {
        $Token = Get-AccessToken
        $Canal = Invoke-RestMethod -Uri "https://www.googleapis.com/youtube/v3/channels?part=snippet,statistics&mine=true" -Headers @{ Authorization = "Bearer $Token" }
        $Info = $Canal.items[0]
        Write-Host "Canal conectado: $($Info.snippet.title) (ID: $($Info.id))" -ForegroundColor Cyan
        Write-Host "Inscritos: $($Info.statistics.subscriberCount) | Videos: $($Info.statistics.videoCount)" -ForegroundColor Yellow
    }

    "PostarComentariosPendentes" {
        if (-not (Test-Path $PendingCommentsPath)) {
            Write-Host "Nenhum comentario pendente registrado." -ForegroundColor Yellow
            return
        }
        $Token = Get-AccessToken
        $ItemsRaw = Get-Content $PendingCommentsPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $Items = if ($ItemsRaw -is [System.Array]) { $ItemsRaw } else { @($ItemsRaw) }
        $PostedCount = 0
        foreach ($it in $Items) {
            if ($it.status -eq "posted") { continue }
            $CommentObj = @{
                snippet = @{
                    videoId         = $it.videoId
                    topLevelComment = @{
                        snippet = @{
                            textOriginal = $it.downloadUrl
                        }
                    }
                }
            }
            $TmpFile = Join-Path $PSScriptRoot "..\.secrets\temp-comment.json"
            $ResFile = Join-Path $PSScriptRoot "..\.secrets\temp-comment-res.json"
            [System.IO.File]::WriteAllText($TmpFile, ($CommentObj | ConvertTo-Json -Depth 6 -Compress), (New-Object System.Text.UTF8Encoding($false)))
            & curl.exe -s -S -X POST "https://www.googleapis.com/youtube/v3/commentThreads?part=snippet" `
                -H "Authorization: Bearer $Token" `
                -H "Content-Type: application/json; charset=UTF-8" `
                --data-binary "@$TmpFile" `
                -o $ResFile
            $Raw = Get-Content $ResFile -Raw -ErrorAction SilentlyContinue
            Remove-Item $TmpFile, $ResFile -Force -ErrorAction SilentlyContinue
            if ($Raw -and $Raw -notmatch '"error"') {
                $it.status = "posted"
                $PostedCount++
                Write-Host "[OK] Comentario com link da ROM postado em $($it.videoId)" -ForegroundColor Green
            } else {
                Write-Warning "[AGUARDANDO] Video $($it.videoId) ainda nao aceitou comentario (provavelmente agendado/privado)."
            }
        }
        [System.IO.File]::WriteAllText($PendingCommentsPath, ($Items | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
        Write-Host "Total de comentarios pendentes postados agora: $PostedCount" -ForegroundColor Cyan
    }

    "DeletarVideo" {
        if (-not $VideoId) { throw "Informe -VideoId para deletar." }
        $Token = Get-AccessToken
        & curl.exe -s -S -X DELETE "https://www.googleapis.com/youtube/v3/videos?id=$VideoId" `
            -H "Authorization: Bearer $Token"
        Write-Host "Video antigo ($VideoId) removido do YouTube com sucesso!" -ForegroundColor Yellow
    }

    "AtualizarCanal" {
        $Token = Get-AccessToken
        $Canal = Invoke-RestMethod -Uri "https://www.googleapis.com/youtube/v3/channels?part=brandingSettings&mine=true" -Headers @{ Authorization = "Bearer $Token" }
        $ChannelId = $Canal.items[0].id
        $DescCanalPath = Join-Path $PSScriptRoot "..\identidade-visual\descricao-canal-youtube.txt"
        $DescCanal = [System.IO.File]::ReadAllText((Resolve-Path $DescCanalPath).Path, [System.Text.Encoding]::UTF8)

        $BodyObj = @{
            id               = $ChannelId
            brandingSettings = @{
                channel = @{
                    description     = $DescCanal
                    keywords        = '"International Superstar Soccer Deluxe" "ISS Deluxe" ISSD "Charmoso Gaucho" "Deutscher Fussball" "Campeonato Brasileiro 96" "Ronaldinho Soccer" "ISSD Extended" eFootball EAFC FIFA skimboll2001'
                    defaultLanguage = "pt_BR"
                    country         = "BR"
                }
            }
        }
        $BodyJson = $BodyObj | ConvertTo-Json -Depth 6 -Compress
        $TempChFile = Join-Path $PSScriptRoot "..\.secrets\temp-channel.json"
        [System.IO.File]::WriteAllText($TempChFile, $BodyJson, (New-Object System.Text.UTF8Encoding($false)))

        $ResChFile = Join-Path $PSScriptRoot "..\.secrets\temp-channel-res.json"
        & curl.exe -s -S -X PUT "https://www.googleapis.com/youtube/v3/channels?part=brandingSettings" `
            -H "Authorization: Bearer $Token" `
            -H "Content-Type: application/json; charset=UTF-8" `
            --data-binary "@$TempChFile" `
            -o $ResChFile

        Remove-Item $TempChFile, $ResChFile -Force -ErrorAction SilentlyContinue
        Write-Host "Descricao e palavras-chave do canal Skimboll2001 atualizadas com sucesso no YouTube!" -ForegroundColor Green
    }

    "AtualizarVideo" {
        if (-not $VideoId) { throw "Informe -VideoId para atualizar." }
        $Profile = Get-GameProfile -InputJogo $Jogo -InputAno $Ano -InputRom $VersaoRom -VideoFileName $ArquivoVideo
        $Token = Get-AccessToken
        $Seo = Build-MatchSeoData -Profile $Profile -T1 $Time1 -T2 $Time2 -G1 $Gols1 -G2 $Gols2 -Modo $ModoJogo -Rom $VersaoRom -CustomTitle $TituloCustom -ExtraNote $NotaExtra -TeamsBio $SobreEquipes -Goalscorers $Goleadores

        $DescPath = Join-Path $PSScriptRoot "..\descricao-video.txt"
        [System.IO.File]::WriteAllText($DescPath, $Seo.Descricao, (New-Object System.Text.UTF8Encoding($false)))

        $UpdateObj = @{
            id      = $VideoId
            snippet = @{
                title                = $Seo.Titulo
                description          = $Seo.Descricao
                tags                 = $Seo.Tags
                categoryId           = "20"
                defaultLanguage      = $(if ($Idioma -eq "EN") { "en" } else { "pt-BR" })
                defaultAudioLanguage = $(if ($Idioma -eq "EN") { "en" } else { "pt-BR" })
            }
        }
        $UpdateJson = $UpdateObj | ConvertTo-Json -Depth 6 -Compress
        $TempUpdateFile = Join-Path $PSScriptRoot "..\.secrets\temp-update.json"
        [System.IO.File]::WriteAllText($TempUpdateFile, $UpdateJson, (New-Object System.Text.UTF8Encoding($false)))

        Write-Host "Atualizando titulo, descricao SEO ($($Profile.NomeCompleto)) e tags do video $VideoId..." -ForegroundColor Cyan
        $UpdateResultFile = Join-Path $PSScriptRoot "..\.secrets\temp-update-res.json"
        & curl.exe -s -S -X PUT "https://www.googleapis.com/youtube/v3/videos?part=snippet" `
            -H "Authorization: Bearer $Token" `
            -H "Content-Type: application/json; charset=UTF-8" `
            --data-binary "@$TempUpdateFile" `
            -o $UpdateResultFile
        Remove-Item $TempUpdateFile, $UpdateResultFile -Force -ErrorAction SilentlyContinue

        if (-not $ArquivoThumb -or -not (Test-Path $ArquivoThumb)) {
            $ArquivoThumb = Join-Path $ThumbsDir "thumb-ultima-partida.png"
            Write-Host "Gerando thumbnail 1280x720 ($($Profile.NomeCurto))..." -ForegroundColor Yellow
            New-MatchThumbnail -Profile $Profile -T1 $Time1 -T2 $Time2 -G1 $Gols1 -G2 $Gols2 -Modo $ModoJogo -OutPath $ArquivoThumb -ActionImgPath $ImagemLance -ScoreboardImgPath $ImagemPlacar -CustomBarText $TextoBarraCustom
        }

        Write-Host "Aplicando thumbnail no video $VideoId..." -ForegroundColor Cyan
        $ThumbResFile = Join-Path $PSScriptRoot "..\.secrets\temp-thumb-res.json"
        & curl.exe -s -S -X POST "https://www.googleapis.com/upload/youtube/v3/thumbnails/set?videoId=$VideoId&uploadType=media" `
            -H "Authorization: Bearer $Token" `
            -H "Content-Type: image/png" `
            --data-binary "@$((Resolve-Path $ArquivoThumb).Path)" `
            -o $ThumbResFile
        $ThumbResRaw = Get-Content $ThumbResFile -Raw -ErrorAction SilentlyContinue
        Remove-Item $ThumbResFile -Force -ErrorAction SilentlyContinue
        if ($ThumbResRaw -match '"error"') {
            Write-Warning "Aviso da API de Thumbnail do YouTube: $ThumbResRaw"
        } else {
            Write-Host "Thumbnail aplicada com sucesso!" -ForegroundColor Green
        }

        Write-Host "Video atualizado: https://youtu.be/$VideoId" -ForegroundColor Green
    }

    "PostarVideo" {
        $RawVideoFile = Resolve-TargetVideo $ArquivoVideo
        $Profile = Get-GameProfile -InputJogo $Jogo -InputAno $Ano -InputRom $VersaoRom -VideoFileName $RawVideoFile.Name

        # Otimizar automaticamente videos de baixa resolucao (ex: 256x224) para 1440p60/1080p60 Pixel-Perfect antes do upload!
        $VideoFile = Optimize-VideoForYouTube -InputVideo $RawVideoFile -TargetQuality $QualidadeUpload
        $MimeType = if ($VideoFile.Extension -match "(?i)mp4") { "video/mp4" } else { "video/x-matroska" }

        if ($AgendarProximoSlot -and -not $DataPublicacao) {
            $DataPublicacao = Get-NextScheduleSlot
        }

        $Token = Get-AccessToken
        $Canal = Invoke-RestMethod -Uri "https://www.googleapis.com/youtube/v3/channels?part=snippet&mine=true" -Headers @{ Authorization = "Bearer $Token" }
        Write-Host "Publicando ($($Profile.NomeCompleto)) no canal: $($Canal.items[0].snippet.title) ($($Canal.items[0].id))" -ForegroundColor Cyan

        $Seo = Build-MatchSeoData -Profile $Profile -T1 $Time1 -T2 $Time2 -G1 $Gols1 -G2 $Gols2 -Modo $ModoJogo -Rom $VersaoRom -CustomTitle $TituloCustom -ExtraNote $NotaExtra -TeamsBio $SobreEquipes -Goalscorers $Goleadores

        $DescPath = Join-Path $PSScriptRoot "..\descricao-video.txt"
        [System.IO.File]::WriteAllText($DescPath, $Seo.Descricao, (New-Object System.Text.UTF8Encoding($false)))

        $StatusObj = @{
            selfDeclaredMadeForKids = $false
        }
        if ($DataPublicacao) {
            # Para agendamento no YouTube Data API v3, privacyStatus DEVE ser "private" + publishAt (ISO 8601)
            $StatusObj["privacyStatus"] = "private"
            $StatusObj["publishAt"]     = $DataPublicacao
            Write-Host "Agendando publicacao automatica no YouTube para: $DataPublicacao" -ForegroundColor Magenta
        } else {
            $StatusObj["privacyStatus"] = $Privacidade
        }

        $MetadataObj = @{
            snippet = @{
                title                = $Seo.Titulo
                description          = $Seo.Descricao
                tags                 = $Seo.Tags
                categoryId           = "20"
                defaultLanguage      = $(if ($Idioma -eq "EN") { "en" } else { "pt-BR" })
                defaultAudioLanguage = $(if ($Idioma -eq "EN") { "en" } else { "pt-BR" })
            }
            status  = $StatusObj
        }

        $MetadataJson = $MetadataObj | ConvertTo-Json -Depth 6 -Compress
        $TempMetaFile = Join-Path $PSScriptRoot "..\.secrets\temp-metadata.json"
        [System.IO.File]::WriteAllText($TempMetaFile, $MetadataJson, (New-Object System.Text.UTF8Encoding($false)))

        Write-Host "1/3 Iniciando sessao de upload resumivel no YouTube..." -ForegroundColor Cyan
        $HeadersFile = Join-Path $PSScriptRoot "..\.secrets\temp-headers.txt"
        $InitBodyFile = Join-Path $PSScriptRoot "..\.secrets\temp-init-body.txt"

        & curl.exe -s -S -D $HeadersFile -o $InitBodyFile -X POST `
            "https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status" `
            -H "Authorization: Bearer $Token" `
            -H "Content-Type: application/json; charset=UTF-8" `
            -H "X-Upload-Content-Length: $($VideoFile.Length)" `
            -H "X-Upload-Content-Type: $MimeType" `
            --data-binary "@$TempMetaFile"

        Remove-Item $TempMetaFile -Force -ErrorAction SilentlyContinue

        $HeadersLines = Get-Content $HeadersFile
        $LocationLine = $HeadersLines | Where-Object { $_ -match "^(?i)Location:\s*(.+)$" } | Select-Object -Last 1
        if (-not $LocationLine) {
            $ErrBody = Get-Content $InitBodyFile -Raw -ErrorAction SilentlyContinue
            throw "Falha ao obter URL de upload. Resposta: $ErrBody"
        }
        $UploadUrl = ($LocationLine -replace "^(?i)Location:\s*", "").Trim()
        Remove-Item $HeadersFile, $InitBodyFile -Force -ErrorAction SilentlyContinue

        $SizeMB = [math]::Round($VideoFile.Length / 1MB, 2)
        Write-Host "2/3 Enviando video '$($VideoFile.Name)' ($SizeMB MB) via curl.exe streaming..." -ForegroundColor Yellow

        $ResultFile = Join-Path $PSScriptRoot "..\.secrets\temp-result.json"
        & curl.exe -g -s -S -X PUT $UploadUrl `
            -H "Authorization: Bearer $Token" `
            -H "Content-Type: $MimeType" `
            -T $VideoFile.FullName `
            -o $ResultFile

        $ResultRaw = [System.IO.File]::ReadAllText($ResultFile, [System.Text.Encoding]::UTF8)
        Remove-Item $ResultFile -Force -ErrorAction SilentlyContinue

        $VideoResp = $ResultRaw | ConvertFrom-Json
        if (-not $VideoResp.id) {
            throw "Erro no upload do video: $ResultRaw"
        }

        if (-not $ArquivoThumb -or -not (Test-Path -LiteralPath $ArquivoThumb)) {
            $ArquivoThumb = Join-Path $ThumbsDir "thumb-ultima-partida.png"
            Write-Host "3/3 Gerando thumbnail original in-game ($($Profile.NomeCurto))..." -ForegroundColor Yellow
            $UsedSmart = New-OriginalGameplayThumbnail -VideoPath $RawVideoFile.FullName -OutPath $ArquivoThumb
            if (-not $UsedSmart) {
                New-MatchThumbnail -Profile $Profile -T1 $Time1 -T2 $Time2 -G1 $Gols1 -G2 $Gols2 -Modo $ModoJogo -OutPath $ArquivoThumb -ActionImgPath $ImagemLance -ScoreboardImgPath $ImagemPlacar -CustomBarText $TextoBarraCustom
            }
        }

        Write-Host "Aplicando thumbnail no video $($VideoResp.id)..." -ForegroundColor Cyan
        $ThumbResFile = Join-Path $PSScriptRoot "..\.secrets\temp-thumb-res.json"
        & curl.exe -s -S -X POST "https://www.googleapis.com/upload/youtube/v3/thumbnails/set?videoId=$($VideoResp.id)&uploadType=media" `
            -H "Authorization: Bearer $Token" `
            -H "Content-Type: image/png" `
            --data-binary "@$((Resolve-Path $ArquivoThumb).Path)" `
            -o $ThumbResFile
        $ThumbResRaw = Get-Content $ThumbResFile -Raw -ErrorAction SilentlyContinue
        Remove-Item $ThumbResFile -Force -ErrorAction SilentlyContinue

        $StatusFinal = if ($DataPublicacao) { "scheduled ($DataPublicacao)" } else { $Privacidade }
        Save-AgendaEntry -VideoId $VideoResp.id -Titulo $Seo.Titulo -Arquivo $VideoFile.Name -Status $StatusFinal -PublishAt $DataPublicacao

        # Se a ROM possuir link oficial de download cadastrado, posta comentario imediato contendo APENAS o link
        $RomUrl = Get-RomDownloadLink "$($Profile.NomeCompleto) $VersaoRom $($RawVideoFile.Name)"
        if ($RomUrl) {
            [void](Invoke-PostRomDownloadComment -Token $Token -VideoId $VideoResp.id -DownloadUrl $RomUrl -PublishAt $DataPublicacao -Titulo $Seo.Titulo)
        }

        Write-Host "======================================================" -ForegroundColor Green
        Write-Host "VIDEO ENVIADO COM SUCESSO!" -ForegroundColor Green
        Write-Host "Canal    : $($Canal.items[0].snippet.title)" -ForegroundColor Cyan
        Write-Host "Titulo   : $($Seo.Titulo)" -ForegroundColor White
        Write-Host "Status   : $StatusFinal" -ForegroundColor Yellow
        Write-Host "ID       : $($VideoResp.id)" -ForegroundColor White
        Write-Host "Link     : https://youtu.be/$($VideoResp.id)" -ForegroundColor Cyan
        Write-Host "Studio   : https://studio.youtube.com/video/$($VideoResp.id)/edit" -ForegroundColor Yellow
        Write-Host "======================================================" -ForegroundColor Green
    }
}
