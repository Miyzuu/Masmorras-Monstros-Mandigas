# 3M - Jogo Novo 3D (C++): versão oficial — 26/12/2026

**Versão oficial do jogo 3D, por decisão do Caio (26/12/2026).** O trabalho novo é feito aqui. A versão em GDScript (`mapa-3d-tripo-v1/`) fica como alternativa.

## Terceira pessoa, dia e noite e regras do 2D (26/12/2026)

Pedidos do Caio: Lampião v18, câmera em terceira pessoa, dia e noite de 2,4 horas reais, menu do Esc com troca de câmera e todas as funções do jogo 2D. Aprovação visual e de jogo: pendente, do Caio.

- **Começo:** o jogo abre no menu inicial do 2D, com três saves próprios deste projeto.
- **Regras do 2D:** `scripts/`, `scenes/`, `assets/` e `shaders/` são cópias do commit `28d8337`. `jogo.gd` estende `scripts/exploration.gd` e troca só movimento, câmera e desenho: Capanga, ataque automático, aparo, Lapada, recarga, XP, espólio, inventário, atributos, loja, tutorial, GOD MODE, saves, porta trancada.
- **Ainda em 2D:** a masmorra e o chefe abrem nas telas originais. O Capanga é o desenho do 2D em pé no cenário. Rifle e peixeira não aparecem na mão, por falta de modelo com licença; a peixeira parada usa o clipe `soco`.
- **Câmera:** terceira pessoa com o mouse; Alt solta o cursor; encurta quando há obstáculo atrás. Esc > Configurações > Vídeo troca para isométrica, e a escolha fica salva. M mostra o mapa inteiro; a roda aproxima.
- **Dia e noite:** `relogio.gd` (24 h = 8.640 s reais) e `ceu.gd`. O sol nasce em +X às 6h e se põe às 18h; a lua faz o oposto; as sombras acompanham. A hora aparece no HUD e vai no save. O relógio também anda na masmorra e para nas pausas. H adianta uma hora, só para conferir.
- **Claridade pelo sol (26/12/2026, pedido do Caio):** a luz cresce com a altura do sol e tem o pico às 12h: sol 1,55 (antes 0,62), ambiente 0,5 (antes 0,15), céu azul e horizonte claro. Amanhecer, entardecer e noite não mudaram. Aprovado pelo Caio em 26/12/2026.
- **Relógio do HUD (26/12/2026, pedido do Caio):** `scripts/realtime_hud.gd` redesenha a cada minuto do jogo, também com uma pergunta aberta. Os ponteiros marcam a hora, e o sol vira lua das 18h às 6h. Aprovado pelo Caio em 26/12/2026.
- **Mudanças nas cópias do 2D:** célula da entrada (15,4), hora no HUD, câmera e hora no save, resolução padrão 1152x768, atalhos. O Capanga anda a 63% da velocidade, na mesma proporção do Lampião 3D.
- **Verificação:** `sh verificar.sh`, 0 falhas em locomoção, percurso e `teste_jogo.gd`. As suítes do 2D rodaram aqui sobre a exploração 2D; passaram, menos dois pontos que mudaram de propósito (entrada da porta, que passa com a célula nova, e resolução padrão). Não foi jogado à mão.
- **Quadros por segundo sem sincronia:** 99 a 118, GTX 1050 Ti, 1152x768.
- **Versão anterior** (isométrica, v13): `GAME/mapa-3d-antes-da-terceira-pessoa.zip`.

O que vem abaixo é anterior: onde fala de luz fixa, câmera só isométrica ou mapa sem jogo, vale esta seção.

**Esta pasta é um worktree (`visual-cpp`) do projeto `mapa-3d-tripo-v1` (`visual-gdscript`).** Sem commit. A base visual (formas e oclusão) é feita em C++: `native/base_visual.cpp` vira `bin/base_visual.dll`; `formas.gd` é só a ponte. Mapa, regras, shaders, texturas e luz são os mesmos da outra versão.

- **Compilar:** fechar o Godot e rodar `native/compilar.bat` (MSVC Build Tools 2022). Não usa godot-cpp; `gdextension_interface.h` foi gerado pelo próprio Godot 4.7.2.
- **Só funciona no Windows x64** com a DLL atual; web, Android e Linux exigem outra compilação.
- **Oclusão:** 28 raios por vértice e por ponto do chão (5 cm), em todos os núcleos, a cada carregamento.
- **Comparação:** `capturas/comparacao.png` (esquerda GDScript, direita C++).
- **Locomoção:** igual à da outra versão.
- **Medido aqui:** 137 a 141 quadros/s, 3,39 milhões de triângulos na vista inteira, carga de 7 a 13 s, testes com 0 falhas.

Todo o resto (disposição, luz, texturas, locomoção) está em `../mapa-3d-tripo-v1/RELATORIO.md`.
