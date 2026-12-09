---
name: publicar-video-youtube
description: >-
  Use esta skill sempre que o usuário pedir para postar, subir, agendar, atualizar ou
  preparar vídeos de gameplay no YouTube para o canal Skimboll2001 (ISSD,
  ROMHACKs de ISSD, eFootball, EAFC ou FIFA). Ensina como extrair o placar dos
  últimos segundos do vídeo, identificar a ROMHACK, gerar a thumbnail e publicar
  ou agendar nos horários fixos (06:00 e 17:30) sem mencionar Nintendo ou Konami.
---

# Publicar e Agendar Vídeos no YouTube — Canal Skimboll2001

Siga este procedimento passo a passo sempre que o usuário colocar vídeos novos no repositório ou pedir para postar/agendar partidas no YouTube.

## ⚠️ Regra de Ouro (Restrição de Marcas)
**JAMAIS** escreva `Nintendo`, `Super Nintendo`, `SNES`, `Super Famicom` ou `Konami` no título, na descrição, nas tags, nas hashtags ou na thumbnail.

## 🎬 Qualidade Máxima Automática (`1440p60` 2K Pixel-Perfect)
- Gravações brutas de emuladores 16-bit costumam vir em `256x224`, o que faria o YouTube travar o vídeo em `240p` borrado.
- O `scripts/youtube.ps1` possui a função `Optimize-VideoForYouTube` (ativa por padrão com `-QualidadeUpload "1440p"`), que detecta vídeos abaixo de `1080p` e faz o **upscale automático para `2560x1440` a 60fps (`1440p60` 2K)** usando `scale=2560:1440:flags=neighbor` (Nearest-Neighbor Pixel-Perfect, mantendo cada pixel 100% nítido sem borrar) e aceleração de hardware (`h264_qsv`), forçando o codec **VP9** de alta taxa de bits no YouTube.

## ⏰ Regra de Agendamento — Melhores Horários de Pico do YouTube (2 por Dia)
- **NUNCA** publique de madrugada ou manhã cedo (como `06:00` ou domingo cedo). Tanto **partidas completas** quanto **Shorts** seguem **2 horários de pico por dia** (`-03:00`) conforme o dia da semana:
  - **Partidas Completas (`-AgendarProximoSlot`):** Seg–Qui `12:00` / `19:00` | Sex `14:00` / `19:30` | Sáb `11:00` / `18:00` | Dom `11:30` / `18:30`.
  - **YouTube Shorts (2/dia, intercalados):** Seg–Qui `13:00` / `20:30` | Sex `15:00` / `21:00` | Sáb `14:00` / `20:00` | Dom `15:00` / `20:30`.
- **Variedade de Texto e SEO Alemão (DE):** Varie sempre bastante títulos, chamadas e descrições — nunca repita clichês como *"no apagar das luzes"*. Em jogos de **Deutscher Fussball** ou da **Alemanha**, inclua trechos em alemão e palavras-chave voltadas à audiência da Alemanha (`Deutschland`, `Deutscher Fußball`, `Bundesliga`, `DFB`, `Retro Fußball`, `16-Bit Fußball`, `Tore`, `Highlights`, `Länderspiel`, etc.).
- **Comentário Automático com Link da ROM (SOMENTE o link):** Ao publicar vídeos ou Shorts das ROMs com download cadastrado (`Futebol Brasileiro 2007`, `Futebol Brasileiro 2008`, `Futebol Brasileiro 2011`, `Futebol Brasileiro 2015`, `Brasileirão 2023`, `Fútbol Argentino 96`, `World Cup 1998 - França`), poste um comentário logo em seguida contendo **apenas o link da ROM (sem mais texto)** via `scripts/youtube.ps1` / `scripts/shorts.ps1`.
- **Goleadores Obrigatórios na Descrição:** Sempre informe o nome de **todos os jogadores que marcaram gols** na descrição do vídeo (via parâmetro `-Goleadores` no `scripts/youtube.ps1`).
- **Shorts de Lances que NÃO São Gols (Formato Chamativo) + 1 Short Diário de "Melhores Momentos":**
  - Crie Shorts chamativos de defesas difíceis, cartões vermelhos/expulsões, quase-gols, dribles e faltas perigosas usando `"style": "hype"` no `shorts-fila.json`.
  - **OBRIGATÓRIO (Tarefa Diária):** Crie **1 Short por dia de "Melhores Momentos"** usando `"style": "highlights"` + array `"clips": [{ "startSec": ..., "durationSec": ... }, ...]` no `shorts-fila.json`, combinando 4 a 6 cortes rápidos de jogadas, gols, cartões e eventos das partidas do canal (ex.: slot das `17:00`/`17:30`, somando até 3 Shorts/dia quando houver fila grande).
