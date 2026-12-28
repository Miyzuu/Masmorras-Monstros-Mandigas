# 3M - Jogo Novo 3D (C++): versão oficial — 26/12/2026

**Versão oficial do jogo 3D, por decisão do Caio (26/12/2026).** O trabalho novo é feito aqui. A versão em GDScript (`mapa-3d-tripo-v1/`) fica como alternativa.

## Fontes do jogo (27/12/2026)

Escolha do Caio: Almendra nos títulos e Alegreya Sans nos textos, para servir ao Brasil inteiro do jogo, e não só ao sertão. Visual aprovado pelo Caio em 27/12/2026.

- **Almendra Bold:** nome do jogo, títulos das telas, botões dos menus e nomes das fusões.
- **Alegreya Sans:** todo o resto, pela fonte do projeto (`gui/theme/custom_font`). Os números de dano e os nomes miúdos sobre os inimigos usam a versão Bold, porque a Almendra fica pouco clara neles.
- **Código:** `MenuVisual.fonte()` escolhe entre as duas; arquivos em `fontes/`, com as licenças.
- **Tamanho:** 10% maior onde o desenho passa por `MenuVisual`, porque as letras são menores que as de antes.
- **Junto com isso:** o nome da fusão se afastou do número de dano, que ficava coberto.
- **Testes:** dez com 0 falhas; novo `teste_fontes.gd` confere acentos, sinais e largura dos algarismos.
- **Imagem:** `capturas/interface/fontes-almendra-alegreya.png`.

## Magias em volume, com a luz do mapa (27/12/2026)

Pedidos do Caio: tudo em 3D, sem folha 2D; referências de jogos famosos e da vida real; as nove técnicas visuais do mapa também nas magias; validação com Playwright. Visual aprovado pelo Caio em 27/12/2026.

- **Código:** `feitico.gd` monta as 21 magias e os 6 projéteis. Shaders: `massa` (fumaça, fogo, água, poeira), `massa_sombra`, `materia` (gelo, vidro, mãos), `clarao`, `fita` e `descarga`.
- **Referências, só para observar; nada foi copiado:**

| Magia | Referência |
|---|---|
| Fogo e Labareda | redemoinho de fogo real |
| Água e Peçonha | gêiser Strokkur; respingos de ácido em jogos |
| Raio, Trovão e Tempestade | raio nuvem-solo; Elden Ring; Zelda: Breath of the Wild |
| Veneno e Fumaça tóxica | névoa venenosa de Elden Ring |
| Vento e Poeira | redemoinho de poeira do deserto; rajada do Venti, de Genshin Impact |
| Terra | lajes de ardósia; pedras de Elden Ring |
| Névoa | vapor de usina geotérmica |
| Lava | fonte de lava |
| Explosão | flor-bomba de Zelda: Tears of the Kingdom |
| Gelo | cristais de gelo reais |
| Lama | bolha de lama termal |
| Vidro | fulgurito |
| Paralisia | choque de Tears of the Kingdom |
| Miasma | redemoinhos de veneno em portfólios de efeitos |
| Praga | mãos de Elden Ring |

- **Técnicas:** pedaços instanciados; texturas PBR do mapa; reflexo na poça; bloom no fogo e no raio; luz volumétrica por magia (Alta e Ultra); cor e força da luz da hora; sombra da nuvem no chão (Alta e Ultra) e escurecimento do miolo e do pé.
- **À noite:** cada magia tem uma luz fraca do próprio elemento, para se ver no escuro.
- **Validação com Playwright:** lado a lado com as referências e com o jogo às 9h, 12h, 17h e 21h, na poça e na isométrica. Nas 21 magias às 9h, no máximo 0,1% de branco estourado. Refeitos por destoar: lava, vidro, mãos, veneno, terra, peçonha, vento turquesa e explosão amarela.
- **Trovão corrigido:** raio e vento ficavam 0,4 s no corpo e a magia espera 0,8 s; agora ficam 3 s (`native/elementos.h`).
- **Primeira magia:** os shaders e as malhas dos raios são preparados ao abrir o mapa. Antes, a primeira magia travava até 1,1 s.
- **Custo (GTX 1050 Ti, uma magia por vez):** Alta, até 0,7 ms a mais por quadro. Ultra, até 3 ms, com a medida oscilando entre rodadas. Houve engasgos isolados de até 53 ms, sem causa confirmada.
- **Testes:** nove com 0 falhas. Duas revisões independentes: achados corrigidos. Resta: com vários lampiões e magias seguidas à noite, o chão pode passar de 8 luzes, o limite do motor, e uma delas piscar.
- **Sons:** o Caio vai produzir: fogo, água, raio, veneno, vento e terra (hoje provisórios, em `assets/art/audio/el_*.wav`); névoa, lava, labareda, explosão, fumaça tóxica, gelo, tempestade, lama, peçonha, trovão, vidro, paralisia, miasma, praga e poeira. Opcionais: lançamento, um voo por elemento, fogo queimando em loop e aviso de mana insuficiente.
- **Não feito:** jogar à mão.
- **Imagem:** `capturas/magias-3d.png`.

