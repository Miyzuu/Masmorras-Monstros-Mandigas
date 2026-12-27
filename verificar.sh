#!/bin/sh
# Roda os testes e as capturas, com limite de tempo.
cd "$(dirname "$0")"
G="$HOME/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
(timeout 60 "$G" --headless --path . --fixed-fps 60 --script res://teste_locomocao.gd 2>&1 | head -40) &
(timeout 60 "$G" --headless --path . --fixed-fps 60 --script res://teste_jogo.gd 2>&1 | head -60) &
(timeout 60 "$G" --headless --path . --fixed-fps 60 --quit-after 9000 res://mapa.tscn -- --teste 2>&1 | head -12) &
(timeout 60 "$G" --headless --path . --fixed-fps 60 --script res://teste_camera.gd 2>&1 | head -40) &
(timeout 60 "$G" --headless --path . --fixed-fps 60 --script res://teste_combate.gd 2>&1 | head -40) &
(timeout 60 "$G" --headless --path . --fixed-fps 60 --script res://teste_vegetacao.gd 2>&1 | head -40) &
(timeout 60 "$G" --headless --path . --fixed-fps 60 --script res://teste_visual.gd 2>&1 | head -40) &
(timeout 60 "$G" --headless --path . --fixed-fps 60 --script res://teste_elementos.gd 2>&1 | head -40) &
(timeout 60 "$G" --headless --path . --fixed-fps 60 --script res://teste_mandinga.gd 2>&1 | head -40) &
(timeout 60 "$G" --headless --path . --fixed-fps 60 --script res://teste_fontes.gd 2>&1 | head -40) &
timeout 70 "$G" --path . --quit-after 1500 res://mapa.tscn -- --capturas 2>&1 | head -14
wait
