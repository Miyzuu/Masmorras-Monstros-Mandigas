"""Monta assets/art/ui/icones_3d.png com as fotos de icones.gd: contorno escuro e 128 px por casa."""
import sys
from PIL import Image, ImageFilter

CASA = 128
ORDEM = [["sol", "lua", "relogio", "moeda", "pocao", "cabeca", "busto", "pernas"], ["pes", "bala", "tapa", "rifle", "peixeira"]]
folha = Image.new("RGBA", (CASA * 8, CASA * 2))
for linha, nomes in enumerate(ORDEM):
    x = 0
    for nome in nomes:
        foto = Image.open(f"{sys.argv[1]}/{nome}.png").convert("RGBA")
        alfa = foto.getchannel("A")
        contorno = Image.new("RGBA", foto.size, (22, 12, 7, 255))
        contorno.putalpha(alfa.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(1.2)))
        contorno.alpha_composite(foto)
        casas = foto.width // foto.height
        folha.paste(contorno.resize((CASA * casas, CASA), Image.LANCZOS), (x, CASA * linha))
        x += CASA * casas
folha.save("assets/art/ui/icones_3d.png")