## Fase 8: sistema elemental em C++ (27/12/2026)

Pedido do Caio: mandinga na arma e magia lançada; fogo, água, raio, veneno, vento, terra e fusões (Névoa, Gelo, Lava e outras); reação básica do cenário. Visual aprovado pelo Caio em 27/12/2026; sons provisórios, que ele vai trocar; equilíbrio ainda não avaliado.

- **Teclas:** 1 a 6 escolhem o elemento, e a mesma tecla guarda. G lança a magia. A faixa sobre as habilidades da HUD mostra a escolha.
- **Mana:** passou a valer. O golpe ou tiro com elemento gasta 4, a magia gasta 20, e voltam 4 por segundo. Não vai no save.
- **Regras (`native/elementos.h`):** cada corpo ou célula do chão guarda um estado; o elemento que chega se funde com ele. Todos os números ficam na tabela `REGRAS`. Custo de 1 a 5 µs por quadro.
- **Fusões:** 15, uma por dupla. Raio e vento não ficam no chão: no chão, vêm por último.

| Dupla | Fusão | Efeito principal |
|---|---|---|
| Fogo + água | Névoa | cega 4 s |
| Fogo + terra | Lava | 8 de dano por segundo, fica no chão |
| Fogo + vento | Labareda | fogo que se espalha mais |
| Fogo + raio | Explosão | 22 de dano na hora |
| Fogo + veneno | Fumaça tóxica | 5 por segundo e cega 1,5 s |
| Água + vento | Gelo | trava 2 s e deixa lento |
| Água + raio | Tempestade | 20 de dano e trava 0,8 s |
| Água + terra | Lama | 65% mais lento |
| Água + veneno | Peçonha | 5 por segundo, 8 s |
| Raio + vento | Trovão | 14 de dano e empurra 1,6 m |
| Raio + terra | Vidro | 16 de dano e 3 por segundo |
| Raio + veneno | Paralisia | trava 1,5 s |
| Veneno + vento | Miasma | 3 por segundo, no ar |
| Veneno + terra | Praga | 4 por segundo, 10 s |
| Vento + terra | Poeira | cega 4 s |

- **Limites:** depois de travado ou cegado, ele fica 3 s livre de nova trava ou cegueira. A exceção é a fusão logo depois de um raio, que trava o tempo dela; repetir o elemento renova a fusão, mas não repete o golpe dela.
- **Cenário:** capim e arbusto seco pegam fogo, que avança poucas células, deixa cinza e rebrota em cerca de 90 s. Cacto não queima. A poça apaga o fogo com névoa e conduz o raio inteira. Fogo, lava, veneno e as fusões no chão ferem também o Lampião, e a defesa não segura.
- **Jogo (`mandinga.gd`, `magia.gd`):** a magia sai da mão esquerda; na câmera isométrica vai para o cursor.
- **Visual:** `elementos.gdshader` (chão), `chama.gdshader` (chamas e nuvens que ficam) e as magias em volume (seção acima).
- **Sons:** seis, síntese própria (`assets/art/tools/sons_elementos.py`); a fusão toca os dois elementos juntos. A IA não ouviu.
- **Decisões da IA:** números, custos, teclas e os nomes das fusões que o Caio não citou.
- **Custo (GTX 1050 Ti), com 104 chamas:** Ultra de 16,0 para 16,7 ms por quadro; Alta de 9,4 para 9,7 ms. Na Alta houve picos com e sem fogo.
- **Testes:** nove com 0 falhas; novos `teste_elementos.gd` e `teste_mandinga.gd`. Revisão independente: achados corrigidos, entre eles trava e dano sem fim na poça.
- **Fora desta fase:** masmorra e chefe, ainda em 2D; resistências por inimigo; elementos usados pelos inimigos.
- **Não feito:** jogar à mão e ouvir os sons. A DLL só existe para Windows x64.
- **Imagens:** `capturas/fase8-elementos.png` e `capturas/fase8-hud.png`.

