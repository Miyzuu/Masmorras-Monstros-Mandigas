# 3M - Jogo Novo 3D: mapa da exploração — 26/12/2026

## Terceira pessoa, dia e noite e regras do 2D (26/12/2026)

Pedidos do Caio: Lampião v18, câmera em terceira pessoa, dia e noite de 2,4 horas reais, menu do Esc com troca de câmera e todas as funções do jogo 2D. Aprovação visual e de jogo: pendente, do Caio.

- **Começo:** o jogo abre no menu inicial do 2D, com três saves próprios deste projeto.
- **Regras do 2D:** `scripts/`, `scenes/`, `assets/` e `shaders/` são cópias do commit `28d8337`. `jogo.gd` estende `scripts/exploration.gd` e troca só movimento, câmera e desenho: Capanga, ataque automático, aparo, Lapada, recarga, XP, espólio, inventário, atributos, loja, tutorial, GOD MODE, saves, porta trancada.
- **Ainda em 2D:** a masmorra e o chefe abrem nas telas originais. O Capanga é o desenho do 2D em pé no cenário. Rifle e peixeira não aparecem na mão, por falta de modelo com licença; a peixeira parada usa o clipe `soco`.
- **Câmera:** terceira pessoa com o mouse; Alt solta o cursor; encurta quando há obstáculo atrás. Esc > Configurações > Vídeo troca para isométrica, e a escolha fica salva. M mostra o mapa inteiro; a roda aproxima.
- **Dia e noite:** `relogio.gd` (24 h = 8.640 s reais) e `ceu.gd`. O sol nasce em +X às 6h e se põe às 18h; a lua faz o oposto; as sombras acompanham. A hora aparece no HUD e vai no save. O relógio também anda na masmorra e para nas pausas. H adianta uma hora, só para conferir.
- **Mudanças nas cópias do 2D:** célula da entrada (15,4), hora no HUD, câmera e hora no save, resolução padrão 1152x768, atalhos. O Capanga anda a 63% da velocidade, na mesma proporção do Lampião 3D.
- **Verificação:** `sh verificar.sh`, 0 falhas em locomoção, percurso e `teste_jogo.gd`. As suítes do 2D rodaram aqui sobre a exploração 2D; passaram, menos dois pontos que mudaram de propósito (entrada da porta, que passa com a célula nova, e resolução padrão). Não foi jogado à mão.
- **Quadros por segundo sem sincronia:** 163 a 164, GTX 1050 Ti, 1152x768.
- **Versão anterior** (isométrica, v13): `GAME/mapa-3d-antes-da-terceira-pessoa.zip`.

O que vem abaixo é anterior: onde fala de luz fixa, câmera só isométrica ou mapa sem jogo, vale esta seção.

Projeto Godot 4.7.2 isolado, na lista do gerenciador de projetos do Caio. Não integrado ao jogo 2D. Aprovação visual: pendente, do Caio. Para jogar: abrir o projeto e apertar F5 (a cena é montada em código e aparece vazia no editor).

- **Disposição:** grade 16×12 de `exploration.gd`, célula de 1,25 m, mesmos obstáculos e início. O terreno inteiro é andável, com 4 células extras em cada lado; no 2D só o caminho era.
- **Porta:** segue na célula (15,3), mas a entrada é (15,4), e não (14,3), para ficar de frente para a câmera. Abre para dentro quando o Lampião chega. Sem tranca e sem troca de cena.
- **Cenário:** seis marcos do 2D, nove peças no entorno, pedrisco e duas bolas de graveto. Feito em `formas.gd`, `mapa.gd` e shaders. Blocos talhados, pau a pique, rochas com fendas e capim; a cor do vértice guarda a oclusão estimada de cada forma.
- **Luz:** sol alto (58 graus), pela esquerda da tela; energia 0,6 e ambiente 0,14; chão em marrom terroso escuro. Uma luz fraca, só no Lampião, mantém a leitura dele. SSAO testado e descartado (halo pontilhado em volta do herói). `camera.far` = 34 define o alcance e a nitidez da sombra na câmera ortográfica.
- **Peças externas:** um GLB em `modelos/` com o nome listado em `PECAS` substitui a malha feita em código.

