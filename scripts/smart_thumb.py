import subprocess
import os
import glob
import sys
import json
import hashlib

def find_ffmpeg():
    paths = glob.glob(os.path.join(os.environ.get("LOCALAPPDATA", ""), "Microsoft", "WinGet", "Packages", "**", "ffmpeg.exe"), recursive=True)
    return paths[0] if paths else "ffmpeg"

FFMPEG = find_ffmpeg()

def get_duration(video_path):
    res = subprocess.run([FFMPEG, "-i", video_path], capture_output=True, text=True)
    for line in res.stderr.splitlines():
        if "Duration:" in line:
            part = line.split("Duration:")[1].split(",")[0].strip()
            h, m, s = part.split(":")
            return float(h) * 3600 + float(m) * 60 + float(s)
    return 600.0

def score_gameplay_frame(buf, W=256, H=224):
    """
    Avalia um quadro 256x224 (RGB24) para thumbnail 100% original do jogo:
    - Exige gramado verde visivel (jogo rolando, nao menu/tela preta/estatisticas)
    - Exige placar real visivel no topo esquerdo (bandeiras + digitos branco/roxo do placar) e relogio no topo direito
    - Rejeita telas com banner GOAL/SAQUE GOLEIRO/RESUME no meio
    - Premia alta presenca de jogadores em acao (pixels nao-verdes variados no centro do campo) e nomes de jogadores no HUD inferior
    """
    # 1) Verifica se nao esta escuro/preto
    total_luma = 0
    step = 8
    samples = 0
    for y in range(0, H, step):
        off = y * W * 3
        for x in range(0, W, step):
            i = off + x * 3
            total_luma += (buf[i] + buf[i+1] + buf[i+2])
            samples += 1
    avg_luma = total_luma / (samples * 3)
    if avg_luma < 55:
        return -1000, "dark"

    # 2) Gramado verde na area de jogo (y=40..175)
    green_px = 0
    non_green_action = 0
    total_field = 0
    for y in range(44, 172, 2):
        off = y * W * 3
        for x in range(16, 240, 2):
            i = off + x * 3
            r, g, b = buf[i], buf[i+1], buf[i+2]
            total_field += 1
            if g > 85 and g > r + 18 and g > b + 25:
                green_px += 1
            else:
                # Jogadores, bola, linhas, gol, neve: pixels coloridos/escuros/brancos contrastantes
                if not (b > 110 and b > r + 20 and g > 100 and g < 185):  # ignora faixa azulada de banner
                    non_green_action += 1

    green_ratio = green_px / max(1, total_field)
    if green_ratio < 0.42 or green_ratio > 0.93:
        return -500, f"bad_green({green_ratio:.2f})"

    # 3) Rejeita banners centrais (GOAL / GOOL / SAQUE / RESUME / PAUSE) na faixa y=74..128
    # Banner translúcido azulado cobre a largura quase toda com B > R+15 e sombra navy
    banner_blue = 0
    dark_navy_mid = 0
    for y in range(74, 128, 2):
        off = y * W * 3
        for x in range(10, 246, 2):
            i = off + x * 3
            r, g, b = buf[i], buf[i+1], buf[i+2]
            if r < 40 and g < 40 and 50 <= b <= 165:
                dark_navy_mid += 1
            elif b >= 120 and b >= r + 18 and 95 <= g <= 185:
                banner_blue += 1
    if banner_blue > 450 or dark_navy_mid > 120:
        return -400, f"banner({banner_blue},{dark_navy_mid})"

    # 4) Verifica PLACAR visivel no topo esquerdo (x=44..82, y=6..28) e RELOGIO no topo direito (x=196..250, y=6..28)
    # Numeros do placar/relogio no ISSD tem miolo branco brilhante (r>220,g>220,b>220) ou amarelo (r>220,g>200,b<80) com borda roxa/azul (b>180, r>50, g<90)
    score_bright = 0
    score_outline = 0
    for y in range(6, 30):
        off = y * W * 3
        for x in range(44, 86):
            i = off + x * 3
            r, g, b = buf[i], buf[i+1], buf[i+2]
            if r > 215 and g > 215 and b > 215:
                score_bright += 1
            elif (b > 170 and g < 80) or (r < 45 and g < 45 and b < 45):
                score_outline += 1

    clock_bright = 0
    clock_outline = 0
    for y in range(6, 30):
        off = y * W * 3
        for x in range(198, 250):
            i = off + x * 3
            r, g, b = buf[i], buf[i+1], buf[i+2]
            if (r > 215 and g > 215 and b > 215) or (r > 220 and g > 190 and b < 90):
                clock_bright += 1
            elif b > 170 and g < 80:
                clock_outline += 1

    if score_bright < 18 or score_outline < 18 or clock_bright < 22:
        return -300, f"no_hud({score_bright},{score_outline},{clock_bright})"

    # 5) Verifica presenca de jogadores em acao no centro do gramado (y=55..160, x=24..232)
    # Conta blocos 8x8 com pixels de camisa/pele/calcao/sombra (nao-verde, nao-linha branca pura fina)
    player_cells = 0
    color_variety = set()
    for by in range(56, 160, 8):
        for bx in range(24, 232, 8):
            non_g = 0
            dark_shadow = 0
            for dy in range(0, 8, 2):
                off = (by + dy) * W * 3
                for dx in range(0, 8, 2):
                    i = off + (bx + dx) * 3
                    r, g, b = buf[i], buf[i+1], buf[i+2]
                    if not (g > 85 and g > r + 18 and g > b + 25):
                        non_g += 1
                        if r < 60 and g < 70 and b < 60:
                            dark_shadow += 1
                        else:
                            color_variety.add((r // 48, g // 48, b // 48))
            if 3 <= non_g <= 14 and dark_shadow >= 1:
                player_cells += 1

    # 6) Verifica HUD inferior (nomes dos jogadores + radar em y=185..218)
    bot_hud = 0
    for y in range(190, 218, 2):
        off = y * W * 3
        for x in range(10, 246, 2):
            i = off + x * 3
            r, g, b = buf[i], buf[i+1], buf[i+2]
            if (r > 210 and g > 210 and b > 210) or (b > 170 and g < 80):
                bot_hud += 1

    # Penaliza se houver muita area de terra/fora de campo (marrom r>140, g in 80..150, b<90)
    dirt_px = 0
    for y in range(44, 172, 4):
        off = y * W * 3
        for x in range(16, 240, 4):
            i = off + x * 3
            r, g, b = buf[i], buf[i+1], buf[i+2]
            if r > 140 and 75 <= g <= 145 and b < 85:
                dirt_px += 1

    # Pontuacao final: prefere muitos jogadores visiveis + variedade de cores + HUD completo + pouco fora-de-campo
    score = (
        player_cells * 12
        + len(color_variety) * 4
        + min(bot_hud, 250) * 0.4
        + min(score_bright, 90) * 1.0
        - dirt_px * 0.6
    )
    # Ideal green ratio ~ 0.62..0.82 (bastante campo + jogadores)
    if 0.58 <= green_ratio <= 0.84:
        score += 120
    return score, f"ok(cells={player_cells},var={len(color_variety)},gr={green_ratio:.2f},hud={bot_hud})"

def select_best_thumbnail(video_path, out_png, num_samples=28):
    dur = get_duration(video_path)
    # Evita os primeiros 25% (menus/escalacao/0x0 inicial) e ultimos 6% (estatisticas/menu final)
    # Usa semente deterministica baseada no nome do arquivo para variar ligeiramente os offsets entre videos!
    h_seed = int(hashlib.md5(os.path.basename(video_path).encode("utf-8")).hexdigest()[:6], 16)
    jitter = (h_seed % 11) - 5  # -5..+5s
    t_start = max(90.0, dur * 0.22)
    t_end = max(t_start + 30.0, dur * 0.91)
    step = (t_end - t_start) / max(1, num_samples - 1)

    best_score = -99999
    best_sec = int((t_start + t_end) / 2)
    best_info = "fallback"

    for k in range(num_samples):
        sec = max(60.0, min(dur - 20.0, t_start + k * step + jitter))
        cmd = [
            FFMPEG, "-loglevel", "error",
            "-ss", f"{sec:.1f}", "-i", video_path,
            "-frames:v", "1",
            "-vf", "scale=256:224:flags=neighbor",
            "-f", "rawvideo", "-pix_fmt", "rgb24", "-"
        ]
        try:
            buf = subprocess.check_output(cmd)
        except Exception:
            continue
        if len(buf) < 256 * 224 * 3:
            continue
        sc, info = score_gameplay_frame(buf)
        # Bonus forte para segunda metade da partida (onde o placar costuma ja mostrar gols!)
        if sec > dur * 0.58 and sc > 0:
            sc += 180
        elif sec > dur * 0.42 and sc > 0:
            sc += 80
        if sc > best_score:
            best_score = sc
            best_sec = sec
            best_info = info

    os.makedirs(os.path.dirname(os.path.abspath(out_png)), exist_ok=True)
    # Renderiza o frame vencedor em 1280x720 100% Pixel-Perfect (NearestNeighbor), tela cheia original!
    subprocess.run([
        FFMPEG, "-y", "-loglevel", "error",
        "-ss", f"{best_sec:.1f}", "-i", video_path,
        "-frames:v", "1",
        "-vf", "scale=1280:720:flags=neighbor",
        out_png
    ], check=True)

    return {"video": os.path.basename(video_path), "sec": round(best_sec, 1), "score": round(best_score, 1), "info": best_info, "out": out_png}

if __name__ == "__main__":
    if len(sys.argv) >= 3:
        res = select_best_thumbnail(sys.argv[1], sys.argv[2])
        print(json.dumps(res, ensure_ascii=False))
    else:
        print("Uso: python smart_thumb.py <video_path> <out_png>")
        sys.exit(1)