## Fase 7: impacto visual e sonoro dos ataques (27/12/2026)

Pedido do Caio. Efeitos e sons aprovados por ele em 27/12/2026. Sem commit ainda.

- **No ponto atingido (`impacto.gd`):** lascas e pó conforme o material (terra, barro, pedra, madeira, planta, água e ferro) e sangue discreto em quem é ferido. O ponto é o da malha, não o da caixa de colisão. De noite tudo escurece, menos a faísca. Na qualidade Baixa sai metade.
- **Bala que não fere:** bate no que estiver no caminho. Quando o tiro no Capanga erra, passa ao lado e levanta pó logo atrás dele.
- **Facão:** bate em peça ao alcance, com lascas, faísca na pedra e uma pausa curta. O dano e o tempo dos golpes não mudaram.
- **Defesa e aparo:** faísca na lâmina, também no aparo do ataque pesado com Espaço.
- **Capanga:** o desenho recua 14 cm por 0,12 s ao ser ferido; o corpo e as regras não saem do lugar. Pó quando ele cai.
- **Tiro:** fumaça na boca da carabina.
- **Som:** golpe no ar (só no ataque do clique, com o ponto forte no contato), impacto em terra, pedra e madeira, defesa e aparo. O som do Capanga e o dos impactos têm posição (`play_sfx_3d` em `scripts/audio_manager.gd`); o ouvinte fica no Lampião e gira com a câmera. Os do Lampião e o do tiro que acerta ficam no centro.
- **Origem dos sons:** cinco recortes CC0 do pacote de candidatos de 22/12, escolhidos pela IA por medida, sem ouvir; o golpe no ar é síntese própria. Gerados por `assets/art/tools/sons_impacto.py`; registro em `ART_PROVENANCE.md`.
- **Custo (Alta, GTX 1050 Ti):** com dez impactos por segundo, quadro mediano de 8,2 para 8,3 ms e p99 de 10,0 para 10,5 ms. O primeiro golpe em cada peça custa até cerca de 30 ms, uma vez.
- **Testes:** sete com 0 falhas; os do impacto estão em `teste_combate.gd`. Revisão independente: achados corrigidos.
- **Fora desta fase:** masmorra e chefe, que ainda são 2D; o Capanga continua sendo um desenho plano; voz e som próprio de dano do Lampião.
- **Não feito:** ouvir os sons e jogar à mão.
- **Imagem:** `capturas/fase7-impactos.png`.

## Chão mais leve, sombra do capim e vento por planta (27/12/2026)

Pedidos do Caio: medir as quatro qualidades, otimizar o material do chão com a Ultra na qualidade máxima, dar sombra ao capim e impedir que cactos e gravetos balancem como capim. Chão, sombra do capim e vento aprovados pelo Caio em 27/12/2026. Sem commit ainda.

- **Chão (`chao.gdshader`):** lê só as texturas que aparecem em cada ponto. Fora da Ultra, o ruído vem de uma tabela pronta (`texturas/sorteio.res`, refeita por `texturas/sorteio.gd`), e as ondas do terreno somem só onde um ponto da tela já cobre uma onda inteira.
- **Ultra:** mantém o ruído calculado, o relevo por pixel, a escala de 125% e a SSAO. Nas nove vistas, de 99,8% a 99,98% dos pontos ficaram idênticos com o chão novo; duas fotos da mesma versão ficam entre 99,97% e 99,99%.
- **Alta:** pelo menos 99% dos pontos mudam no máximo 2 níveis de cor em 255.
- **Sombra do capim (`vegetacao.gd`):** as 790 touceiras projetam sombra em Média, Alta e Ultra. Folhas e gravetos, não.
- **Vento (`planta.gdshader`, `formas.gd`):** cactos parados, também os do horizonte. O arbusto seco tem o pé firme, treme só na ponta e não cede mais a quem passa. O capim não mudou.
- **FPS** (`benchmark_3d.gd`, GTX 1050 Ti, 1152×768, sem VSync; média geométrica de nove vistas, medianas de três rodadas válidas). O ganho é sobre a coluna "Com luz e água novas":

