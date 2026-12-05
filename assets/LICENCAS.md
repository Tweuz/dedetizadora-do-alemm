# Licenças do material de terceiros

## Texturas (`assets/texturas/`)
Todas do **Poly Haven** (https://polyhaven.com), licença **CC0 1.0** (domínio público: uso livre, inclusive comercial,
sem obrigação de crédito). Baixadas em 1K (mapa difuso), reduzidas para 256 px (512 px no chão), cor um pouco
dessaturada, brilho médio normalizado e paleta de 64 cores (estilo PS1). Importadas com mipmaps e usadas com filtro "nearest".

| Arquivo | Asset no Poly Haven | Autor(es) | Uso no jogo |
|---|---|---|---|
| `brown_mud_leaves_01.png` | https://polyhaven.com/a/brown_mud_leaves_01 | Rob Tuytel | chão de terra (`terra`) |
| `rocks_ground_02.png` | https://polyhaven.com/a/rocks_ground_02 | Rob Tuytel | cascalho dos caminhos (`cascalho`) |
| `stone_wall_02.png` | https://polyhaven.com/a/stone_wall_02 | Dario Barresi, Charlotte Baglioni | pedra: túmulos, muros, mureta (`pedra`) |
| `rustic_stone_wall.png` | https://polyhaven.com/a/rustic_stone_wall | Dimitrios Savva | paredes da capela, vala, cela (`reboco`) |
| `weathered_brown_planks.png` | https://polyhaven.com/a/weathered_brown_planks | Dimitrios Savva, Rico Cilliers | madeira: piso, bancos, vigas (`madeira`) |
| `rusty_metal_02.png` | https://polyhaven.com/a/rusty_metal_02 | Rob Tuytel | ferro: grades, cofre, caixa, alavancas (`ferro`) |
| `monastery_stone_floor.png` | https://polyhaven.com/a/monastery_stone_floor | Amal Kumar | piso da capela (`piso_capela`) |
| `damaged_plaster.png` | https://polyhaven.com/a/damaged_plaster | Amal Kumar | reboco descascado por dentro da capela (`reboco_interno`) |
| `medieval_wood.png` | https://polyhaven.com/a/medieval_wood | Rob Tuytel | lambri, púlpito, confessionário (`lambri`) |
| `medieval_blocks_02.png` | https://polyhaven.com/a/medieval_blocks_02 | Rob Tuytel | parede do salão do subsolo (`sub_salao_parede`) |
| `cobblestone_floor_04.png` | https://polyhaven.com/a/cobblestone_floor_04 | Rob Tuytel | piso do salão do subsolo (`sub_salao_piso`) |
| `mossy_stone_wall.png` | https://polyhaven.com/a/mossy_stone_wall | Amal Kumar | parede da sala sul do subsolo (`sub_sul_parede`) |
| `mossy_cobblestone.png` | https://polyhaven.com/a/mossy_cobblestone | Sơn Nguyễn | piso da sala sul do subsolo (`sub_sul_piso`) |
| `castle_brick_07.png` | https://polyhaven.com/a/castle_brick_07 | Rob Tuytel | parede da sala leste do subsolo (`sub_leste_parede`) |
| `brick_floor_02.png` | https://polyhaven.com/a/brick_floor_02 | Charlotte Baglioni | piso da sala leste do subsolo (`sub_leste_piso`) |
| `castle_brick_02_red.png` | https://polyhaven.com/a/castle_brick_02_red | Rob Tuytel | parede da sala do pentagrama (`sub_pent_parede`) |
| `dirty_tiles.png` | https://polyhaven.com/a/dirty_tiles | Matterfield, Jenelle van Heerden | piso da sala do pentagrama (`sub_pent_piso`) |
| `old_planks_02.png` | https://polyhaven.com/a/old_planks_02 | Rob Tuytel | forro de tábuas do subsolo (`teto_madeira`) |
| `dirt_floor.png` | https://polyhaven.com/a/dirt_floor | eye-candy.xyz | reserva (não usada) |
| `forest_ground_04.png` | https://polyhaven.com/a/forest_ground_04 | Rob Tuytel, Rico Cilliers | reserva (não usada) |
| `leaves_forest_ground.png` | https://polyhaven.com/a/leaves_forest_ground | Dario Barresi, Dimitrios Savva | reserva (não usada) |

Qual arquivo vai em cada tipo: `ARQUIVO` em `scripts/texturas.gd`.

## Texturas próprias (`assets/texturas/capela/`)
Pixel art feita para o jogo (gerada por script, arte original do projeto, sem licença de terceiros): vitrais (santo, cruz,
cálice, pomba), rosácea, toalha do altar, quadros da Via-Sacra, teia, rachadura e mancha.

## Modelos 3D (`assets/modelos/kenney_graveyard/`)
**Graveyard Kit 5.0**, de **Kenney** (https://kenney.nl/assets/graveyard-kit), licença **CC0 1.0** (domínio público;
crédito opcional, mas vale pôr "Kenney" nos créditos). O `License.txt` original está na pasta.
Copiados só 12 GLB: `gravestone-bevel`, `-broken`, `-cross`, `-cross-large`, `-decorative`, `-roof`, `-round`, `-wide`,
`cross`, `cross-wood`, `grave`, `grave-border`, e para a capela: `candle`, `candle-multiple`, `column-large`,
`pillar-small`, `pillar-square`, `detail-chalice`, `detail-bowl`, `lantern-candle` (velas também no subsolo). A `Textures/colormap.png` foi escurecida e dessaturada para o estilo do jogo
(o original é colorido/cartoon). Usados nos túmulos novos de `mapa_expansao._espalhar_tumulos`.

## Lembretes
- Meshy gratuito exige crédito: se usar, pôr "Modelos gerados com Meshy" na tela de créditos.
- Não usar pesos Qwen-Image 2.1 (licença de pesquisa, sem uso comercial).
