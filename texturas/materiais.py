# Cor com desgaste, relevo e brilho de cada material. Tudo sem emenda, 1024 px.
# python materiais.py pasta_texturas
# 1) usa as texturas CC0 já do projeto e as alturas de alturas.py para refazer cor e brilho de barro, pedra, tábua e chão;
# 2) cria do zero aço, latão, ferro, couro e madeira de coronha.
import sys, numpy as np
from PIL import Image
T = sys.argv[1]; N = 1024; sorte = np.random.default_rng(1938)
FX, FY = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N)
def ruido(ciclos, larg=.6, ex=1., ey=1.):
    """Ruído sem emenda com tantos ciclos por imagem; ex e ey esticam. De 0 a 1."""
    f = np.hypot(FX * ex, FY * ey) + 1e-6
    a = np.fft.ifft2(np.fft.fft2(sorte.normal(size=(N, N))) * np.exp(-(np.log(f / ciclos) / larg) ** 2)).real
    return norma(a)
def norma(a, p=1): lo, hi = np.percentile(a, [p, 100 - p]); return np.clip((a - lo) / (hi - lo), 0, 1)
def passo(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def borra(a, s): return np.fft.ifft2(np.fft.fft2(a) * np.exp(-2 * (np.pi * np.hypot(FX, FY) * s / N) ** 2)).real
def mistura(a, b, m): return a * (1 - m[..., None]) + b * m[..., None]
def chapado(c): return np.ones((N, N, 3)) * np.array(c)
def salva(nome, a, q=94): Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype('uint8')).save(f'{T}/{nome}', quality=q)
def normal(h, forca):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * forca; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * forca
    n = np.dstack([-dx, dy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True); return n * .5 + .5
def pacote(nome, cor, h, forca, brilho, ao=None):
    ao = 1 - .55 * np.clip(borra(h, 6) - h, 0, 1) * 4 if ao is None else ao
    salva(nome + '_diff.jpg', cor); salva(nome + '_nor_gl.jpg', normal(h, forca)); salva(nome + '_alt.png', h)
    salva(nome + '_uso.png', np.dstack([np.clip(ao, .3, 1), np.clip(brilho, .04, 1), np.zeros((N, N))]))
    print(nome, 'media linear', (cor.clip(0, 1) ** 2.2).reshape(-1, 3).mean(0).round(3), 'brilho %.2f var %.3f' % (brilho.mean(), brilho.std()))
le = lambda n, m='RGB': np.asarray(Image.open(f'{T}/{n}').convert(m), float) / 255
manchas, medias, finos = ruido(3), ruido(9), ruido(60, .8)
# --- o que já existia: a média da cor é mantida, só ganha sujeira e desgaste ---
for nome, sujo, claro, forca, seco, liso in [
    ('clay_plaster', (.50, .40, .31), 1.42, 1, .98, .66),
    ('sandstone_cracks', (.50, .42, .33), 1.25, .9, .97, .58),
    ('weathered_planks', (.42, .34, .28), 1.7, 1, .95, .42)]:
    c, h, ao = le(nome + '_diff.jpg'), le(nome + '_alt.png', 'L'), le(nome + '_arm.jpg')[..., 0]
    fundo = 1 - passo(.25, .6, h) # poeira escura no fundo das fendas
    alto = passo(.55, .85, h) * passo(.4, .65, ruido(11, .5)) # partes altas gastas
    mancha = passo(.5, .8, ruido(8, .5)) * passo(.25, .6, ruido(24))
    escorre = passo(.62, .9, ruido(26, .5, .12, 1)) * passo(.4, .8, manchas) # escorrido de chuva, na vertical
    m0 = c.reshape(-1, 3).mean(0)
    c = mistura(c, c * sujo, np.clip(fundo * .8 + mancha * .6 + escorre * .5, 0, 1) * forca)
    c = mistura(c, np.clip(c * claro, 0, 1), alto * forca) * (.94 + .12 * finos)[..., None]
    c *= m0 / c.reshape(-1, 3).mean(0)
    b = seco - (seco - liso) * np.clip(alto * .8 + passo(.4, .8, h) * .35, 0, 1) - .1 * escorre + .05 * (finos - .5)
    salva(nome + '_cor.jpg', c); salva(nome + '_uso.png', np.dstack([ao, np.clip(b, 0, 1), np.zeros((N, N))]))
    print(nome, 'media linear', (c.clip(0, 1) ** 2.2).reshape(-1, 3).mean(0).round(3), 'brilho %.2f var %.3f' % (b.mean(), b.std()))
# --- aço oxidado negro: riscos ao longo do cano, ferrugem em pontos ---
def riscos(n, ang, espalha, comp, grossura=1.):
    a = np.zeros((N, N))
    for _ in range(n):
        x, y = sorte.random(2) * N; t = ang + sorte.normal() * espalha; l = int(comp * sorte.uniform(.3, 1)); f = sorte.uniform(.3, 1)
        k = np.arange(l); a[(y + k * np.sin(t)).astype(int) % N, (x + k * np.cos(t)).astype(int) % N] = f
    return np.clip(borra(a, grossura) * grossura * 3.2, 0, 1)
r = np.maximum(riscos(110, 0, .07, 300) * .8, riscos(45, 0, 1.2, 70) * .7)
ferrug = passo(.74, .9, ruido(14, .9)) * passo(.35, .7, ruido(70, .7))
polido = ruido(90, .7, 1, .05)
c = mistura(chapado((.235, .245, .265)) * (.86 + .28 * medias)[..., None], chapado((.30, .27, .27)), passo(.55, .9, manchas) * .5)
c = mistura(c, chapado((.52, .53, .55)), r * .55); c = mistura(c, chapado((.34, .19, .11)) * (.7 + .6 * finos)[..., None], ferrug * .85)
h = .6 + .05 * polido - .12 * r + .22 * ferrug * finos + .05 * ruido(200)
c, h, medias, polido, r, ferrug = c.transpose(1, 0, 2), h.T, medias.T, polido.T, r.T, ferrug.T # riscos ao longo do cano
pacote('aco', c, h, 5, .34 + .14 * medias + .08 * polido - .10 * r + .42 * ferrug)
medias = medias.T
# --- latão: pátina nas baixas, polido pelo uso ---
r = riscos(300, .4, 1.4, 120); pat = passo(.45, .85, ruido(7)) * passo(.2, .7, ruido(40)); verde = passo(.8, .95, ruido(22, .8))
c = chapado((.74, .54, .27)) * (.9 + .2 * medias)[..., None]
c = mistura(c, chapado((.40, .27, .14)), pat * .42); c = mistura(c, chapado((.33, .40, .30)), verde * .3); c = mistura(c, chapado((.90, .72, .42)), r * .5)
h = .6 + .06 * ruido(120) - .2 * r - .08 * pat + .16 * passo(.6, .9, ruido(10))
pacote('latao', c, h, 5, .26 + .1 * medias + .34 * pat + .25 * verde - .06 * r)
# --- ferro forjado: marcas de martelo e ferrugem larga ---
mart = ruido(16, .35); ferrug = passo(.45, .8, ruido(6, .9)) * passo(.2, .75, ruido(50, .8))
c = mistura(chapado((.25, .235, .225)) * (.8 + .4 * mart)[..., None], chapado((.42, .23, .12)) * (.65 + .7 * finos)[..., None], ferrug * .85)
h = .45 * mart + .25 * ferrug * ruido(120) + .3 * ruido(4) + .05 * finos
pacote('ferro', c, h, 9, .5 + .1 * mart + .38 * ferrug)
# --- couro: poros por célula, vincos, partes altas lustradas ---
pts = sorte.random((5200, 2)) * N; q = np.tile(pts, (9, 1)) + np.repeat([(i * N, j * N) for i in (-1, 0, 1) for j in (-1, 0, 1)], len(pts), 0)
from scipy.spatial import cKDTree
yy, xx = np.mgrid[0:N, 0:N]; d, _ = cKDTree(q).query(np.c_[(xx + 14 * (ruido(20) - .5)).ravel(), (yy + 14 * (ruido(20) - .5)).ravel()], k=2)
grao = norma((d[:, 1] - d[:, 0]).reshape(N, N)); grao = passo(0, .55, grao)
vinco = 1 - passo(0, .09, np.abs(ruido(5, .5, 1, .5) - .5)); vinco *= passo(.4, .8, medias)
h = .62 * grao + .2 * medias - .35 * vinco + .2; uso = passo(.5, .85, manchas)
c = chapado((.42, .27, .175)) * (.72 + .34 * grao)[..., None] * (.86 + .28 * medias)[..., None]
c = mistura(c, chapado((.20, .125, .085)), np.clip(vinco * .8 + (1 - uso) * .25, 0, 1)); c = mistura(c, chapado((.58, .41, .27)), uso * grao * .35)
pacote('couro', c, h, 4.5, .80 - .26 * uso * grao + .1 * vinco - .06 * grao)
# --- nogueira da coronha: veio ao longo do eixo x, poros curtos, óleo gasto na pega ---
v = ruido(5, .5, .12, 1); aneis = .5 + .5 * np.sin(2 * np.pi * (yy / N * 7 + 1.1 * v + .12 * ruido(12, .6, .1, 1)))
poros = passo(.72, .9, ruido(150, .5, .07, 1)); fibra = ruido(110, .6, .03, 1); r = riscos(70, 0, .8, 110)
c = mistura(chapado((.40, .235, .125)), chapado((.235, .125, .065)), passo(.2, 1, aneis) * .5) * (.85 + .3 * fibra)[..., None]
c = mistura(c, chapado((.10, .055, .03)), poros * .5); c = mistura(c, chapado((.55, .38, .23)), r * .4) * (.88 + .24 * manchas)[..., None]
h = .7 + .08 * fibra - .4 * poros - .25 * r - .08 * aneis
pacote('coronha', c, h, 3.5, .36 + .1 * fibra + .3 * poros + .18 * passo(.5, .9, medias) + .1 * r)
# --- lâmina: aço cinza, ferrugem larga e riscos de afiar atravessados ---
fer = passo(.40, .92, norma(ruido(3) + .55 * ruido(11) + .4 * ruido(34) + .25 * ruido(90))); fr2 = ruido(120, .8)
r = np.maximum(riscos(240, 0, .15, 70), riscos(60, 1.57, .3, 160) * .7)
c = chapado((.50, .50, .49)) * (.82 + .3 * medias)[..., None]
c = mistura(c, chapado((.44, .20, .10)) * (.6 + .75 * fr2)[..., None], fer * .72); c = mistura(c, chapado((.24, .22, .21)), passo(.6, .9, ruido(9)) * .45); c = mistura(c, chapado((.78, .78, .76)), r * .45)
pacote('lamina', c, .6 + .28 * fer * fr2 - .12 * r + .05 * medias, 5, .30 + .12 * medias + .5 * fer - .05 * r)
# --- pano cru enfaixado: trama, encardido na pega ---
px = np.arange(N); tr = .5 + .5 * np.sin(2 * np.pi * px / N * 96); ta, tb = np.meshgrid(tr, tr); xad = (np.add.outer(px * 96 // N, px * 96 // N) % 2).astype(float)
trama = borra(np.where(xad > .5, ta, tb), 1.2); enc = passo(.4, .8, manchas) * .6 + passo(.55, .85, ruido(12)) * .5
c = chapado((.66, .58, .46)) * (.62 + .46 * trama)[..., None]; c = mistura(c, chapado((.34, .25, .17)), np.clip(enc, 0, 1) * .75)
pacote('pano', c, .3 + .6 * trama + .1 * medias, 3.5, .93 - .12 * enc)
# --- chão: brilho a partir da altura (o fundo da fenda é fosco; a placa batida pega um pouco de luz) ---
for nome in ('mud_cracked_dry_03', 'Ground093C'):
    h = le(nome + '_alt.png', 'L'); b = .96 - .34 * passo(.45, .9, h) * (.45 + .55 * medias) + .06 * (finos - .5)
    salva(nome + '_bri.png', b); print(nome, 'brilho %.2f var %.3f' % (b.mean(), b.std()))
