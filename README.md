# 3M — Monstros, Masmorras e Mandingas

Jogo 3D em Godot com base visual em C++ (GDExtension). O 2D foi descontinuado em 27/12/2026 e está na tag `final-2d`.

## Estrutura

| Caminho | Conteúdo |
|---|---|
| `project.godot`, `mapa.tscn` | projeto e cena |
| `jogo.gd`, `mapa.gd` | jogo e mapa |
| `combate.gd`, `golpes.gd`, `armas.gd`, `impacto.gd` | combate |
| `mandinga.gd`, `magia.gd`, `feitico.gd` | elementos, gesto e visual das magias |
| `locomocao.gd` | movimento |
| `vegetacao.gd`, `agua.gd`, `ceu.gd`, `luzes.gd`, `ultra.gd` | ambiente e qualidade gráfica |
| `native/base_visual.cpp`, `bin/base_visual.dll` | extensão C++ (só Windows x64) |
| `scripts/` | regras e HUD vindas do 2D |
| `fontes/` | Almendra e Alegreya Sans, com as licenças |
| `teste_*.gd` | testes |
| `RELATORIO.md` | histórico das fases e medições |

## Estado (27/12/2026)

Na `main`: fases 1 a 8 e parte da 9 (reflexo e raios de luz). Os sons das magias são provisórios.

## Contribuição

`main` só por Pull Request. Aparência, som e experiência dependem de aprovação manual. Não há build Web do 3D.