| Qualidade | Antes da luz e água novas | Com luz e água novas | Com o chão novo | Final, com sombra do capim | Ganho final |
|---|---:|---:|---:|---:|---:|
| Ultra | 60,5 | 54,1 | 64,0 | 63,1 | +17% |
| Alta | 95,1 | 84,2 | 111,6 | 110,2 | +31% |
| Média | – | 122,5 | 157,1 | 155,3 | +27% |
| Baixa | – | 236,3 | – | 310,1 | +31% |

- **O que mais pesa agora** (`--partes`, versão final, média de quatro vistas; as partes se sobrepõem e abaixo de 0,3 ms é ruído):

| Parte (ms por quadro) | Ultra | Alta | Média | Baixa |
|---|---:|---:|---:|---:|
| Quadro inteiro | 16,5 | 9,4 | 6,8 | 3,4 |
| Material do chão | 4,5 | 1,2 | 0,8 | 0,5 |
| Relevo por pixel, em todos os materiais | 3,2 | – | – | – |
| Sombras | 2,8 | 1,8 | 1,4 | 0 |
| Pedra e capim extras | 1,8 | – | – | – |
| Peças do cenário | 1,7 | 1,7 | 1,5 | 1,0 |
| Capim e miudezas | 1,7 | 1,6 | 1,2 | 0 |
| Suavização de bordas | 1,7 | 0,8 | 0,4 | 0 |
| Reflexo da água | 1,1 | 0,7 | 0 | 0 |
| Lampião e armas | 0,7 | 0,8 | 0,8 | 0,8 |

- **Testes:** sete com 0 falhas; `teste_vegetacao.gd` confere o vento por planta e a sombra do capim. Revisão independente: achados corrigidos.
- **Não feito:** jogar à mão e medir em outra placa.
- **Imagens:** `capturas/chao-antes-depois.png` (Ultra em cima, Alta embaixo; antes à esquerda. O céu e a serra estão congelados e escuros por causa do modo de comparação) e `capturas/capim-sombra-antes-depois.png`.

## Luz, água, horizonte e cor (27/12/2026)

Pedido do Caio: instanciamento procedural, texturas PBR, reflexos planares, bloom emissivo, luz volumétrica, color grading, oclusão ambiente, shaders e sombras profundas. Visual aprovado pelo Caio em 27/12/2026, com a poça e os lampiões nos lugares atuais. Sem commit ainda, por ordem dele.

- **Instanciamento procedural (`horizonte.gd`, `serra.gdshader`):** 650 cactos, arbustos e pedras além da área andável, em MultiMesh, com menos triângulos; três cristas de serra no horizonte, com a cor da hora.
- **Reflexo plano (`agua.gd`, `agua.gdshader`):** um barreiro raso ao lado da estrada, perto da célula (10, 9), sem colisão. Uma câmera espelhada desenha a cena em meia resolução, sem sombras e só com a poça à vista. O vento e quem pisa fazem marola.
- **Bloom emissivo (`luzes.gd`):** três lampiões a querosene, dois na porta e um no pilar de taipa. Acendem ao escurecer. Sem sombra própria: as três sombras custavam cerca de 23 ms por quadro no Ultra.
- **Luz volumétrica (`raios.gdshader`):** poeira acesa pelo sol ou pela lua, com a sombra do que tapa o céu. É calculada na imagem, porque este renderizador não tem névoa volumétrica; só aparece com o astro à frente da câmera.
- **Cor, oclusão e sombra (`ceu.gd`):** sombra puxada para o azul e luz para o ouro; oclusão ambiente (SSAO) onde as superfícies se encostam. No Ultra o raio dela é 2,0, porque com 0,7 e o 3D a 125% apareciam linhas no chão distante. A névoa agora termina a 95 m, e não a 75 m.
- **Texturas PBR:** já existiam (cor, relevo, brilho e oclusão). Não mudaram; agora recebem também a luz dos lampiões.
- **Menos triângulos ao longe (`formas.gd`):** as peças com mais de 2.000 triângulos ganharam níveis de detalhe. Na vista inicial, o quadro caiu de 2,7 para 1,7 milhões de triângulos, já com tudo o que entrou.
- **Por qualidade:** Ultra e Alta têm tudo; Média tem a correção de cor e reflete só a cor do céu; Baixa não tem esses efeitos, só serras, lampiões e a água simples.
- **Testes:** `teste_visual.gd`, incluído em `verificar.sh`. Sete testes com 0 falhas. Revisão independente de código e aparência: nove achados, todos corrigidos.
- **Mudança em teste de outra tarefa:** em `teste_combate.gd`, a célula de controle passou de (8, 9) para (13, 9), porque a poça ocupa a primeira.
- **FPS antes e depois:** Alta de 95,1 para 84,2 e Ultra de 60,5 para 54,1; o chão novo recuperou essa perda (seção acima).
- **Não feito:** jogar à mão.
- **Imagem:** `capturas/visual-antes-depois.png`.

