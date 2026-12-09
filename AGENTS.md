# Regras Globais do Repositório — Canal Skimboll2001 (`AGENTS.md`)

Este repositório gerencia a identidade visual, a geração automática de thumbnails (`1280×720`) e a publicação automatizada de vídeos no YouTube para o canal **Skimboll2001** (`UCR1UuLEs-n55oz85e7Lc5gg`).

## 🚫 1. RESTRIÇÃO ABSOLUTA DE MARCAS (OBRIGATÓRIO)
- **NUNCA utilize ou escreva** as palavras **`Nintendo`**, **`Super Nintendo`**, **`SNES`**, **`Super Famicom`** ou **`Konami`** em títulos, descrições, tags, hashtags, miniaturas (thumbnails), banners, overlays ou documentação.
- Para referenciar o estilo retrô ou o jogo clássico, utilize exclusivamente termos como **`ISSD`**, **`International Superstar Soccer Deluxe`**, **`16-Bit`**, **`Futebol Retrô`** ou o nome específico da **ROMHACK**.

## 🤖 2. SKILLS DISPONÍVEIS NESTE REPOSITÓRIO
Sempre consulte as skills em `.agents/skills/` ao executar tarefas:
- [publicar-video-youtube](file:///c:/Users/marty/skimboll2001/.agents/skills/publicar-video-youtube/SKILL.md): Procedimento completo para extrair o placar dos últimos segundos do vídeo, identificar a versão/ROMHACK, gerar a thumbnail, montar o SEO e publicar no YouTube.
- [identidade-visual-skimboll](file:///c:/Users/marty/skimboll2001/.agents/skills/identidade-visual-skimboll/SKILL.md): Diretrizes da Logo Oficial (`20 ▽S 01 SKIMBOLL`), cores (`#D21D1D` e `#F4E600`) e layout de thumbnails estilo *ninjaissd* / *Angelo Salles International Cup Deluxe*.

## 🎮 3. CATÁLOGO DE JOGOS E ROMHACKS DO CANAL
O canal publica partidas completas dos seguintes jogos (suportados nativamente por `scripts/youtube.ps1`):
- **ISSD Clássico e ROMHACKs:**
  - `ISSD` (*International Superstar Soccer Deluxe* normal)
  - `ISSD Charmoso Gauchão - ANO` (Campeonato Gaúcho ROMHACK)
  - `ISSD Deutscher Fussball - ANO` (Campeonato Alemão ROMHACK)
  - `ISSD Champions League - ANO` (Champions League ROMHACK)
  - `ISSD Mundial de Clubes - ANO` (Mundial de Clubes ROMHACK)
  - `ISSD World Cup - ANO` (Copa do Mundo ROMHACK / Equipe Falcon ou World Cup 1998 - França)
  - `ISSD Campeonato Brasileiro 95`, `96`, `97`, `98`, `99`
  - `ISSD Futebol Brasileiro 95`, `96`, `97`, `98`, `99`, `2007`, `2008`, `2010`, `2011`, `2012`, `2015`
  - `ISSD Libertadores 2020` (`LB2020_FINAL`)
  - `ISSD Brasileirão 2023`
  - `ISSD Fútbol Argentino 96`
  - `ISSD Ronaldinho Soccer - ANO`
  - `ISSD Extended Brasil Popular - ANO` (Campeonato Brasileiro com muitos times ROMHACK)
  - `ISSD Extended` (jogo normal com mais seleções atualizadas)
  - `ISSD Extended - ANO` (jogo extended com as escalações atualizadas do ano)
- **Outros Jogos de Futebol:**
  - `eFootball`
  - `EAFC` (*EA Sports FC*)
  - `FIFA`

## 🔄 4. FLUXO DE TRABALHO, THUMBNAIL 16-BIT, HISTÓRIA DAS EQUIPES, AGENDA (06:00 / 17:30) E GIT (OBRIGATÓRIO)
1. **Detecção Automática nos Últimos Segundos:** Quando o usuário colocar vídeos em `videos/` e pedir para postar ou agendar, **não pergunte qual foi a partida nem o placar**. Execute `-Acao ExtrairFrames` no `scripts/youtube.ps1` e leia as imagens geradas em `.secrets/frames/` para identificar os dois times, a ROMHACK e o placar final.
2. **Thumbnail 100% Original In-Game (Escala para Centenas de Vídeos):** Para evitar thumbnails repetitivas, **NÃO use molduras/templates fixos ou textos sobrepostos**. Use sempre o selecionador inteligente [smart_thumb.py](file:///c:/Users/marty/skimboll2001/scripts/smart_thumb.py) (integrado por padrão ao `scripts/youtube.ps1`), que analisa automaticamente dezenas de quadros do vídeo e extrai em `1280×720` Pixel-Perfect o melhor frame real da partida mostrando **jogadores em ação e o placar real no topo** (priorizando a segunda metade do jogo com gols no placar). Assim cada vídeo fica 100% original e único.
3. **Falar Sempre Sobre as Equipes em Campo e Listar Todos os Goleadores:** Em toda publicação (tanto na descrição do vídeo no YouTube via `scripts/youtube.ps1` quanto na resposta ao usuário), apresente sempre:
   - Um resumo sobre as duas equipes que jogam (história, cidade/região, estádio, cores tradicionais, apelidos e destaques na partida);
   - **OBRIGATÓRIO:** O **nome completo/in-game de TODOS os jogadores que marcaram os gols na partida** (com minuto/tempo, usando o parâmetro `-Goleadores` no `scripts/youtube.ps1`).
4. **Agenda Otimizada nos Melhores Horários do YouTube (2 por Dia, Sem Madrugada/Manhã Cedo):**
   - Tanto **partidas completas** quanto **YouTube Shorts** são publicados **2 vezes por dia** nos horários de maior movimento do YouTube Brasil (`-03:00`), variando conforme o dia da semana (nunca de madrugada ou manhã cedo, especialmente aos domingos):
     - **Partidas Completas (`scripts/youtube.ps1 -AgendarProximoSlot`):**
       - **Segunda a Quinta:** `12:00` e `19:00`
       - **Sexta-feira:** `14:00` e `19:30`
       - **Sábado:** `11:00` e `18:00`
       - **Domingo:** `11:30` e `18:30`
     - **YouTube Shorts (`scripts/shorts.ps1`):**
       - **Shorts regulares (2/dia, intercalados):** Seg–Qui `13:00` e `20:30` | Sex `15:00` e `21:00` | Sáb `14:00` e `20:00` | Dom `15:00` e `20:30`
       - **OBRIGATÓRIO — 1 Short Diário de "Melhores Momentos" (`style: "highlights"`, multi-cortes com `clips: [...]`):** Todo dia deve ser publicado **1 Short de "Melhores Momentos"** (ex.: `17:00` / `17:30`) compilando 4 a 6 cortes rápidos de jogadas, gols, defesas, cartões e eventos marcantes das partidas do canal (podendo elevar o total diário de Shorts para 3/dia nos próximos dias para agilizar a fila).
5. **Links de Download das ROMs e Comentário Automático (SOMENTE o Link):**
   - Sempre que postar vídeo ou Short de uma ROM com link cadastrado abaixo, adicione um **comentário rápido logo após o post contendo APENAS o link para download (sem mais texto)**:
     - **ISSD Futebol Brasileiro 2007:** `https://www.mediafire.com/file/9m5owdmf27ab75m/ISSD-Futbol+Brasileiro+2007.smc/file`
     - **ISSD Futebol Brasileiro 2008:** `https://www.mediafire.com/file/5lmd0pvki85r2c3/ISSD-Futbol+Brasileiro+2008.smc/file`
     - **ISSD Futebol Brasileiro 2011:** `https://www.mediafire.com/file/7cqy178r9zq3lxj/ISSD-Futbol+Brasileiro+2011.smc/file`
     - **ISSD Futebol Brasileiro 2015:** `https://www.mediafire.com/file/3xhpteji4oqk50o/ISSD-Futbol+Brasileiro+2015.smc/file`
     - **ISSD Brasileirão 2023:** `https://www.mediafire.com/file/l9ai0m568uufzwa/International+Superstar+Soccer+Deluxe++Brasileirão+2023.smc/file`
     - **ISSD Fútbol Argentino 96:** `https://www.mediafire.com/file/f9d5d79mzw60pke/ISSD-Futbol+Argentino+96.smc/file`
     - **ISSD World Cup 1998 - França:** `https://www.mediafire.com/file/qr15g6mgxlvh827/ISSD-World+cup+1998-Francia.smc/file`
6. **Variedade Criativa de Texto, Shorts de Lances Não-Gol e SEO Bilíngue para Alemanha (OBRIGATÓRIO):**
   - Varie sempre bastante os títulos, chamadas das thumbnails/Shorts e descrições! **Não repita expressões clichês** (como *"no apagar das luzes"*). Alterne naturalmente entre expressões variadas como *"no finalzinho"*, *"nos acréscimos"*, *"no último suspiro"*, *"na reta final"*, *"estouro do cronômetro"*, *"bomba no ângulo"*, *"golaço de placa"*, *"virada emocionante"*, *"frieza na cara do gol"*, etc.
   - **Shorts de Lances que NÃO são Gols (`style: "hype"` em `scripts/shorts.ps1`):** Crie também Shorts chamativos de momentos que não são gols (defesaças de goleiro, expulsões/cartões vermelhos, carrinhos violentos, dribles, quase-gols, cobranças de falta/escanteio dramáticas e bugs curiosos) com layout de gancho visual para prender a atenção nos primeiros segundos.
   - **Audiência Alemã (`Deutscher Fussball` ou Seleção da Alemanha):** Sempre que o vídeo for de `ISSD Deutscher Fussball` ou envolver a Seleção Alemã / clubes alemães, inclua **blocos/trechos em alemão** na descrição e muitas palavras-chave voltadas ao público da Alemanha (`Deutschland`, `Deutsche Nationalmannschaft`, `Deutscher Fußball`, `Bundesliga`, `DFB`, `Fußball`, `Retro Fußball`, `16-Bit Fußball`, `Klassiker`, `Tore`, `Highlights`, `Länderspiel`, `Fußballspiel`, `ISSD Deutsch`, etc. — mantendo sempre ZERO menções a marcas proibidas).
7. **Vídeos Fora do Git:** Todos os vídeos (`.mkv`, `.mp4`) devem ficar em `videos/` e permanecer no `.gitignore`.
8. **Publicação no Bilibili (`scripts/bilibili.ps1` + `biliup-rs`):** O repositório também suporta upload e agendamento no **Bilibili** via `scripts/bilibili.ps1` (usando `.secrets/bin/biliup.exe` e `.secrets/bilibili-cookies.json`, ambos fora do Git), reaproveitando o `smart_thumb.py` e gerando SEO em chinês + português/inglês/alemão com bloqueio automático de marcas proibidas (inclusive em chinês).
9. **Commit & Push Sempre:** Após qualquer alteração em scripts, documentação, `agenda-publicacoes.json`, `agenda-bilibili.json`, `shorts-fila.json` ou templates, faça sempre `git add`, `git commit` e `git push`.
