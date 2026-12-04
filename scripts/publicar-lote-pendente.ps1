<#
.SYNOPSIS
    Publica/agenda em lote as 4 partidas pendentes (FB98, FB2008 e 2x Argentino 96) + os 12 Shorts pendentes (#21 a #32, max 3/dia)
    e posta automaticamente os comentarios com apenas o link da ROM quando aplicavel.
#>
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$AgendaPath = Join-Path $RepoRoot "agenda-publicacoes.json"
$FilaPath   = Join-Path $RepoRoot "shorts-fila.json"

function Get-PostedIdByFile([string]$Pattern) {
    if (-not (Test-Path $AgendaPath)) { return $null }
    $ag = @(Get-Content $AgendaPath -Raw -Encoding UTF8 | ConvertFrom-Json)
    $m = $ag | Where-Object { $_.arquivo -match $Pattern } | Select-Object -Last 1
    if ($m) { return $m.videoId }
    return $null
}

# 1. Brasil 97 2 x 1 America B (FB 98 - Cleber Machado)
if (-not (Get-PostedIdByFile "BRASIL 2x1 AMERICA B")) {
    & "$PSScriptRoot\youtube.ps1" -Acao PostarVideo `
        -ArquivoVideo ".\videos\ISSD-Futbol Brasileiro 98 [CLÉBERMACHADO]-261203-172525 BRASIL 2x1 AMERICA B.mkv" `
        -Jogo "ISSD Futebol Brasileiro" -Ano "98" `
        -Time1 "Brasil 97" -Time2 "América B" -Gols1 2 -Gols2 1 `
        -ModoJogo "Futebol Brasileiro 98 (Cléber Machado)" `
        -VersaoRom "ISSD Futebol Brasileiro 98 (Narração Cléber Machado)" `
        -NotaExtra "CLASSICA ROMHACK ISSD FUTEBOL BRASILEIRO 98 COM A NARRACAO DE CLEBER MACHADO! Partida disputada sob neve entre Brasil 97 (Ronaldo, Cafu, Roberto Carlos, Dunga, Juninho, Taffarel) e America B (Ortega, Asprilla, Caniggia, Lalas). Ortega abriu o placar de penalti logo aos 0:50, mas Ronaldo Fenomeno comandou a virada com dois gols (1oT 4:17 e 2oT 2:07) mesmo com 1 jogador expulso!" `
        -TagsExtras @("Futebol Brasileiro 98", "Cleber Machado", "Brasil 97", "Ronaldo Fenomeno", "America B", "Ariel Ortega", "Taffarel", "Asprilla") `
        -ArquivoThumb ".\identidade-visual\03-thumbnails-templates\gameplay-originais\thumb-brasil97-2x1-americab.png" `
        -AgendarProximoSlot
}

# 2. Sport 1 x 3 Internacional (FB 2008 - Cleber Machado)
if (-not (Get-PostedIdByFile "SPORT 1x3 INTERNACIONAL")) {
    & "$PSScriptRoot\youtube.ps1" -Acao PostarVideo `
        -ArquivoVideo ".\videos\ISSD-Futbol Brasileiro 2008-261204-161225 SPORT 1x3 INTERNACIONAL.mkv" `
        -Jogo "ISSD Futebol Brasileiro" -Ano "2008" `
        -Time1 "Sport" -Time2 "Internacional" -Gols1 1 -Gols2 3 `
        -ModoJogo "Futebol Brasileiro 2008 (Cléber Machado)" `
        -VersaoRom "ISSD Futebol Brasileiro 2008 (Narração Cléber Machado)" `
        -NotaExtra "ISSD FUTEBOL BRASILEIRO 2008 COM NARRACAO DE CLEBER MACHADO! Enilton colocou o Sport na frente, mas o Internacional (20 chutes a gol) reagiu com Nilmar no finalzinho do 1o tempo (4:50), virou com Gil (2oT 3:19) e Alex (MC #10) fechou a conta nos acrescimos!" `
        -TagsExtras @("Futebol Brasileiro 2008", "Cleber Machado", "Sport", "Internacional", "Nilmar", "Alex", "Gil", "Enilton", "Brasileirao 2008") `
        -ArquivoThumb ".\identidade-visual\03-thumbnails-templates\gameplay-originais\thumb-sport-1x3-internacional.png" `
        -AgendarProximoSlot
}

# 3. Rosario Central 2 x 3 Flamengo (Futbol Argentino 96)
if (-not (Get-PostedIdByFile "ROSARIO 2x3 FLAMENGO")) {
    & "$PSScriptRoot\youtube.ps1" -Acao PostarVideo `
        -ArquivoVideo ".\videos\ISSD-Futbol Argentino 96-261204-163805 ROSARIO 2x3 FLAMENGO.mkv" `
        -Jogo "ISSD Futbol Argentino" -Ano "96" `
        -Time1 "Rosario Central" -Time2 "Flamengo" -Gols1 2 -Gols2 3 `
        -ModoJogo "Fútbol Argentino 96" `
        -VersaoRom "ISSD Fútbol Argentino 96" `
        -NotaExtra "JOGACO ELETRIZANTE NO ISSD FUTBOL ARGENTINO 96! Romario abriu o placar pro Mengao, Boasso virou pro Rosario Central com dois gols antes do intervalo, mas Rodrigo empatou com 13 segundos do 2o tempo e Romario decretou a virada heroica por 3 a 2 mesmo com DOIS jogadores expulsos no Flamengo (22 finalizacoes rubro-negras)!" `
        -TagsExtras @("Futbol Argentino 96", "Rosario Central", "Flamengo", "Romario", "Rodrigo", "Boasso", "Virada Historica") `
        -ArquivoThumb ".\identidade-visual\03-thumbnails-templates\gameplay-originais\thumb-rosario-2x3-flamengo.png" `
        -AgendarProximoSlot
}

# 4. Independiente 6 x 1 Racing (Classico de Avellaneda - Futbol Argentino 96)
if (-not (Get-PostedIdByFile "INDEPENDIENTE 6x1 RACING")) {
    & "$PSScriptRoot\youtube.ps1" -Acao PostarVideo `
        -ArquivoVideo ".\videos\ISSD-Futbol Argentino 96-261204-170242 INDEPENDIENTE 6x1 RACING.mkv" `
        -Jogo "ISSD Futbol Argentino" -Ano "96" `
        -Time1 "Independiente" -Time2 "Racing" -Gols1 6 -Gols2 1 `
        -ModoJogo "Clássico de Avellaneda • Argentino 96" `
        -VersaoRom "ISSD Fútbol Argentino 96" `
        -NotaExtra "MASSACRE NO CLASSICO DE AVELLANEDA PELO ISSD FUTBOL ARGENTINO 96! O Independiente bombardeou com 33 chutes a gol contra 2 do Racing: Molina abriu o placar, Albeiro 'El Palomo' Usuriaga brilhou com um POKER (4 gols!), Guerrero fez o sexto e Esteban Fuertes descontou no finalzinho para La Academia!" `
        -TagsExtras @("Futbol Argentino 96", "Independiente", "Racing", "Classico de Avellaneda", "Usuriaga", "Molina", "Guerrero", "Fuertes") `
        -ArquivoThumb ".\identidade-visual\03-thumbnails-templates\gameplay-originais\thumb-independiente-6x1-racing.png" `
        -AgendarProximoSlot
}

# 5. Vincula os IDs reais das partidas completas nos Shorts #21..#32 e publica a fila de Shorts
$idFb98 = Get-PostedIdByFile "BRASIL 2x1 AMERICA B"
$idFb08 = Get-PostedIdByFile "SPORT 1x3 INTERNACIONAL"
$idRos  = Get-PostedIdByFile "ROSARIO 2x3 FLAMENGO"
$idInd  = Get-PostedIdByFile "INDEPENDIENTE 6x1 RACING"

$Fila = Get-Content $FilaPath -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($s in $Fila) {
    if ($s.id -in 21, 22, 23 -and $idFb98) { $s.fullVideoId = $idFb98 }
    if ($s.id -in 26, 29, 30 -and $idFb08) { $s.fullVideoId = $idFb08 }
    if ($s.id -in 25, 27, 31 -and $idRos)  { $s.fullVideoId = $idRos }
    if ($s.id -in 24, 28, 32 -and $idInd)  { $s.fullVideoId = $idInd }
}
[System.IO.File]::WriteAllText($FilaPath, ($Fila | ConvertTo-Json -Depth 6), (New-Object System.Text.UTF8Encoding($false)))

& "$PSScriptRoot\shorts.ps1" -Acao PublicarFila
Write-Host "Lote completo finalizado!" -ForegroundColor Green