## Fase 5: vegetação interativa e detalhes do terreno (27/12/2026)

Pedido do Caio. Aceite visual pendente.

- **Capim (`vegetacao.gd`):** 790 touceiras em manchas, fora da estrada, da entrada da porta e do pé das peças. Deita e abre caminho para o Lampião, o Capanga e as duas bolas de graveto; o arbusto seco e os cactos não reagem (o arbusto vergava de leve até a mudança do vento por planta).
- **Vento (`planta.gdshader`):** lufadas atravessam o mapa a cerca de 2,8 m/s, no sentido do vento.
- **Terreno:** 330 punhados de folhas secas, 220 gravetos e 340 pedras. Só aparência, sem colisão. O desenho do chão (`chao.gdshader`) não mudou nesta fase.
- **Como a planta sabe quem passa:** parâmetro global de shader `corpos`, declarado em `project.godot` ([shader_globals]). Vale também para as cópias de material do Ultra.
- **Qualidade baixa:** tudo isso some. Capim e pedras projetam sombra; folhas e gravetos, não.
- **Testes:** `teste_vegetacao.gd`, incluído em `verificar.sh`. Seis testes com 0 falhas.
- **Benchmark (`benchmark_3d.gd`, qualidade alta, GTX 1050 Ti, 1152×768, sem VSync):** medianas de cinco rodadas válidas de cada versão, alternadas, sem outro teste do Godot aberto. A vista correndo no capim é nova.

| Vista | FPS antes | FPS depois | Diferença |
|---|---:|---:|---:|
| Terceira pessoa | 98,4 | 94,5 | −4,0% |
| Perto | 145,3 | 141,1 | −2,9% |
| Porta | 115,5 | 111,0 | −3,9% |
| Correndo no capim | 96,8 | 93,1 | −3,8% |
| Isométrica | 133,9 | 123,2 | −8,0% |
| Mapa inteiro | 100,9 | 95,7 | −5,2% |
| Combinado (média geométrica) | 113,7 | 108,4 | −4,6% |

  Primitivas +2,9%, chamadas de desenho +5,9%, GPU +0,2 a +0,6 ms por quadro; carga do mapa sem mudança clara (3,2 e 3,4 s). A medição é da versão anterior ao desvio do pé das peças, que não acrescenta plantas. Ultra e Média não foram medidas. Anterior à sombra do capim.
- **Imagem:** `capturas/fase5-vegetacao.png`.

## Terceira pessoa, dia e noite e regras do 2D (26/12/2026)

Pedidos do Caio: Lampião v18, câmera em terceira pessoa, dia e noite de 2,4 horas reais, menu do Esc com troca de câmera e todas as funções do jogo 2D. Aprovação visual e de jogo: pendente, do Caio.

