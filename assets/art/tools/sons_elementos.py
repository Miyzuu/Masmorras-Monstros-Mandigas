"""Sons dos seis elementos, por síntese própria com semente fixa. Sem material externo.
Uso: python sons_elementos.py <pasta de saída>
"""
import sys
import wave
from pathlib import Path

import numpy as np

TAXA = 44100
dado = np.random.default_rng(1897)


def tempo(dura):
    return np.arange(int(dura * TAXA)) / TAXA


def faixa(n, baixo, alto):
    """Ruído entre duas frequências."""
    f = np.fft.rfft(dado.normal(size=n))
    hz = np.fft.rfftfreq(n, 1 / TAXA)
    f *= 1 / (1 + (baixo / np.maximum(hz, 1)) ** 4) / (1 + (hz / alto) ** 4)
    som = np.fft.irfft(f, n)
    return som / np.abs(som).max()


def estalos(t, quantos, queda, baixo, alto):
    som = np.zeros(len(t))
    for _ in range(quantos):
        i = dado.integers(0, len(t))
        n = min(int(queda * 6 * TAXA), len(t) - i)
        if n > 64:
            som[i:i + n] += faixa(n, baixo, alto) * np.exp(-np.arange(n) / TAXA / queda) * dado.uniform(0.3, 1)
    return som


def fogo():
    t = tempo(0.7)
    sopro = faixa(len(t), 90, 900) * np.minimum(t / 0.05, 1) * np.exp(-t / 0.22)
    return sopro + 0.5 * estalos(t, 16, 0.004, 1500, 7000) * np.exp(-t / 0.4)


def agua():
    t = tempo(0.6)
    som = 0.7 * faixa(len(t), 500, 5000) * np.minimum(t / 0.01, 1) * np.exp(-t / 0.11)
    for _ in range(9):  # bolhas: tom que sobe depressa
        i = int(dado.uniform(0.02, 0.4) * TAXA)
        b = tempo(0.05)[: len(t) - i]
        hz = dado.uniform(350, 900)
        som[i:i + len(b)] += 0.3 * np.sin(2 * np.pi * (hz * b + hz * 6 * b ** 2)) * np.exp(-b / 0.014)
    return som


def raio():
    t = tempo(0.55)
    estalo = faixa(len(t), 1200, 12000) * np.exp(-t / 0.018)
    zumbe = np.sign(np.sin(2 * np.pi * 118 * t)) * faixa(len(t), 700, 6000) * np.exp(-t / 0.1) * (dado.random(len(t) // 400 + 1).repeat(400)[: len(t)] > 0.4)
    return estalo + 0.5 * zumbe + 0.5 * faixa(len(t), 40, 160) * np.exp(-t / 0.2)


def veneno():
    t = tempo(0.7)
    chia = faixa(len(t), 2500, 7500) * np.minimum(t / 0.08, 1) * np.exp(-t / 0.25)
    return 0.6 * chia + estalos(t, 12, 0.01, 200, 900) * np.exp(-t / 0.5)


def vento():
    t = tempo(0.7)
    corpo = np.exp(-((t - 0.2) / 0.13) ** 2)
    return faixa(len(t), 250, 1300) * corpo + 0.35 * faixa(len(t), 1300, 3500) * corpo ** 2


def terra():
    t = tempo(0.65)
    baque = np.sin(2 * np.pi * (62 * t - 30 * t ** 2)) * np.exp(-t / 0.1)
    return baque + 0.5 * faixa(len(t), 60, 500) * np.exp(-t / 0.16) + 0.45 * estalos(t, 22, 0.006, 500, 3000) * np.exp(-t / 0.25)


for nome, faz in {"el_fogo": fogo, "el_agua": agua, "el_raio": raio, "el_veneno": veneno, "el_vento": vento, "el_terra": terra}.items():
    som = faz()
    som = som - som.mean()
    som *= 10 ** (-3 / 20) / np.abs(som).max()  # pico em -3 dBFS
    fim = int(0.06 * TAXA)
    som[-fim:] *= np.linspace(1, 0, fim) ** 2
    som[:44] *= np.linspace(0, 1, 44)
    with wave.open(str(Path(sys.argv[1]) / f"{nome}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(TAXA)
        w.writeframes((som * 32767).astype("<i2").tobytes())
    print(nome, f"{len(som) / TAXA:.2f} s, rms {20 * np.log10(som.std()):.1f} dBFS")
