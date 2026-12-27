# Alturas das texturas CC0, integradas do mapa de normais (Frankot-Chellappa) e somadas à oclusão.
# python alturas.py pasta_texturas
import sys, numpy as np
from PIL import Image
T = sys.argv[1]
for nome, peso, arm in [("mud_cracked_dry_03", .55, True), ("Ground093C", 0, False), ("sandstone_cracks", .4, True), ("weathered_planks", .35, True), ("clay_plaster", .3, True)]:
    n = np.asarray(Image.open(f"{T}/{nome}_nor_gl.jpg").convert("RGB"), float) / 127.5 - 1
    z = np.maximum(n[..., 2], .15)
    p, q = -n[..., 0] / z, n[..., 1] / z # q na direção da linha (para baixo)
    p -= p.mean(); q -= q.mean()
    h, w = p.shape
    fx, fy = np.meshgrid(np.fft.fftfreq(w) * 2 * np.pi, np.fft.fftfreq(h) * 2 * np.pi)
    d = fx**2 + fy**2; d[0, 0] = 1
    H = (-1j * fx * np.fft.fft2(p) - 1j * fy * np.fft.fft2(q)) / d
    H *= 1 - np.exp(-d / (2 * np.pi * 4 / w) ** 2) # tira ondulação larga: fica o detalhe
    a = np.fft.ifft2(H).real
    lo, hi = np.percentile(a, [1, 99]); amp = hi - lo
    a = np.clip((a - lo) / amp, 0, 1)
    if arm:
        o = np.asarray(Image.open(f"{T}/{nome}_arm.jpg").convert("RGB").resize((w, h)), float)[..., 0]
        lo, hi = np.percentile(o, [1, 60]); a = a * (1 - peso) + np.clip((o - lo) / (hi - lo), 0, 1) * peso
    Image.fromarray((a * 255 + .5).astype("uint8")).save(f"{T}/{nome}_alt.png")
    print(nome, w, h, "amplitude/lado %.4f" % (amp / w), "media %.2f" % a.mean())
