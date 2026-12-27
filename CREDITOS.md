# Créditos — mapa 3D da exploração (teste isolado)

- **Cenário** (chão, cactos, arbustos, bolas de graveto, rochas, pilar, porta, areia): formas feitas em código neste projeto, com as texturas abaixo.
- **Texturas** (`texturas/`, 1K, CC0 1.0: uso comercial livre, crédito opcional; tingidas no jogo):
  - Terra: Mud Cracked Dry 03, de Dimitrios Savva e Dario Barresi — https://polyhaven.com/a/mud_cracked_dry_03
  - Rocha e arco: Sandstone Cracks, de Rob Tuytel — https://polyhaven.com/a/sandstone_cracks
  - Madeira: Weathered Planks, de Dimitrios Savva e Dario Barresi — https://polyhaven.com/a/weathered_planks
  - Taipa e ferragens: Clay Plaster, de Amal Kumar — https://polyhaven.com/a/clay_plaster
  - Areia: Ground093C, de ambientCG — https://ambientcg.com/a/Ground093C
  - Licenças: https://polyhaven.com/license e https://docs.ambientcg.com/license/
- **Tripo:** um mandacaru foi gerado na conta do Caio, mas não foi exportado e não está no mapa.
- **`scripts/`, `scenes/`, `assets/`, `shaders/`:** cópia do jogo 2D (commit `28d8337`); origem da arte em `assets/art/`. Dos 16 áudios, nenhum tem prova de licença para redistribuição avulsa.
- **Personagem** (`modelos/lampiao-v18.glb`, cópia sem alteração): créditos abaixo, copiados da revisão v18.

---

# Créditos — Lampião, revisão v18 (estudo 3M)

Os três modelos do Sketchfab usam a licença Creative Commons Attribution 4.0 (CC BY 4.0), conferida na página e na API do Sketchfab em 24/12/2026. Ela permite uso comercial e adaptação, desde que o crédito e o aviso de alterações acompanhem o jogo.

## 1. Cangaceiro Lampião

- Autor: AdrianoCarneiro — https://sketchfab.com/AdrianoCarneiro
- Fonte: https://sketchfab.com/3d-models/cangaceiro-lampiao-66124922b5ff47cd95bcc1322995cce9
- Licença: CC BY 4.0 — https://creativecommons.org/licenses/by/4.0/
- Usado em: gibão, camisa, bandoleiras, lenço, calça e chapéu de cangaceiro (alternativo).
- Alterações: cabeça, óculos, tira do queixo e joelheiras removidos, cintura afinada, calça refeita do meio da coxa para baixo, dedos separados, mangas da camisa inteiras na largura original e refletidas da esquerda para a direita, pontas do laço separadas do colete, manga mais justa e com couro novo, malha soldada e reduzida, pernas cortadas no joelho para receber as botas, nova cor.
- Atenção: o autor declara foto do Pinterest e etapas de IA (Google AI Studio e Tencent Hunyuan). A licença do modelo não comprova os direitos sobre a foto.

## 2. Dark Hunter – Female Gunslinger Outfit Set

- Autor: Vu. (vukhiemton1201) — https://sketchfab.com/vukhiemton1201
- Fonte: https://sketchfab.com/3d-models/dark-hunter-female-gunslinger-outfit-set-da06b04d017b48409d85e8939706aca6
- Licença: CC BY 4.0 — https://creativecommons.org/licenses/by/4.0/
- Usado em: sobretudo, chapéu, cinto com coldres, potes e botas.
- Alterações: peças ajustadas ao corpo do Lampião, manga longa do sobretudo retirada (fica a curta), malha reduzida, cores refeitas com a paleta Q5, novos pesos e ossos.
- Não usados: corpo, máscara, cabelo, luvas e besta.

## 3. Secret Agent Male Character | High Poly Version