- O agendamento é feito nativamente na API do YouTube (`status.privacyStatus = "private"` + `status.publishAt = "YYYY-MM-DDTHH:mm:ss-03:00"`), de modo que o próprio YouTube libera o vídeo no horário exato mesmo com o computador desligado.

## Passo 1: Localizar o Vídeo e Extrair os Quadros Finais (`ffmpeg`)
1. Se o usuário deixou o arquivo `.mkv` ou `.mp4` na raiz do projeto, mova-o para a pasta `videos/`.
2. Extraia os quadros da partida e os últimos segundos do vídeo (onde aparece o placar final):
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\youtube.ps1 -Acao ExtrairFrames -ArquivoVideo ".\videos\nome-do-video.mkv"
   ```

## Passo 2: Ler o Placar Final, Gerar a Thumbnail Real In-Game e Falar Sobre as Equipes
1. Use `read_file` para visualizar as imagens geradas em `.secrets/frames/`:
   - Veja `final_menos_8s.png`, `final_menos_5s.png` ou `final_menos_10s.png` para ler o **Placar Final**, estatísticas e autores dos gols.
   - Veja `lance_partida.png` para conferir o visual do campo e o HUD da partida.
2. Identifique qual jogo ou **ROMHACK** está sendo jogado consultando o [Catálogo de Jogos e ROMHACKs](./references/catalogo-jogos-e-roms.md).
3. **Thumbnail Real In-Game (100% Original e Automática):** Não use templates fixos repetitivos. O `scripts/youtube.ps1` chama automaticamente `scripts/smart_thumb.py` para selecionar o melhor frame real da partida (`1280×720` Pixel-Perfect) mostrando **jogadores em ação + placar real do jogo no topo** (garantindo originalidade total em centenas de vídeos).
4. **Falar Sempre Sobre as Equipes:** Adicione os perfis das equipes em `$IssdTeamProfiles` / `$IssdTeamKeywords` no `scripts/youtube.ps1` (ou passe `-SobreEquipes`) e **sempre fale sobre a história, tradição, estádio, cores e curiosidades das duas equipes** na descrição do vídeo e na resposta ao usuário.

## Passo 3: Publicar Imediatamente ou Agendar no Próximo Slot (06:00 / 17:30)
- **Para postar imediatamente (`public`):**
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\scripts\youtube.ps1 `
    -Acao PostarVideo `
    -ArquivoVideo ".\videos\partida.mkv" `
    -Jogo "ISSD Champions League" -Ano "2026" `
    -Time1 "Borussia Dortmund" -Time2 "Bayern de Munique" -Gols1 0 -Gols2 0 `
    -Privacidade "public"
  ```
- **Para agendar no próximo horário disponível (`06:00` ou `17:30`):**
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\scripts\youtube.ps1 `
    -Acao PostarVideo `
    -ArquivoVideo ".\videos\partida.mkv" `
    -Jogo "ISSD Ronaldinho Soccer" -Ano "99" `
    -Time1 "Brasil 99" -Time2 "França 98" -Gols1 1 -Gols2 0 `
    -AgendarProximoSlot
  ```

## Passo 4: Validar Agenda e Fazer Commit/Push
1. Confira a fila agendada com:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\youtube.ps1 -Acao ListarAgenda
   ```
2. Faça `git add`, `git commit` e `git push` das atualizações em `agenda-publicacoes.json` e templates.
