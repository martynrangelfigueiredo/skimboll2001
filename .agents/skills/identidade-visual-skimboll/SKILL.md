---
name: identidade-visual-skimboll
description: >-
  Use esta skill quando o usuário pedir para criar, editar ou ajustar thumbnails,
  logos, banners, watermarks, overlays ou elementos gráficos do canal Skimboll2001.
  Define as cores (#D21D1D e #F4E600), a Logo Oficial (20 ▽S 01 SKIMBOLL), a
  watermark (▽S), o banner visual estilo International Skimboll Soccer Deluxe e
  as thumbnails discretas que destacam o vídeo.
---

# Identidade Visual, Banner, Watermark e Thumbnails — Canal Skimboll2001

## 1. Logo Oficial, Watermark e Paleta de Cores
- **Logo Oficial Completa:** [logo-oficial-skimboll2001.png](file:///c:/Users/marty/skimboll2001/identidade-visual/01-logos-e-avatar/logo-oficial-skimboll2001.png) (`20 ▽S 01 SKIMBOLL` + *Skimboll desde 2001 / seit 2001 / since 2001 / 自 2001 年*).
- **Watermark do Vídeo (Marca d'água YouTube):**
  - [watermark-youtube-transparente.png](file:///c:/Users/marty/skimboll2001/identidade-visual/01-logos-e-avatar/watermark-youtube-transparente.png) (`800×800` PNG com fundo externo transparente, triângulo invertido amarelo `#F4E600`, interior vermelho `#D21D1D` e letra `S` amarela).
  - [watermark-youtube-vazado.png](file:///c:/Users/marty/skimboll2001/identidade-visual/01-logos-e-avatar/watermark-youtube-vazado.png) (`800×800` PNG totalmente vazado apenas com o contorno do triângulo e o `S` amarelo).
  - [watermark-youtube-150x150.png](file:///c:/Users/marty/skimboll2001/identidade-visual/01-logos-e-avatar/watermark-youtube-150x150.png) (`150×150` PNG para upload rápido no YouTube Studio).
- **Restrição Absoluta:** Nunca referenciar `Nintendo`, `Super Nintendo`, `SNES`, `Super Famicom` ou `Konami`.

## 2. Banner do Canal (`2560×1440`) — 100% Visual (*International Skimboll Soccer Deluxe*)
- **Arquivos:**
  - [banner-youtube-2560x1440.png](file:///c:/Users/marty/skimboll2001/identidade-visual/02-banners-youtube/banner-youtube-2560x1440.png) (Arte pronta para upload no YouTube com área segura `1546×423` centralizada).
  - [Gemini_Generated_Image_9ann3e9ann3e9ann.jpeg](file:///c:/Users/marty/skimboll2001/identidade-visual/02-banners-youtube/Gemini_Generated_Image_9ann3e9ann3e9ann.jpeg) (Arte visual completa com jogadores 16-bit + `INTERNATIONAL SKIMBOLL SOCCER DELUXE`, limpa de qualquer selo de terceiros).
  - [banner-youtube-2560x1440.svg](file:///c:/Users/marty/skimboll2001/identidade-visual/02-banners-youtube/banner-youtube-2560x1440.svg) (Versão vetorial sem frases descritivas, focada no visual clássico do jogo).

## 3. Thumbnails (`1280×720` PNG) — Frame Real In-Game 100% Original (Padrão Oficial)
Para escalar para centenas de vídeos mantendo cada partida visualmente única e autêntica (sem parecer template repetitivo):
- **Regra Oficial:** As thumbnails dos vídeos longos são geradas automaticamente pelo script [smart_thumb.py](file:///c:/Users/marty/skimboll2001/scripts/smart_thumb.py) (integrado ao `scripts/youtube.ps1`), que analisa dezenas de quadros reais do vídeo e seleciona automaticamente o melhor momento in-game em tela cheia (`1280×720` Nearest-Neighbor Pixel-Perfect) contendo:
  - **Placar real e escudos/bandeiras visíveis no topo** (priorizando momentos da 2ª metade já com gols no placar);
  - **Jogadores em ação no gramado** (disputa de bola, ataque, defesa, neve, chuva ou sol, sem banners de `GOAL`/`PAUSE` cobrindo o centro);
  - **Visual 100% limpo e original do jogo** (sem molduras pretas fixas, sem caixas de texto repetitivas por cima).
- **Shorts (`1080×1920`):** Manter textos dentro da área segura central (`MaxWidth <= 760 px`) para não sofrer corte lateral nos cards do feed mobile do YouTube.
- *(Os templates Box-Art antigos permanecem arquivados em `identidade-visual/03-thumbnails-templates/` apenas para uso eventual em banners ou especiais.)*