## Referências visuais usadas (só observação; nenhuma imagem copiada)

- Mandacaru, tronco e copa: https://commons.wikimedia.org/wiki/File:Mandacarus.JPG
- Xique-xique, touceira larga: https://commons.wikimedia.org/wiki/File:P%C3%A9_de_Xique-Xique.JPG
- Cor do barro: https://commons.wikimedia.org/wiki/File:Caatinga_-_Sert%C3%A3o_nordestino.jpg
- Parede de taipa: https://commons.wikimedia.org/wiki/File:Serra-Talhada-Casa-de-taipa.jpg
- Areia limpa e contraste: páginas de Journey, Desperados III e Weird West na Steam.

## Texturas CC0

Baixadas em 26/12/2026 com autorização do Caio; autores e links em `CREDITOS.md`. A cor do mapa vem da paleta: cada textura é dividida pela própria cor média e só acrescenta detalhe. No chão, duas amostras giradas escondem a repetição e o rachado forte aparece só em manchas. Grão e sujeira gerados em código cobrem chão, pedra, madeira e taipa; os cactos têm ruído no shader, sem imagem.

## Locomoção

Movimento aprovado pelo Caio em 26/12/2026.

WASD anda (1,17 m/s); Shift + WASD corre (3,08 m/s); soltar correndo freia em cerca de 2 m. Lógica em `locomocao.gd`; `mapa.gd` só lê as teclas e chama `loco.passo`. A velocidade de `arranque` e `parada` vem dos quadros dos clipes, na escala 1, a mesma do mapa.

- **Clique:** longe (mais de 3,5 m) corre e chega andando; perto, só anda. Para no ponto.
- **Espera pelo apoio:** parar, frear e passar da corrida para a caminhada esperam o pé certo, para não arrastar. Esperas medidas: até 0,5 s ao parar de andar, 0,3 s ao frear e 0,7 s ao soltar só o Shift. A velocidade já cai durante a espera, menos ao parar de andar, em que ele completa o passo.
- **Trocar de modelo:** mudar o nome do GLB em `mapa.gd`; os nomes, as durações e as velocidades dos clipes precisam ser os mesmos.
- **Deslize do pé apoiado, dentro do clipe:** caminhada 0,04 m/s; corrida 0,09; parada 0,03; arranque 0,12.
- **Deslize nas trocas, soma dos dois pés:** parar de andar 17 a 23 cm; soltar o Shift 3 a 7; frear 4 a 13; apertar o Shift andando 10 a 25. Giro de 180 graus ainda arrasta os pés: não há clipe de virada.
- **Teste:** `teste_locomocao.gd`, com teclas simuladas no mapa real; roda em `verificar.sh`. Uma revisão independente achou defeitos em clique para trás, batida na parede e troca de clipes; corrigidos.

## Verificação

- `sh verificar.sh`: percursos, 460 células livres com caminho, colisão, bordas, clique na porta e fora do mapa: 0 falhas.
- Pixels estourados nas quatro capturas: 0%.
- 189 a 198 quadros/s (medição oscila com a carga do PC) sem sincronia vertical, GTX 1050 Ti, 1152×768. 574.500 triângulos desenhados na vista do mapa inteiro.
- Teclado e mouse não foram testados à mão.

## Versão em C++ para comparar

Worktree `../mapa-3d-cpp` (ramo `visual-cpp`, sem commit). Lado a lado em `../mapa-3d-cpp/capturas/comparacao.png`. A escolha é do Caio.

## Tripo

Uma geração (mandacaru, HD v3.1 com textura 2K), cerca de 30 créditos pela tabela; cobrança real não conferida. A exportação foi recusada: o plano não inclui `model_export`.