- **Começo:** o jogo abre no menu inicial do 2D, com três saves próprios deste projeto.
- **Regras do 2D:** `scripts/`, `scenes/`, `assets/` e `shaders/` são cópias do commit `28d8337`. `jogo.gd` estende `scripts/exploration.gd` e troca só movimento, câmera e desenho: Capanga, ataque automático, aparo, Lapada, recarga, XP, espólio, inventário, atributos, loja, tutorial, GOD MODE, saves, porta trancada.
- **Ainda em 2D:** a masmorra e o chefe abrem nas telas originais. O Capanga é o desenho do 2D em pé no cenário. Rifle e peixeira não aparecem na mão, por falta de modelo com licença; a peixeira parada usa o clipe `soco`.
- **Câmera:** terceira pessoa com o mouse; Alt solta o cursor; a peça que fica entre a câmera e o Lampião some e deixa só a sombra. Esc > Configurações > Vídeo troca para isométrica, e a escolha fica salva. M mostra o mapa inteiro; a roda aproxima.
- **Dia e noite:** `relogio.gd` (24 h = 8.640 s reais) e `ceu.gd`. O sol nasce em +X às 6h e se põe às 18h; a lua faz o oposto; as sombras acompanham. A hora aparece no HUD e vai no save. O relógio também anda na masmorra e para nas pausas. H adianta uma hora, só para conferir.
- **Claridade pelo sol (26/12/2026, pedido do Caio):** a luz cresce com a altura do sol e tem o pico às 12h: sol 1,55 (antes 0,62), ambiente 0,5 (antes 0,15), céu azul e horizonte claro. Amanhecer, entardecer e noite não mudaram. Aprovado pelo Caio em 26/12/2026.
- **Relógio do HUD (26/12/2026, pedido do Caio):** `scripts/realtime_hud.gd` redesenha a cada minuto do jogo, também com uma pergunta aberta. Os ponteiros marcam a hora, e o sol vira lua das 18h às 6h. Aprovado pelo Caio em 26/12/2026.
- **Interface refeita (26/12/2026, pedido do Caio):** HUD sem caixas, com retrato rodeado pela experiência, ações em círculos, balas do pente e minimapa redondo centrado no jogador. Menu inicial, pausa, configurações, inventário, atributos, loja e tutorial seguem o mesmo estilo (`scripts/menu_visual.gd`). A imagem `assets/art/ui/menu_fundo.jpg` é uma captura do próprio jogo. A versão anterior de HUD, inventário, loja e tutorial está em `GAME/interface-antes-de-refazer.zip`. Comparação em `capturas/interface/`. Aceite visual pendente.
- **HUD no estilo do LoL e cantos arredondados (26/12/2026, pedido do Caio):** substitui a HUD sem caixas do item anterior. Conjunto central com retrato, nível e experiência, habilidades Q, E, R e F sobre vida e mana, seis itens e ouro; minimapa quadrado no canto. Só a organização segue o LoL; os desenhos são do projeto. A versão com cantos cortados está em `GAME/interface-cantos-cortados.zip`. Imagens: `capturas/interface/comparar-hud-estilo-lol.png` e `telas-arredondadas.png`. Aceite visual pendente.
- **HUD à esquerda e tamanho ajustável (26/12/2026, pedidos do Caio):** o conjunto central foi para o canto inferior esquerdo; o minimapa continua à direita. Em Configurações > Interface, "Tamanho da HUD" vai de 100% a 50% (a opção já existia como "Escala da interface"). Ao reduzir, cada parte fica presa ao seu canto. Imagem: `capturas/interface/hud-esquerda.png`. Aceite visual pendente.
- **Combate em terceira pessoa (27/12/2026, pedido do Caio):** regras em `combate.gd`, armas e braços em `armas.gd`, teste em `teste_combate.gd`. WASD + Ctrl esquiva; botão esquerdo atira ou golpeia (o ataque automático só continua na câmera isométrica); botão direito abre a mira em primeira pessoa com a carabina e ergue a peixeira na defesa. A defesa segura golpes pela frente enquanto o botão estiver preso; flecha, só nos primeiros 0,3 s. Nenhum inimigo do mapa 3D atira flecha ainda. Na mira, o tiro no alvo não erra; sem mirar, continua a chance de 90%.
- **Armas guardadas (27/12/2026, pedido do Caio):** a carabina fica a tiracolo, do ombro esquerdo ao quadril direito, com o bico para baixo e correia de couro sobre a roupa. A peixeira fica na bainha do cinto, do lado esquerdo; a mão vai até ela para tirar e guardar. Os dois modelos do Sketchfab indicados pelo Caio não foram usados: não têm download nem licença. Imagem: `capturas/interface/armas-guardadas.png`. Aceite visual pendente.
- **Validação de posições (27/12/2026, pedido do Caio):** medidas em 3D em 80 poses (oito clipes, mira, tiro, defesa, saque, guarda e esquiva) e nas 15 peças do mapa. Nenhuma peça flutua nem encosta em outra. Corrigido: bainha e cabo entravam até 7 cm no braço e no casaco; a coronha entrava 8 cm no ombro ao atirar; a peixeira atravessava o corpo no saque; a arma chegava atrasada na mão; pedras e capim nasciam dentro das peças. Restos medidos: ao guardar a peixeira, a lâmina cruza a manga até 3 cm por um instante; a correia afunda até 2,4 cm no ombro com os braços erguidos; defendendo e olhando bem para baixo, o cabo entra 1,9 cm na manga; duas pedrinhas ou folhas de `vegetacao.gd` ficam no pé de uma pedra e de um cacto. Na mira a coronha passa pelo pescoço, fora da vista. Imagem: `capturas/interface/validacao-posicoes.png`.
- **Pegadas, ataques e defesa (27/12/2026, pedido do Caio):** `golpes.gd` guarda as poses e `armas.gd` as aplica. Carabina: ombro esquerdo à frente, joelhos dobrados, rosto na coronha, coice, alavanca que abre e fecha com a mão, cápsula que salta e recarga com três cartuchos. Peixeira: sequência de talho, revés e estocada, com preparação, contato em 0,17 s, pausa curta no acerto e volta. O dano agora sai no contato. Defesa com a lâmina atravessada e aparo que varre para fora. Limites: punho até 58° de dobra e 26° de desvio. Não foi achado manual de luta com peixeira; os golpes são adaptação. Restos medidos: com o olhar para baixo, a coronha entra até 7 cm no ombro, por baixo do casaco; o braço esquerdo fica quase esticado enquanto a alavanca se move. Imagem: `capturas/interface/pegadas-e-golpes.png`.
- **Facão, pegadas e bainha (27/12/2026, pedido do Caio):** a peixeira 3D deu lugar a um facão de desenho próprio, no tipo da referência que ele mandou (Mercenary Machete, de SorenFalske), que continua sem download e sem licença; nada foi copiado do arquivo dela. Pegadas resolvidas com a malha da mão: cada dedo fecha até encostar na arma (`assets/art/tools/pegadas/`). Coronha 3,5 cm mais curta, para o braço dele. Bainha presa ao cinto por uma tala, do lado esquerdo, por fora do casaco e com a ponta para trás; o braço esquerdo se abre um pouco para passar por ela. Restos medidos: em um ponto da corrida a cauda do casaco cobre a ponta da bainha; na recarga, a carabina encosta na manga até 2 cm. O nome no jogo continua Peixeira. Imagem: `capturas/interface/facao-pegadas-bainha.png`. Aceite visual pendente.
- **Coronha, coldre e saque (27/12/2026, pedido do Caio; substitui o lugar da bainha descrito acima):** a soleira fica presa ao peito e encosta na frente do ombro; o tronco acompanha a altura do olhar. Medido em nove poses de tiro: de 0 a 12 mm de folga, com 1 mm de contato em uma (antes, até 72 mm para dentro). A bainha fica no coldre esquerdo do cinto, por baixo do sobretudo, e gira entre o quadril e a coxa; a aba voa na corrida e a mostra. Saque refeito: a mão esquerda puxa a aba, a bainha se empina, o tronco gira e o braço direito passa pela frente do corpo (antes, atravessava a barriga e a mão ficava 6 cm longe do cabo). Com o facão guardado, o primeiro golpe é o próprio saque, que corta de baixo para cima e fere em 0,36 s; os seguintes continuam em 0,17 s. Restos medidos: a ponta da bainha encosta até 2 cm na bota ao andar; o cabo cruza a beira do casaco até 4 cm em dois pontos da corrida; na recarga a carabina entra até 6 cm no antebraço; na mira em primeira pessoa a coronha passa pelo pescoço, fora da vista. Imagem: `capturas/interface/coronha-coldre-saque.png`. Aceite visual pendente.
- **Saque e recarga por referência (27/12/2026, pedido do Caio; substitui o saque e a recarga descritos acima):** saque baseado em esgrima histórica (https://www.youtube.com/watch?v=Fg-lqlehJUU) e em iaidô (https://rickardvh.github.io/budo-notes/iaido/znkr/mae.html): a mão esquerda segura e deita a bainha, a direita pega o cabo por cima, a lâmina sai para a frente na altura da barriga e a ponta dá a volta pela esquerda. No ataque, isso já é um corte horizontal; fora dele, termina com a ponta para o adversário. Recarga baseada em Red Dead Redemption 2 (https://www.youtube.com/watch?v=9fGm2EgeZM0, Lancaster, a partir de 2:25): cano para cima e para a esquerda, coronha junto às costelas, janela virada para o rosto, mão esquerda sob a madeira e a direita entre o cinto e a janela. As referências serviram só de observação; nada foi copiado. Medido em 76 poses de saque, guarda e recarga: nenhum ponto da carabina dentro do braço (antes, até 6 cm); a mão esquerda entra até 1 cm na bainha ao segurá-la, 1,8 cm ao pegar e ao soltar; a lâmina encosta 1 cm no quadril em um quadro. Imagem calculada fora do motor, com as malhas e os ossos do jogo: `capturas/interface/saque-e-recarga-medidos.png`. Aceite visual pendente.
- **Pulso reto no saque e na guarda (27/12/2026, pedido do Caio):** a mão esquerda agora vira a bainha com o fio para fora, como no iaidô, e a lâmina acompanha o antebraço. Dobra do pulso direito medida quadro a quadro: até 18° ao puxar e 16° ao guardar (antes, até 85°). Na defesa, no aparo e ao segurar um golpe, até 8° (antes, até 32° na defesa); a lâmina segue atravessada na frente do rosto. No talho, no revés e na estocada, também até 8° (antes, até 39°): braço, cotovelo e lâmina foram resolvidos de novo para a ponta chegar ao alvo no contato, e o cabo escorrega 25° na palma, como num aperto de mão. O giro do antebraço fica até 84° nos golpes; ao pegar o cabo na bainha ainda chega a 113°. Imagem dos golpes no jogo: `capturas/interface/pulso-reto-golpes.png`. Imagem da defesa: `capturas/interface/pulso-reto-defesa.png`. Capturas no próprio jogo, com saque, guarda, defesa e recarga: `capturas/interface/facao-e-recarga-no-jogo.png`. A tira de couro das costas da bainha ficou mais curta, para a mão fechar no cabo (`assets/art/tools/armas.py`, `modelos/armas.glb`). Imagem calculada com as malhas e os ossos do jogo: `capturas/interface/pulso-reto.png`. Aceite visual pendente.
- **Materiais (27/12/2026, pedido do Caio):** cor com sujeira e desgaste, relevo e brilho próprios por material. `texturas/materiais.py` refaz barro, pedra e tábua sobre as texturas CC0 e cria aço, latão, ferro, couro e madeira de coronha; `gasto.gdshader` cuida das armas, com quinas gastas. O chão ganhou mapa de brilho. As roupas do Lampião já tinham os três mapas e não mudaram. Custo na GTX 1050 Ti: Alta de 94 para 79 FPS no início e de 122 para 106 no portal; Ultra de 55 para 51 e de 64 para 61. Imagem: `capturas/interface/materiais-antes-alta-ultra.png`. Aceite visual pendente.
- **Energia (27/12/2026):** barra amarela abaixo da mana, 100 pontos. Esquiva gasta 5; corrida gasta 0,5 por segundo depois de 10 s seguidos. Decisões sem pedido explícito: volta 2 por segundo sem correr, e zerada só permite andar até chegar a 5. Não vai no save.
- **Seis espaços da HUD:** só consumíveis, sem a Poção de Vida. Ainda não existe outro consumível no jogo, então ficam vazios.
- **Qualidade Ultra (27/12/2026, pedido do Caio):** `ultra.gd`, `relevo.gdshader` e a parte `ULTRA` de `chao.gdshader` e `planta.gdshader`. As fendas do chão, da pedra, do barro e da madeira têm fundura calculada por pixel (parallax occlusion mapping), com parede e sombra própria; a borda dos objetos continua a da malha. Também: pedras e capim a mais, nuvens, sombra de 8192, 3D a 125%. Alturas em `texturas/*_alt.png`, geradas por `texturas/alturas.py` a partir das texturas CC0 já usadas. Na GTX 1050 Ti a 1152x768: 55 a 85 FPS, contra 98 a 206 na Alta. Imagens: `capturas/interface/combate-e-ultra.png` e `alta-e-ultra.png`. Aceite visual pendente.
- **Como abrir:** `GAME/Jogar 3M.bat` abre esta versão. A lista do Godot do Caio só tinha a versão GDScript e o jogo 2D.
- **Qualidade gráfica:** Esc > Configurações > Vídeo. Medido na mesma vista, sem VSync, GTX 1050 Ti: Alta 100 FPS, Média 118 a 124, Baixa 226. A Baixa desenha o 3D em 60% da resolução, sem suavização de bordas, sombras, capim, pedrisco e poeira. Não foi testada em PC fraco.
- **FPS e ping:** `desempenho.gd`, no canto superior direito. O ping mostra um traço, pois o jogo não tem rede.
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