- Autor: Sho 80 (sho80) — https://sketchfab.com/sho80
- Fonte: https://sketchfab.com/3d-models/secret-agent-male-character-high-poly-version-cef933b56ef04021bbd323327f121887
- Licença: CC BY 4.0 — https://creativecommons.org/licenses/by/4.0/ (conferida em 25/12/2026)
- Usado em: mãos e barba.
- Alterações: partes recortadas, malha reduzida, mão esquerda espelhada para a direita, punho refeito, barba ajustada a outro rosto, cores refeitas com a paleta Q5, novos pesos.
- Não usados: rosto, cabelo, corpo e roupa.

## 4. MakeHuman (cabeça)

- Autor: MakeHuman Community — https://github.com/makehumancommunity/makehuman
- Licença dos modelos e formas: CC0 1.0 (domínio público), conferida em LICENSE.md e LICENSE.ASSETS.md do repositório.
- Usado em: malha da cabeça, das orelhas, do pescoço, dos olhos e dos braços (sob a manga).
- Alterações: formas misturadas para um homem adulto de rosto quadrado, cabelo curto criado sobre a malha, braços ajustados ao esqueleto do Lampião, pintura própria.

## 5. CMU Graphics Lab Motion Capture Database (movimento)

- Fonte: http://mocap.cs.cmu.edu — arquivos BVH obtidos do espelho https://github.com/una-dinosauria/cmu-mocap
- Licença: uso livre em pesquisa e em projetos comerciais, segundo o README da conversão.
- Usado em: corrida (sujeito 09, tomadas 01 a 11) e caminhada (sujeito 07, tomadas 01 a 03 e 06 a 11), como média dos ciclos; arranque (sujeito 104, tomada 54, "StartRun"); parada (sujeito 16, tomada 08, "run/jog, sudden stop"); soco (sujeito 13, tomada 17, "boxing", média de seis diretos de direita). O parado, o olhar ao redor e a checagem dos acessórios foram criados neste projeto.
- Alterações: ciclo espelhado e suavizado, medidas adaptadas ao Lampião, contato dos pés recalculado, inclinação e braços ajustados.

## Texto para a tela de créditos

"Cangaceiro Lampião" por AdrianoCarneiro, "Dark Hunter – Female Gunslinger Outfit Set" por Vu. (vukhiemton1201) e "Secret Agent Male Character | High Poly Version" por Sho 80, via Sketchfab, licença CC BY 4.0 (creativecommons.org/licenses/by/4.0). Modelos modificados. Cabeça baseada no MakeHuman (CC0). The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

## Feito neste projeto

Correias de coxa, cabelo, pintura do rosto, esqueleto, pesos, adaptação dos movimentos, simulação do tecido, texturas recoloridas e textura de couro da manga longa (gerada por código, sem imagem de terceiros).

## Carabina e peixeira

`modelos/armas.glb`: desenho próprio do projeto, gerado por `assets/art/tools/armas.py` no Blender. Nenhum modelo de terceiros.

## Fontes

- **Almendra** (Bold), de Ana Sanfelippo, e **Alegreya Sans** (Medium e Bold), de Juan Pablo del Peral, Huerta Tipográfica. Licença SIL Open Font License 1.1, em `fontes/`. Obtidas de https://github.com/google/fonts em 27/12/2026, sem alteração.

## Magias

`feitico.gd` e seus shaders: código próprio do projeto, com as texturas CC0 já listadas aqui. A primeira versão partiu das paletas e dos tempos do pixelfx (https://github.com/patch-gg/pixelfx), licença MIT; nenhuma folha dele está no jogo.

## Mapas de altura

`texturas/*_alt.png`: derivados das texturas CC0 listadas neste arquivo, por `texturas/alturas.py`.

## Cor e brilho dos materiais

`texturas/*_cor.jpg`, `*_uso.png` e `*_bri.png`: derivados das mesmas texturas CC0. `aco`, `latao`, `ferro`, `couro` e `coronha`: gerados pelo projeto em `texturas/materiais.py`, sem imagem de terceiros.
