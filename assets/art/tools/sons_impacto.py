"""Sons de impacto dos ataques. Recorta gravações CC0 do pacote de candidatos e sintetiza o golpe no ar.
Uso: python sons_impacto.py <pasta pacote-sfx-candidatos-2026-12-22-v1> <pasta de saída>
Precisa de ffmpeg e numpy. Origem e licença: assets/art/licenses/ART_PROVENANCE.md
"""
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

TAXA = 44100
# saída: [prévia do pacote, começo em s, duração em s]
RECORTES = {
    "impacto_terra": ["passos-terra/223153_Yoyodaman234_previa.mp3", 0.0, 0.42],
    "impacto_pedra": ["passos-pedra/505135_mitchanary_previa.mp3", 0.035, 0.26],
    "impacto_madeira": ["clique-menu/405549_Raclure_previa.mp3", 0.115, 0.22],
    "defesa": ["parry/259547_nicktermer_previa.mp3", 0.112, 0.2],
    "aparo": ["parry/334169_loudernoises_previa.mp3", 0.022, 0.42],
}


def grava(destino: Path, som: np.ndarray) -> None:
    som = som - som.mean()
    som *= 10 ** (-3 / 20) / np.abs(som).max()  # pico em -3 dBFS
    sobe, desce = int(0.001 * TAXA), int(0.03 * TAXA)
    som[:sobe] *= np.linspace(0, 1, sobe)
    som[-desce:] *= np.linspace(1, 0, desce) ** 2
    with wave.open(str(destino), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(TAXA)
        w.writeframes((som * 32767).astype("<i2").tobytes())


def recorta(origem: Path, inicio: float, dura: float) -> np.ndarray:
    pcm = subprocess.run(["ffmpeg", "-v", "error", "-i", str(origem), "-ac", "1", "-ar", str(TAXA), "-f", "f32le", "-"],
                         check=True, capture_output=True).stdout
    som = np.frombuffer(pcm, "<f4").astype(float)
    return som[int(inicio * TAXA):int((inicio + dura) * TAXA)].copy()


def golpe_no_ar() -> np.ndarray:
    """Ruído por um filtro que sobe e desce com a velocidade da lâmina; o mais forte cai no contato, a 0,14 s."""
    n = int(0.3 * TAXA)
    t = np.arange(n) / TAXA
    veloz = np.exp(-((t - 0.14) / 0.045) ** 2)
    ruido = np.random.default_rng(1938).normal(size=n)
    centro = 380 + 1500 * veloz
    som = np.zeros(n)
    baixo = faixa = 0.0
    for i in range(n):  # filtro de estado variável
        f = 2 * np.sin(np.pi * centro[i] / TAXA)
        alto = ruido[i] - baixo - 0.7 * faixa
        faixa += f * alto
        baixo += f * faixa
        som[i] = faixa
    return som * veloz ** 1.3


pacote, saida = Path(sys.argv[1]), Path(sys.argv[2])
for nome, (origem, inicio, dura) in RECORTES.items():
    grava(saida / f"{nome}.wav", recorta(pacote / origem, inicio, dura))
grava(saida / "golpe_no_ar.wav", golpe_no_ar())
