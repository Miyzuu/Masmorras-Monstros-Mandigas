# Pegadas das armas

Fecham cada dedo do Lampião até encostar na arma, com a malha e o esqueleto de `modelos/lampiao-v18.glb` e as armas de `modelos/armas.glb`. O resultado foi copiado para as tabelas `FACAO`, `CORONHA` e `GUARDA_MAO` de `armas.gd`.

Rodar a partir da raiz do projeto, com os cinco arquivos copiados para ela:

- `blender -b --python r2.py -- facao` (ou `apoio`): facão e mão esquerda no guarda-mão.
- `blender -b --python r3.py`: mão direita na alavanca. `r4.py`: só o polegar dela.
