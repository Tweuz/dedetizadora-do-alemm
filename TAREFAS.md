# Tarefas para o Claude Code (PC do Mateus)

Como usar: o Claude (navegador) escreve aqui o que precisa de tela/GPU. O Claude Code
faz uma tarefa por vez, marca [x], faz commit e `git push origin claude/jogo-completo`.
Sempre `git pull origin claude/jogo-completo` antes. Ler o CLAUDE.md primeiro.

## Para fazer no PC (precisa de tela e GPU)
- [x] Abrir o jogo (Godot 4.7.2) e medir FPS no cemitério perto de 3-4 postes (`--print-fps`).
      Desligar SSAO / névoa volumétrica em `scripts/visual_polish.gd` e comparar. Se ganhar
      muito FPS, criar opção simples (constante no topo do arquivo) e deixar desligado por padrão.
      FEITO (dez/2026, Ryzen 7 5700U com Radeon integrada, 1280x720, vsync desligado, lanterna acesa,
      8 pontos: estrada, portão, cemitério com postes, cemitério aberto, capela, salão do subsolo, pentagrama, ruínas):
        Baixo (0.6, sem sombra, sem efeitos) .......... 92-167 fps (capela 137, postes 118)
        Médio (0.8, sombra, sem efeitos) .............. 55-107 fps (capela 55, postes 68)
        Médio com resolução 0.6 ...................... 77-135 fps (+25-40%: a 'Resolução do 3D' ajuda bem)
        Médio com efeitos (SSAO + névoa volumétrica) .. 50-73 fps (efeitos custam ~25-35%)
        Alto sem efeitos ............................. 57-102 fps
        Alto (1.0, sombra, efeitos) .................. 43-62 fps
      Os efeitos já são uma opção (Configurações > Efeitos pesados, `Config.efeitos`), desligados em Baixo e Médio.
      Sombras triplicam os draw calls (capela/pentagrama ~3900 no Médio contra ~650 no Baixo: sombras omni dos postes,
      lua). As luzes pequenas (velas, candelabros) já não tinham sombra; o peso era a lua (4 cascatas até 100 m).
      FEITO: lua com 2 cascatas até 40 m (`visual_polish._setup_moonlight`). Draw calls caíram pela metade e o
      Médio foi de 55-107 para 73-126 fps (capela 55 -> 77, pentagrama 63 -> 87, postes 68 -> 85).
      VRAM: 500-610 MB. Script de medição ficou fora do repo (scratchpad).
      Nova medida depois da entrada/neblina/corvos/sons/menu (mesmo PC, 1280x720):
        Baixo 72-167 fps (estrada 75, portão 85, postes 92, capela 124, subsolo 136, ruínas 166)
        Médio 62-120 fps (estrada 62, postes 68, capela 70, subsolo 85)
        Alto  43-63 fps
      A neblina da entrada custa ~2%; os corvos custavam ~5% (cada um era 8-12 peças) e agora são 1 malha por parte.
      Parte da queda nas vistas de fora (Baixo 92 -> 75 na estrada) não some tirando neblina e corvos: o notebook já
      estava quente depois de muitas rodadas; vale medir de novo com o PC frio.
- [ ] Conferir se o fade de luz dos postes (`scripts/lamp_post.gd`, sombra some a 14 m, luz a 22-30 m)
      está feio ou aparece "estalo" ao andar. Ajustar valores se precisar.
      TENTADO (dez/2026): prints parados a 12, 15, 20, 24, 28 e 32 m não mostram estalo, mas "estalo" só se vê andando.
      PENDENTE: o Mateus andar pelo cemitério e olhar os postes de longe.
- [x] Ver visualmente a capela: velas no corredor (x = ±1.6, z = -32), vitrais, bancos. Reportar o que estiver estranho.
      FEITO: prints da nave e do altar. Nada estranho: candelabros no corredor, 8 vitrais com desenho, bancos com entalhe.
      Padre sentado na cadeira atrás do altar (tests/padre_olha OK); sentado ele fica de cabeça baixa e os olhos quase não aparecem.
- [ ] Testar andar pelas ruínas (z -84 a -68): as vigas não bloqueiam mais. Ver se ficou natural.
      PENDENTE: tests/navegacao (ponto "ruinas") passa, mas "natural" só jogando.
- [ ] Ouvir os sons (grito, sussurro, rangido, vento): estão bons ou muito altos/baixos?
      PENDENTE: os sons agora são arquivos reais (audio/); o Claude não consegue ouvir. O Mateus precisa escutar.
- [x] Testar host + cliente na mesma máquina (2 janelas) e relatar bugs.
      FEITO com os testes de rede (tests/mp_host + mp_client): sem bugs. Falta jogar de verdade com o .exe e um amigo.

## Visual e modelagem (Claude Code, no PC)
- [x] Ver a escadaria nova do subsolo (ao leste da capela, grade de ferro no topo): paredes da vala, degraus, luz,
      patamar e a passagem para a sala. Ajustar material/luz/proporção. Não mexer nas constantes `ESC_*` sem rodar `tests/escadaria.gd`.
      Feito: a vala estava aberta nos lados leste/oeste/norte (dava pra pular lá dentro sem abrir a grade).
      Agora tem mureta de pedra de 1 m com capa nos 3 lados e pilares dos dois lados da grade. Luz e degraus ficaram como estavam.
- [x] Texturas: baixar de ambientCG ou Poly Haven (licença CC0, livres) para chão de terra, pedra/reboco, madeira, ferro.
      Salvar em `res://assets/texturas/` e usar no lugar das texturas geradas por código (`visual_polish.gd`). Anotar a fonte em `assets/LICENCAS.md`.
      Feito: 9 texturas Poly Haven CC0 em `assets/texturas/` (256 px, chão 512, 64 cores, mipmaps + nearest). Mapa tipo->arquivo
      em `scripts/texturas.gd`; usado por `mapa_expansao._mat`, `visual_polish` e o ferro de `puzzles_mundo`/`cela_mundo`.
      Telha e carvão continuam gerados por código. Fontes em `assets/LICENCAS.md`.
- [x] Modelos 3D simples (túmulo, cruz, árvore seca, banco, poste): se achar modelos CC0 (Poly Haven, Kenney, Quaternius)
      pode importar; manter poucos polígonos (estilo PS1) para PC fraco. Anotar licença.
      Feito (parte): Kenney Graveyard Kit (CC0, 91 GLB, 54-1100 triângulos, 1 paleta). Importados 12 (lápides, cruzes, túmulos)
      com a paleta escurecida, nos 110 túmulos novos (as posições não mudaram; colisão por caixa invisível). O kit também tem banco,
      poste, caixão, vela/lampião, cerca de ferro, cripta, muros, urnas e pinheiros, ainda não usados. NÃO tem árvore seca sem
      folhas (só pinheiro e toco): essa fica para o Meshy. As 36 lápides antigas da cena (parte central) também viraram
      modelos (`_trocar_tumulos_antigos`, mesma posição/giro/colisão).
- [ ] Revisar o visual geral (cor, névoa, brilho) em tela e propor 3 ajustes pequenos antes de aplicar.
      PROPOSTAS (não aplicadas, o Mateus escolhe):
      [x] 1. Cemitério aberto fica quase preto sem lanterna no Baixo: subir um pouco a energia da lua (0,8 -> 1,0) ou o
         ambiente, só no exterior.
         FEITO: lua 0,8 -> 1,05 (visual_polish.gd). Brilho médio sem lanterna subiu ~15-25% no cemitério nos 3 presets.
         Sem sombra (Baixo) a lua atravessava o telhado da capela: agora as peças da capela ficam na camada 3 e recebem
         uma "LuaCapela" própria com a energia antiga (0,8, sem sombra), então a capela por dentro ficou idêntica
         (brilho medido igual antes/depois). Subsolo não recebe lua (camada 2), não mudou.
      [x] 2. Ruínas (z -84 a -68) quase sem luz nenhuma: um poste a mais na entrada delas, ou uma luz fraca sem sombra.
         FEITO: poste igual aos do cemitério em (-3, 0, -65,6), ao lado do vão da parede norte (mapa_expansao._postes_novos).
         Brilho nas ruínas subiu ~30-50%. FPS no Baixo igual (cemitério 154->156, ruínas 280->276; ruído de medida).
      [x] 3. A névoa da estrada é azulada e o cemitério é roxo/azul: deixar a névoa um pouco mais cinza-esverdeada para
         combinar com o musgo e separar do céu.
         FEITO: névoa do ambiente (0.07,0.09,0.13) -> (0.085,0.095,0.085), névoa volumétrica do Alto e neblina baixa da
         entrada também cinza-esverdeadas. Mesmo brilho (medido nos 3 presets: diferença de 0,1-0,3 em 255).

## Subsolo (prioridade): conferir se está tudo visível e legível
O subsolo deve ter: 4 retratos na parede oeste (x 12 a 19, z -27), 2 alavancas na parede leste, a caixa de ferro com 6 discos
(z -21.15), o pentagrama no centro (15,-3,-24), o diário e 4 bilhetes. O Mateus só viu o pentagrama: ver em tela se está
escuro demais (só 2 luzes fracas) ou se algo está escondido/dentro do armário. Tirar prints de cada parede, melhorar luz sem pesar
(poucas luzes, sem sombra) e dar um jeito de os objetos aparecerem sem estragar o clima.
[x] Feito: prints das 4 paredes com e sem lanterna. Tudo estava lá (retratos na parede norte, caixa na sul, alavancas e armário na leste),
mas escuro demais. Agora há 3 lampiões pendurados no teto (centro forte, retratos e alavancas fracos, sem sombra) e as alavancas
ganharam placa maior e mais clara. Os pertences e o diário só aparecem depois de resolver os puzzles (normal).

## Subsolo novo (4 salas): ver em tela e dar clima [x]
Salão (retratos), sala sul (caixa de ferro), sala leste (alavancas) e sala do pentagrama. Tirar prints de cada uma, ajustar luz
(1 luz fraca por sala, sem sombra), cor das paredes e props simples (caixotes, velas). Conferir se dá para achar cada passagem
(salão -> leste em z -25..-23; salão -> sul em x 14..16; leste -> pentagrama em x 24..26).
[x] Feito: prints das 4 salas e das 3 passagens (dá pra achar todas: vão iluminado pelo lampião da sala seguinte).
Cada sala tem tom de parede próprio (salão neutro, sul esverdeado/úmido, leste ferrugem, pentagrama avermelhado), piso de pedra,
caixotes nos cantos (longe dos bilhetes e passagens) e 7 velas sem luz em volta do pentagrama. Lampiões um pouco mais fortes.
A lua vazava pelas juntas (faixas azuis no alto das paredes): o subsolo agora fica na camada visual 2 e a lua não ilumina essa camada.

## Lista de materiais CC0 escolhida (o Claude do navegador não consegue baixar; o Claude Code baixa no PC)
Texturas (Poly Haven, CC0, pegar 1K e reduzir para 256-512 px com filtro "nearest" para ficar PS1; usar só difuso, e normal se não pesar):
- Chão de terra: `dirt_floor`, `forest_ground_04`, `brown_mud_leaves_01`, `leaves_forest_ground` (https://polyhaven.com/a/<id>)
- Parede/capela/pedra: `rustic_stone_wall`, `stone_wall_02`, `rocks_ground_02` (pedra do chão)
- Madeira (bancos, portas): `weathered_brown_planks`
- Ferro/grade: procurar "rust" ou "metal" no ambientCG ou Poly Haven (CC0). Conferir a licença na página de cada um.
Modelos: Kenney "Graveyard Kit" (CC0, 80 modelos, https://kenney-assets.itch.io/graveyard-kit): conferir se tem lápide, cruz,
cerca, caixão, vela, árvore morta. Formato: ver se vem GLB/OBJ (Godot importa GLB direto). O que não tiver, listar para eu gerar no Meshy.
Registrar tudo em `assets/LICENCAS.md` (nome, fonte, licença). Meshy grátis exige crédito: se usar, colocar "Modelos gerados com Meshy" na tela de créditos.

## Depois das tarefas acima: build para testar com um amigo (outro estado)
- [x] Exportar o jogo para Windows (Projeto -> Exportar -> Windows Desktop; instalar os modelos de exportação do Godot 4.7.2 se faltar).
      Gerar `.exe` + `.pck` (ou "embed pck") e um `.zip` com o nome `dedetizadora-teste.zip` FORA do repositório (não commitar o zip).
      Se der erro de exportação, anotar a mensagem e resolver. Testar abrindo o .exe do zip.
      FEITO: modelos 4.7.2 instalados (só os de Windows x86_64). `export_presets.cfg` no repo. Zip em
      `Documentos/jogo/build_teste/dedetizadora-teste.zip` (46 MB: .exe com pck embutido, LEIA-ME.txt, LICENCA_GODOT.txt).
      Sem erro de exportação. Descompactei e abri o .exe do zip: carrega o mapa e fecha limpo (log sem erros).
      Comando: `Godot --headless --path . --export-release "Windows Desktop" ../build_teste/dedetizadora-teste/DedetizadoraDoAlem.exe`
- [x] Menu: desabilitar os botões Criar sala/Entrar enquanto está conectando (evita clique duplo) e mostrar o erro se falhar.
      (já estava feito em `menu.set_status`; conferido no print com "Conectando a 127.0.0.1...")
- [x] Ler `docs/TESTE_COM_AMIGO.md` e conferir se os passos batem com o que o jogo faz (porta UDP 7777, IP no campo de entrar).
      FEITO: os nomes dos botões estavam velhos ("Criar sala"); agora JOGAR > COMEÇAR e CONFIGURAÇÕES > ENTRAR POR IP. Porta 7777 confere.
      Acrescentado o passo do zip e o aviso do SmartScreen.
- [x] Rodar duas instâncias locais (host + cliente) e confirmar que o cliente consegue entrar, ver o padre e abrir a grade do subsolo.
      FEITO com `tests/mp_host.gd` + `tests/mp_client.gd` (headless): cliente entra, vê o padre, leitor trava/destrava, é carregado
      e solto, grade aberta pelo host. Tudo OK. Com o .exe (2 janelas, clicando) não testei: precisa de alguém clicando.

## PRIORIDADE: TUDO com textura e detalhe (pedido do Mateus: "literalmente tudo")
Hoje ha muita coisa so de caixa/cor lisa. Fazer uma auditoria e resolver, sala por sala, com texturas CC0 (Poly Haven,
ambientCG) e modelos CC0 (Kenney, Quaternius, Poly Haven; Meshy gratis so no que faltar, com credito).
1. [x] Auditoria: listar tudo que usa `_mat_cor(...)` (cor lisa) ou nao tem textura, em `mapa_expansao.gd`, `puzzles_mundo.gd`,
   `cela_mundo.gd`, `*.tscn`. Tirar print de cada area (cemiterio, capela, subsolo 4 salas, cela, portao, casas) e anotar o que esta "pelado".
   FEITO (dez/2026): sobraram 19 usos de `_mat_cor` e todos sao de proposito: chamas e brilho de vela (emissivo),
   cera, miolo de livro, pano do confessionario, olho de caveira, fundo escuro de janela e a mancha do chao da cela.
   Cenas: os materiais lisos de `cemiterio.tscn` sao trocados em tempo de jogo (visual_polish/exterior_detalhes).
   Ainda lisos (pequenos): a van da abertura, o detector na mao e o corpo do padre (capsula escura, so aparece de noite).
2. [x] CAPELA (hoje e so caixa de madeira e reboco): cruz grande e bonita atras do altar (modelo, nao 2 caixas), pano/toalha no altar,
   candelabros, pulpito, confessionario, arcos e colunas de pedra, piso de ladrilho/pedra gasta em vez de tabua lisa, vitrais com desenho
   (cruz/santos em cores escuras), rosacea com textura, bancos com textura de madeira velha e detalhe, quadros/crucifixos nas paredes,
   teias, rachaduras (decal), sujeira no chao, biblias/livros, agua benta. Reboco com textura de parede descascada.
   FEITO (prints antes/depois): piso de lajes (monastery_stone_floor), lambri de madeira até 1,2 m + reboco descascado
   por dentro, 8 vitrais com desenho (santo/cruz/cálice/pomba), rosácea com textura, cruz grande (Kenney), toalha no altar
   + cálice, 4 candelabros de pé, púlpito e confessionário (com colisão), meias-colunas com capitel, arcos sobre os vitrais e
   friso, 10 quadros da Via-Sacra, 2 crucifixos, 2 pias de água benta, livros nos bancos, teias, rachaduras e manchas (decal).
   Código: `scripts/capela_detalhes.gd` + `_revestir`/`_mat_vidro`/`_tex_capela` em mapa_expansao. Bancos com entalhe FEITO:
   orelhas redondas, almofada com cruz nas laterais, corrimão, frisos e genuflexório (`_malha_entalhe_banco`, 1 malha por tamanho).
3. [x] SUBSOLO: cada sala com piso e parede de textura propria, mais props (caixotes, barris, correntes, ossos, velas, teias, manchas).
   FEITO (prints antes/depois): salão = blocos de pedra + paralelepípedo; sul = pedra com musgo + calçamento úmido;
   leste = tijolo + piso de tijolo; pentagrama = tijolo vermelho + ladrilho sujo (Poly Haven, CC0). Forro de tábuas com vigas
   em y -1,05 (a laje do chão de cima desce até -1,03: o que ficar acima disso não aparece). Barris (com colisão), correntes
   penduradas e grilhões (1 malha só), ossos e caveiras (1 malha), velas Kenney nos caixotes, teias, manchas de sangue/umidade
   e rachaduras (decal). Código: `scripts/subsolo_detalhes.gd`; texturas em `Texturas.ARQUIVO` (chaves `sub_*`, `teto_madeira`).
4. [x] EXTERIOR: cerca, portao, postes, casas, arvores, chao com variacao (terra, grama seca, folhas, lama), cruzes e estatuas.
   FEITO (prints antes/depois): casa do coveiro (reboco de pedra + telha), galpao (tabua + ardosia) e cripta (pedra +
   ardosia, colunas, frontao e cruz) com telhado de duas aguas, janelas tapadas, batentes, chamine. Portao de grade com
   lancas + arco de ferro com cruz, pilares com capa e lanterna. Muro com capa e pilares a cada ~8 m. Postes com pe, aneis
   e gaiola (liso entre y 1,1 e 1,6, onde vao os bilhetes). Floresta da entrada: o material se perdia no SurfaceTool
   (arvores saiam brancas/azuis); agora casca e folhas com textura. Arvores secas com casca, ruinas com madeira queimada.
   10 monumentos com colisao (obelisco, coluna quebrada, urna, cruz em coluna, altar), 40 pedras/tocos/entulho, 90 manchas
   de chao (folhas secas, lama, grama morta; decal). Codigo: `scripts/exterior_detalhes.gd`, `lamp_post.gd._enfeitar`,
   `abertura.gd._duas_superficies`. Falta: estatua de anjo/santo de verdade (o kit do Kenney nao tem).
5. [x] ITENS e PUZZLES: todo item pegavel e todo objeto interativo com modelo/textura (chave, pe de cabra, retratos, alavancas, caixa de ferro, diario).
   FEITO (prints antes/depois): itens deixaram de ser cubos. `scripts/item_modelos.gd` monta o modelo pelo id (chaves com
   etiqueta colorida, pe de cabra, revolver, caixinha de balas, seringa, livro, lampiao quebrado, alianca na caixinha,
   chapeu, medalhao, relogio de bolso, boneca de pano). `item_pickup.gd` esconde o cubo, gira o modelo pela posicao e
   assenta no chao (so visual). Como o visual vem do id, soltar o item (G) nao deixa mais cinza. Puzzles: castical de
   latao nas velas, lancas e cadeado nas grades, sarcofago de pedra com cruz, rebites/tampo/dobradicas no cofre e na
   caixa de ferro, discos redondos, moldura com filete dourado nos retratos, alavancas com placa e cabo de madeira,
   armarios de madeira com almofadas, diario com paginas, fecho e cruz invertida.
   PARA O CLAUDE DO NAVEGADOR: o item na mao (`player.gd`, `_setup_held_item`) ainda e o bloco colorido. Da para usar
   `preload("res://scripts/item_modelos.gd").construir(id)` no held_pivot (escala ~1.5, girar para ficar de pe).
6. [x] Normal map/roughness onde der, mas sem pesar: o jogo tem que rodar em PC fraco (texturas ate 1K, ver preset Baixo).
   FEITO: 23 normal maps de 256 px gerados do proprio difuso (Sobel, borda que repete) em `assets/texturas/normal/`.
   `Texturas.aplicar` liga sozinho quando o arquivo existe, so no Medio/Alto (no Baixo fica desligado);
   `Configuracoes.aplicar` chama `Texturas.atualizar_qualidade()` para ligar/desligar na hora. Roughness: mantido valor
   fixo por material (mapa de roughness nao compensou no visual PS1).
7. [x] Atualizar `assets/LICENCAS.md` com cada fonte nova. Rodar `escadaria`, `subsolo_salas`, `navegacao` depois.
   FEITO a cada area (capela, subsolo, exterior, itens, normal map): LICENCAS em dia e os 3 testes passando.

AVISO CAPELA: o padre começa SENTADO na cadeira atras do altar (cadeira em x 0, z -45, `padre_assento.gd`; ele fica na posicao (0, 0, -44)).
Ao mexer no altar, colunas, puplito e cruz, NAO tirar nem mover a cadeira, nem colocar nada em cima dela ou na frente dela
(o jogador precisa ve-lo sentado). Depois de mexer, rodar `tests/padre_olha.gd` e conferir em print que ele continua la.

### [x] Extra (pedido do Mateus): textura tambem POR FORA e entrada do cemiterio
- Fora conta tanto quanto dentro: portao (ferro enferrujado, correntes, cadeado, pilares de pedra com limo), cerca/muro, postes,
  casas, chao, caminhos, lapides, cruzes, arvores, placas. Nada de caixa lisa.
- ENTRADA (arvores ao redor do portao): hoje tem arvores "quebradas" e nada bonito. Refazer com arvores mortas de modelo
  (Kenney/Quaternius/Poly Haven ou Meshy: prompt "low poly dead tree, bare twisted branches, no leaves, dark gray-brown bark,
  horror graveyard, PS1 style, under 800 triangles"), neblina baixa, corvos, tochas/lampioes fracos, caminho de terra e pedra,
  arco de ferro com nome do cemiterio, estatuas. Os OLHOS do padre e das criaturas (brilho, forma) tambem precisam ficar bonitos
  e assustadores (emissivo, sem caixa).
  FEITO (prints antes/depois): `scripts/entrada_detalhes.gd` (criado pelo abertura.gd): 14 arvores mortas de galho torto
  feitas por codigo (~400 triangulos, casca com textura, 6 com colisao dentro da estrada), neblina baixa (12 placas com shader
  de ruido que se move, somem perto da camera e na borda com o chao), 9 corvos pousados (arco, pilar, muro, galhos; viram a
  cabeca de repente) e 4 voando em circulo, nome "CEMITERIO SAO LAZARO" em letras de ferro no arco, 2 anjos de pedra
  chorando (com colisao) dos lados do portao e lajes gastas no fim da estrada. Tochas/lampioes novos NAO (regra do Mateus):
  so os lampioes que ja estavam nos pilares. Olhos: `scripts/olhos.gd` (amendoa emissiva + pupila em fenda + halo aditivo);
  usado no padre (`olhos_padre.gd` no no Eyes do ghost.tscn, sem mexer no ghost.gd) e nos olhos da floresta (abertura.gd).
  Sentado, o padre fica de cabeca baixa e os olhos quase nao aparecem (a pose e do ghost.gd).
- [x] SONS: o jogo gera sons por codigo (`scripts/sound_bank.gd`). Trocar por arquivos reais CC0 (freesound com licenca CC0, ou
  Kenney/OpenGameArt): colocar em `res://audio/` com os nomes `rangido.ogg` (portao abrindo), `pancada.ogg` (portao fechando),
  `grito_1.ogg`, `grito_2.ogg` (padre gritando), `sussurro_1..N.ogg` (voz sussurrada), `passos.ogg`, `vento.ogg`, `folhagem.ogg`.
  O SoundBank usa o arquivo se existir. Citar a fonte em `assets/LICENCAS.md`. Ajustar volume no jogo.
  FEITO: 13 arquivos em `audio/` (rangido, pancada, passos, folhagem, vento em loop de 22 s, grito_1, grito_2, sussurro_1..5
  e um gemido extra), montados de sons CC0 (Kenney RPG Audio + OpenGameArt; fontes em assets/LICENCAS.md). Volume: pico
  normalizado por tipo (grito 0,95, vento 0,7, passos 0,6, folhagem 0,5). PENDENTE: nao deu para OUVIR aqui; o Mateus
  precisa escutar no jogo e dizer se algum esta alto/baixo/feio. Corvo nao tem som (nenhum CC0 bom achado).

## [x] Preparar a Steam sem pagar nada (so deixar pronto)
- Pasta `loja_steam/` com: rascunho da descricao (EN e PT), lista de tags, 5+ screenshots em 1920x1080 (tirar do jogo), capsulas
  (artes sem texto alem do nome) e roteiro do trailer. Ver `docs/STEAM_REQUISITOS.md`.
- Preset de exportacao Windows em modo Release (nao debug) e testar instalacao limpa.
- Tela de creditos (CC0, Meshy se usar, Godot) acessivel pelo menu.
FEITO: `loja_steam/` com README (tabela de tamanhos), descricao_pt.md e descricao_en.md (curta + longa, sem entregar o
monstro), tags.md (20 tags, generos, classificacao, declaracao de IA), roteiro_trailer.md (72 s, cena por cena), 7
screenshots 1920x1080 (renderizados do jogo no Alto) e 9 capsulas nos tamanhos da Steam (header, pequena, principal,
vertical, biblioteca 600x900, hero 3840x1240 sem texto, logo transparente, fundo da pagina). Preset de exportacao
`export_presets.cfg` (Windows Desktop, Release, pck embutido, sem console; tests/docs/loja_steam ficam fora). Modelos de
exportacao 4.7.2 instalados no PC. Tela CREDITOS no menu (Godot/MIT, Poly Haven, Kenney, autores dos sons).
PENDENTE: gravar o trailer; "instalacao limpa pela Steam" so da para testar com conta Steamworks; o .exe nao tem icone
proprio (precisa do rcedit configurado no Godot: Editor > Configuracoes > Exportar > Windows > rcedit).

## [x] Menu novo (intro + menu principal + dificuldade + configurações): ver em tela
O Claude do navegador montou tudo por código em `ui/menu.gd` (sem ver na tela). Abrir o jogo, tirar prints de cada tela
(intro, principal, dificuldade, configurações) e ajustar: tamanho de fonte, espaçamento, cores, brilho do texto, fundo (pode
ter um fundo 3D leve ou imagem escura atrás), som da intro. Conferir resoluções 1280x720 e 1920x1080 e tela cheia.
Testar o preset Baixo/Médio/Alto no PC (FPS) e ver se "Resolução do 3D" realmente melhora o desempenho. FEITO: ver números no item de FPS lá em cima (resolução 0.8 -> 0.6 dá +25-40%).
`tests/menu_ui.gd` deve continuar passando. Não colocar campo de nome nem a palavra "padre" no menu.
FEITO (prints 1280x720 e 1920x1080 de intro, principal, dificuldade, configurações, conectando e créditos): intro e dificuldade
estavam boas. Configurações saíam da tela em 720p (o VOLTAR E SALVAR sumia): agora rolam, com fonte 18, coluna de texto mais
larga (nada quebra linha) e seções com fio vermelho. As caixas de marcar desmarcadas eram invisíveis (cinza no preto): ícone
próprio (quadrado claro; marcado = vermelho). Lista de qualidade e campo de IP com a mesma fonte. Fundo: lua vermelha, neblina
baixa e silhueta de morro com lápides, cruzes e árvore seca do lado direito (tudo no shader, sem custo). Botão CRÉDITOS novo.
Os botões já ficam desabilitados enquanto conecta. O texto "Jogando como" NÃO entra (o tests/menu_ui.gd proíbe).
PENDENTE: tela cheia não deu para testar aqui sem tela (o checkbox chama Config.aplicar); o rótulo "build B-0221" no canto vem
do historia.gd (não mexi).

## Feito pelo Claude do navegador (06/12/2026)
- Menu de pausa (Esc): `ui/pausa.gd` (volume, resolução 3D, tela cheia, vsync, voltar ao menu, sair). O jogo não pausa (online).
- Host caindo: o cliente recarrega a cena e volta ao menu com aviso.
- Itens soltos mantêm a cor (inventário -> chão); cores padrão de chave_cela e pe_de_cabra.
- Padre: som do susto em cache (sem engasgo), recálculo de caminho a cada 0,2 s, cena da cela segura se o jogador sair.
- `tests/padre_alcanca.gd`: os 2 casos que "falhavam" eram do teste (cena de carregar da captura anterior ainda rodando). Agora 5/5.
- Steam: `docs/STEAM_INTEGRACAO.md` (passo a passo, não testado).

## Para o Claude (navegador) fazer depois
- `tests/padre_alcanca.gd`: `capela_vao_leste_fundo` e `canto_oeste_altar` dão NAO PEGOU (padre fica em Busca longe, 35-57 m).
  Já falhava antes da troca dos túmulos (conferido em 05/12/2026, mesmo resultado com e sem a mudança).
- Validar distância por id no `pedir` (alavancas, retratos, diário).
- (feito) Padre desce a escada a pé; remover código de corda sem uso.
- (feito) Estado do portão para quem entra tarde. Falta: host caindo.
- Cor do item ao soltar (chave_cela, pe_de_cabra).

## Regras
- Mudou muito um arquivo? Avisar no commit. Não mexer em `historia.gd`/`ghost.gd`/`player.gd` sem necessidade (o Claude do navegador cuida de lógica).
- Apagar `.godot` depois de puxar mudanças grandes.

## RESUMO PARA O MATEUS CONFERIR (rodada de dez/2026, Claude Code no PC)
Feito e enviado: entrada do cemitério (árvores mortas, neblina, corvos, nome no arco, anjos, lajes), olhos do padre e
das criaturas, bancos com entalhe, auditoria de textura, sons reais CC0, menu (configurações com rolagem, caixas
visíveis, fundo, CRÉDITOS), FPS nos 3 presets, sombra da lua mais leve, loja_steam/ completa, preset de exportação,
zip de teste (Documentos/jogo/build_teste/dedetizadora-teste.zip).
Ficou pendente (precisa de gente):
- OUVIR os sons novos e dizer se algum está alto/baixo/feio (não dá para ouvir daqui). Corvo sem som.
- Andar pelo cemitério para ver "estalo" no fade dos postes e se as ruínas ficaram naturais.
- Testar tela cheia no menu e jogar com o amigo usando o zip.
- Gravar o trailer (roteiro em loja_steam/roteiro_trailer.md).
- Ícone do .exe (configurar rcedit no Godot) e assinatura digital (opcional; sem ela o Windows mostra aviso).
- [x] As 3 propostas de visual geral acima foram aplicadas.
- Para o Claude do navegador: item na mão (player.gd) ainda é bloco colorido; padre sentado fica de cabeça baixa
  (os olhos novos só aparecem bem com ele em pé).

## Rodada de 06/12/2026 (Claude Code no PC): pausa, host caindo, itens, texturas, corvo, ícone
- [x] Menu de pausa em tela: prints em 1280x720 e 1920x1080. Refeito no estilo do menu inicial: coluna à esquerda,
  título vermelho, CONTINUAR/VOLTAR AO MENU/SAIR em cima (CONTINUAR já com foco), seções SOM e IMAGEM com fio vermelho,
  caixas de marcar visíveis, fundo escuro com borda cor de sangue, rola se a janela for baixa. Volume muda na hora
  (-1,9 -> -10,5 dB no teste), mouse volta a ser capturado ao continuar. tests/pausa.gd 6/6.
- [x] Voltar ao menu e anfitrião caindo: testado com 2 instâncias (tests/mp_host_cai.gd + tests/mp_cliente_host_cai.gd):
  o cliente volta ao menu sem intro, com "O anfitrião saiu da partida", sem jogadores velhos. "Voltar ao menu" na pausa
  e uma segunda partida funcionam (tests/pausa_voltar_menu.gd). CORRIGIDO: ao voltar, o peer virava null e o log enchia
  de "No multiplayer peer is assigned" (78 erros, de abertura.gd e portao.gd); agora vira OfflineMultiplayerPeer
  (pausa.gd e network_manager.gd). Log limpo.
- [x] Cor do item na mão e no inventário: novo scripts/item_na_mao.gd (nó ItemNaMao em scenes/player.tscn; player.gd
  intocado). Na mão aparece o mesmo modelo do chão (ItemModelos) no lugar do bloco colorido; cada slot ganha um
  quadradinho com a cor do item. Chave da cela com etiqueta laranja; pé de cabra agora é aço cinza metálico (com uma
  fita vermelha no cabo), também no chão. Cor do sorteio do pé de cabra em network_manager.gd trocada para cinza.
- [x] Texturas que estavam lisas (todas Poly Haven, CC0, até 512 px, fontes em assets/LICENCAS.md): van da abertura
  com tinta metálica gasta (rusty_painted_metal, tingida de azul; faixa amarela também), carcaça do detector com placa
  de metal (metal_plate_02), batina do padre com lã grossa (poly_wool_herringbone) via scripts/padre_textura.gd
  (nó PadreTextura no ghost.tscn; ghost.gd intocado, cadeira e posição do padre iguais).
- [x] Sons: grasnado de corvo montado do zero (audio/corvo_1..3.ogg, síntese própria, sem licença de terceiros);
  os corvos pousados da entrada grasnam a cada 9-22 s (entrada_detalhes.gd, -5 dB, some depois de ~55 m).
  Volumes medidos no Master do Godot com os parâmetros do jogo: o grito da perseguição batia -0,5 dB de pico (quase
  estourando) e o sussurro das falas do padre saía mais alto que o portão. Ajuste: grito_*.ogg -3 dB, sussurro_*.ogg
  -5 dB (sussurro ambiente da abertura e da árvore viva subiu 5 dB para ficar igual). Agora: portão -16, sussurro da
  fala -15, grito da perseguição -7 (pico -2,7), corvo a 10 m -18,5, vento -22 dB (média). tests/padre_voz.gd 4/4
  (fala perto com legenda + sussurro, calado longe, nome do jogador na frase).
- [x] Ícone do .exe: olho vermelho com pupila em fenda (o mesmo do padre) desenhado por script, `icone.ico`
  (16 a 256 px) e `icone.png` (ícone do projeto e da janela: `config/icon` e `config/windows_native_icon`).
  rcedit v2.0.0 (GitHub da Electron) em `Documentos/jogo/ferramentas/`, configurado nas Configurações do Editor;
  preset com `modify_resources=true`, ícone e copyright. Conferido: o .exe mostra o olho, nome/empresa/versão
  certos e abre normal. Zip de teste gerado de novo: `build_teste/dedetizadora-teste.zip` (44 MB, fora do repo).
  Passo a passo em docs/TESTE_COM_AMIGO.md.

### Pendente desta rodada (para conferir com tela/ouvido)
- Ouvir o corvo no jogo: o grasnado foi sintetizado e conferido só por espectrograma; se soar artificial, trocar
  por uma gravação CC0 (ex.: Freesound com filtro CC0, que pede login para baixar).
- Volumes foram medidos no Master com distâncias típicas, não numa partida inteira; vale uma rodada de ouvido
  (principalmente o sussurro junto com a voz TTS do padre).
- A textura da batina do padre é sutil (batina quase preta, de propósito); no jogo escuro quase não aparece.
- O pé de cabra mudou para aço cinza com fita vermelha no cabo também no chão (antes era pintado de vermelho).
- O rcedit não é assinado (é o oficial da Electron). O .exe continua sem assinatura digital: o aviso do SmartScreen
  continua até ter certificado (ver docs/STEAM_REQUISITOS.md).
- [x] Versão no canto do menu, pequena e apagada: "v0.1 - <hash curto>". O plugin addons/versao_export grava
  res://versao.txt dentro do pacote na hora de exportar (o jogo não chama o git); scripts/versao.gd lê. Pelo editor
  aparece "v0.1 - dev". Versão do projeto em application/config/version. Zip com a versão no nome.

## Rodada de 06/12/2026 (Claude Code no PC): som de UI, van, árvores da entrada, olhos
Regra desta rodada: a melhor opção fica aplicada, as outras ficam anotadas aqui para o Mateus escolher. Nada é definitivo
antes da aprovação.
- [x] Som em todas as interfaces: `scripts/som_ui.gd` (central). O menu inicial (principal, dificuldade, configurações,
  créditos) e a pausa chamam `SomUI.botao/slider/caixa/opcoes`. Passar o mouse ou o teclado = tic seco e baixo; apertar =
  clique grave; voltar = som mais suave; slider = tique curto a cada passo (no máximo 1 a cada 70 ms, um pouco mais agudo
  quanto maior o valor; o do volume já toca no volume novo); caixa: marcar e desmarcar com sons diferentes; lista de
  qualidade com clique; abrir e fechar a pausa com som próprio. Toca no barramento Master (Volume geral). Ao trocar de
  tela e ao aplicar um preset, os tics ficam mudos por 0,1-0,15 s (sem chuva de sons). Teste: tests/som_ui.gd (24/24).
  ALTERNATIVAS (trocar com um valor só, `KIT` em scripts/som_ui.gd):
    - "a" (APLICADO): madeira e ferro, do RPG Audio do Kenney (CC0): porta pesada + trinco no clique, livro na pausa.
    - "b": tudo sintetizado, mais grave e sombrio (pancada de 70 Hz, sino, drone na pausa). Um pouco mais alto no clique.
  Volumes (pico na saída): tic -20 dB, tique do slider -19, clique -8, voltar -14, pausa -8. Legendas: não pus som (a
  legenda é do historia.gd); se quiser, um som de papel baixinho ao aparecer o bilhete/legenda.
- [x] Van da abertura refeita por código (`scripts/van.gd`, nó VanDetalhes na Van do abertura.tscn; colisão igual):
  perfil de van (capô curto, para-brisa inclinado, teto com rack), lataria com tinta gasta azul-petróleo + manchas de
  ferrugem (Poly Haven rust_coarse_01, CC0) + barro subindo das rodas (cor dos vértices), vidros escuros, pneus com banda
  e calota, faróis fracos (só brilho, sem luz de verdade), lanternas, grade cromada, para-choques, retrovisores, frisos e
  maçanetas, placa Mercosul "DDA6E66", letreiro "DEDETIZADORA DO ALÉM" com logo de barata riscada e telefone 0800 666.
  ALTERNATIVAS:
    - APLICADA: a van por código acima (combina com o resto, que também é por código; ~45 peças, sem luz extra).
    - Kenney Car Kit (CC0, tem "van" e "delivery"): não consegui baixar sozinho (o site pede sessão no navegador). Se
      quiser comparar, baixe em kenney.nl/assets/car-kit e ponha o zip na pasta do jogo: eu escureço a textura (como o
      Graveyard Kit) e mostro lado a lado. É mais "brinquedo" (cartunesco) que a atual.
    - Variação de cor: van branca encardida (mais "empresa de dedetização"), trocando COR_LATARIA em van.gd.
- [x] Árvores da entrada organizadas (`scripts/entrada_detalhes.gd` e `scripts/abertura.gd`): todas em pé (pinheiros e
  árvores tortas com no máximo 2-3 graus, antes 14-18), inteiras, sem tronco atravessando outro (menor distância 2,56 m).
  10 árvores mortas em duas fileiras à beira da estrada (x = ±6,2, alternadas entre os lados, galhos mais curtos); a
  floresta atrás em 4 fileiras por lado (x 8,8 / 11,6 / 14,4 / 17,2) com um pouco de irregularidade (±0,15 m de lado,
  ±0,2 m na frente, passo de 1,95 a 2,45 m). Nenhuma na estrada, no portão ou no muro; nada atravessa o navmesh
  (navegacao 11/11). Bilhetes passaram para as árvores mortas novas, e os corvos continuam pousando nas pontas dos galhos.
  Teste: tests/arvores_entrada.gd (6/6; roda COM janela, porque o MultiMesh não guarda posição no modo headless).
  ALTERNATIVAS (não aplicadas):
    - Espaçamento mais irregular (fileiras "comidas", buracos de 4-6 m): parece mais natural, menos plantação.
    - Só árvores mortas na beira e floresta mais longe (x > 12): mais aberto e mais sombrio.
    - Floresta mais densa (`forest_density` 0,4 -> 0,55): fecha mais, custa um pouco de FPS.
- [x] Olhos do padre e das criaturas da floresta com estilos trocáveis (`ESTILO` em `scripts/olhos.gd`, um valor só).
  Vale para o padre em pé e sentado (nó Eyes, `olhos_padre.gd`), para os pontinhos dentro das órbitas da forma de bicho
  (o `olhos_padre.gd` troca depois que o ghost.gd monta o bicho; ghost.gd intocado) e para os pares da floresta (abertura.gd).
  Tudo sem luz de verdade (peças acesas + halo), FPS no Baixo igual à base. Teste: tests/olhos_estilos.gd (8/8).
  Prints no escuro (sem lanterna), de perto e de longe, nos 5 estilos.
  ESTILOS (para trocar, mude `ESTILO`):
    - "vazio" (APLICADO, APROVADO pelo Mateus em 06/12/2026): buraco preto com a borda acesa em vermelho. De perto parece um olho oco; de longe vira um
      risco vermelho fraco. O mais "errado" dos cinco.
    - "palido": dois pontinhos brancos e pálidos que piscam devagar (juntos, a cada ~4 s). Muito bom na floresta
      (parece alguém parado olhando), mas no padre perde o vermelho que o jogador já associa a ele.
    - "frio": pontos de luz azulados, fracos e sem forma. Discreto; de longe quase some.
    - "coruja": olhos grandes e redondos (laranja-avermelhado, pupila redonda e reflexo). O mais visível de longe,
      mas fica mais "bicho" que "demônio".
    - "fenda": o antigo (amêndoa acesa com pupila em fenda).

## Rodada de 06/12/2026 (Claude Code no PC, 2a): olhos do padre, olhos espiando, padre em 2 formas, skins
- [x] A. Olhos do padre refeitos (`scripts/olhos_padre.gd` + `Olhos.humano/brasa` em `scripts/olhos.gd`; ghost.gd intocado):
  - Padre sentado/em pé/andando: olho de gente, sem brilho, sem halo, sem emissivo: branco meio amarelado, íris escura,
    pupila pequena, olheira escura em volta e pálpebra de cima pesada (mesma pele do rosto). Olhos metade afundados no
    rosto e mais juntos (o ghost.tscn deixava em x = ±0,11, nas laterais da cabeça; agora ±0,062).
  - FormaBicho: órbita preta afundada com sombra em volta e uma brasa vermelha fosca no fundo (sem halo).
    `BRILHO_BICHO` em olhos_padre.gd: 0.35 (APLICADO, brilho bem fraco: ponto vermelho de perto no escuro) ou 0.0 (sem
    brilho nenhum: no escuro total o olho do bicho some; só aparece com lanterna/poste). Print comparando os dois.
  - Transição sem "pop" nos olhos: durante a cena de acordar o branco do olho vai ficando vermelho e a pupila dilata; quando
    vira bicho a brasa sai do preto e acende em 1,4 s (`TEMPO_ACENDER`). Prints da sequência t = 0,3 s a 6,5 s.
    O corpo em si ainda troca de forma de uma vez (isso é do ghost.gd).
  - Olhos da floresta: continuam no estilo "vazio" (aprovado); prints dos 3 pedidos (frio, vazio, pálido) para escolher.
    Trocar com `ESTILO` em scripts/olhos.gd ("frio", "vazio", "palido").

- [x] B. Olhos espiando atrás das árvores (`scripts/olhos_espiando.gd`, criado pelo exterior_detalhes.gd): 8 pares na beira do
  tronco das árvores secas do fundo do cemitério (só as que ficam a mais de 25 m da pista, eixo x = 0), a ~1,6 m, virados
  para a pista, cabeça deitada como quem espia pela beira da árvore. Jogador a menos de 12 m ou olhando de frente (< 12 graus):
  piscam duas vezes e apagam devagar, sem som; depois de 6-10 s reaparecem em outra árvore. A cada 9-20 s um par troca de
  árvore, sempre fora da vista da câmera. Só visual e local (cada PC sorteia os seus). Sem luz: olhos de scripts/olhos.gd no
  estilo escolhido (hoje "vazio"). De longe o par cresce até 4x (senão vira menos de 1 pixel a 40 m); mais longe que 75 m some.
  A floresta da entrada não entra: as árvores de lá ficam no máximo a 17 m da estrada. Teste: tests/olhos_espiando.gd (8/8).
  ALTERNATIVAS: `PARES` (hoje 8), `ESCALA_MAX` 4 -> 2 (mais discreto, quase invisível de longe) ou 6 (bem visível);
  `DIST_PISTA` 25 -> 15 para pôr olhos também nas árvores da floresta da entrada; estilo "palido" (piscando sozinho) fica
  ótimo aqui se quiser olhos diferentes dos da estrada.

- [x] C. Padre em duas formas com textura (`scripts/padre_textura.gd`; ghost.gd intocado). Além da batina (lã), agora:
  pele do rosto/mãos (pálida, poros + veias arroxeadas), crânio do bicho (amarelado, veias vermelho-escuras), membros do
  bicho (antes eram de batina; agora pele acinzentada com veias escuras), boca do bicho (céu da boca, mandíbula e língua
  em carne escura) e dentes (amarelados, base suja). Busquei pele/carne no Poly Haven e no ambientCG: não existe (só couro).
  Usei os poros do couro `leather_red_02` (Poly Haven, CC0, Rob Tuytel; cinza, 512 px) e o resto pintado por código
  (NoiseTexture2D: veias celulares, manchas; nada de arquivo). Pele do rosto escurecida (com a lanterna a 1 m estourava).
  OPÇÕES (constantes no topo do padre_textura.gd), prints das duas no escuro e com lanterna, perto e longe:
    - APLICADA: `OPCAO_PELE` "couro" (poros + veias), `OPCAO_CARNE` "codigo" (manchas vermelho-escuras), `OPCAO_DENTE` "sujo".
    - Outra: pele "codigo" (manchas, sem poros), carne "couro" (couro tingido, mais lisa), dente "osso" (branco e seco).
  Transição sem "pop" no corpo: não dá sem mexer no ghost.gd (ele troca a forma de uma vez); os olhos já fazem a transição.
- [x] D. Skins dos jogadores (`scripts/corpo_jogador.gd`, nó `Corpo` no player.tscn; player.gd intocado). Modelo
  "character-keeper" do **Kenney Graveyard Kit** (CC0), 1141 triângulos (um pouco acima dos ~800; o kit não tem um menor
  com animação), peças rígidas já animadas (idle, walk, sprint, crouch). Virou dedetizador: macacão escuro, luva e bota de
  borracha, máscara de gás (placa, lentes, 2 filtros) feita por código. 5 variações de cor (cinza, oliva, marinho, caqui,
  laranja apagado): índice = hash do peer id (`variacao_de`, mesma conta em todo PC, sem rede nova pra cor).
  - O próprio jogador não vê o corpo (fica escondido; a cápsula só projeta sombra).
  - Animação pela velocidade (posição sincronizada): parado/andando/correndo. Agachar: animação pronta, mas o jogo não tem agachar.
  - Lanterna na mão direita (braço levanta quando a lanterna liga) e item na mão (modelo do ItemModelos). O item na mão
    precisou de 1 propriedade sincronizada (`item_mao`, um MultiplayerSynchronizer pequeno dentro do Corpo), porque o slot
    escolhido era só local.
  - Testado com 2 instâncias (host e cliente se vendo, prints dos dois lados) e 4 jogadores.
  - FPS no Baixo, 4 jogadores (antes, com cápsulas -> depois): estrada 92->95, portão 120->124, postes 135->130, largo
    118->122, capela 172->168, subsolo 182->187, pentagrama 194->180 (-7%), ruínas 237->251. Quase igual; o corpo não
    projeta sombra própria (custava muito), só a cápsula.
  OUTRAS OPÇÕES: outros personagens do mesmo kit (vampire, zombie, ghost; trocar MODELO), modelo feito por código (caixas,
  ~300 tri) ou plano B (mesmo boneco, só cor diferente: hoje já é isso + máscara).

## PROXIMA RODADA (depois da rodada de som de UI, van, arvores e olhos): olhos espiando, padre 2 formas, skins
5. OLHOS ESPIANDO ATRAS DAS ARVORES: olhos nas arvores do fundo (estrada e borda do cemiterio), olhando bem de lado, como se o corpo
   estivesse escondido atras do tronco. Altura de pessoa (~1,6 m), virados para o caminho, so em arvores a mais de 25 m da pista,
   uns 6 a 10 pares. Se o jogador chega perto (<12 m) ou olha de frente, somem devagar (piscam e apagam), sem barulho. De vez em
   quando mudam de arvore quando ninguem olha (Timer simples). Baratos: sem luz de verdade, no estilo de olho aprovado. Prints de
   longe e no escuro.
6. PADRE EM DUAS FORMAS: textura no padre em pe E na `FormaBicho` (depois que acorda). `padre_textura.gd` so pega a batina quase preta:
   dar textura a pele, rosto, maos, boca e membros do bicho (pele doente, veias, carne, dentes) sem mexer no `ghost.gd`.
   Prints das duas formas, de perto e de longe, no escuro e com lanterna. Transicao sem "pop" se der.
7. SKINS DOS JOGADORES: hoje todo jogador e a mesma capsula lisa. Cada jogador aparece para os outros com personagem de verdade, e o
   amigo ve o meu personagem e eu o dele. Modelo low poly CC0, ate ~800 triangulos, roupa escura de dedetizador (macacao, mascara,
   botas), 4+ variacoes de cor/roupa. O indice vem do id do peer (nome do no do player), com a MESMA funcao em todos os PCs
   (hash/modulo), sem rede nova. O proprio jogador NAO ve o proprio corpo. Animacao simples (parado, andando, correndo, agachado)
   ligada a velocidade, em um no novo no `player.tscn` (como o `item_na_mao.gd`), sem tocar no `player.gd`. Lanterna e item aparecem
   na mao do personagem dos outros. Testar com 2 instancias (host e cliente) e mostrar prints dos dois lados; rodar rede_itens e
   mp_host/mp_client. FPS no Baixo com 4 jogadores tem que continuar jogavel.
   ONDE BUSCAR (CC0, so baixar o que for CC0 e anotar em `assets/LICENCAS.md`): Kenney (kenney.nl: Blocky Characters, Animated
   Characters), Quaternius (quaternius.com: Ultimate Modular Men/Women, Animated Characters), Poly Haven e ambientCG para texturas de
   roupa/pele, OpenGameArt filtrando por CC0. Se nada servir, Meshy gratis (com credito) para o que faltar.
Regras: nao mexer em historia.gd, ghost.gd, player.gd. Texturas ate 1K. FPS no Baixo antes/depois. Um commit por item, push, marcar [x]
aqui e gerar o zip novo com a versao no nome no fim.

## RODADA 3 (feedback do Mateus apos ver tudo): olhos, monstro, voz e susto  [Claude Code]
9. [x] OLHOS NAS ARVORES, REFAZER: estao feios (parecem 2 olhos flutuando no nada). Mudar o LOCAL: so nas arvores bem no FUNDO do mapa,
   as mais LONGE do jogador em largura e em comprimento (bordas e fim do cemiterio/floresta, nunca perto da estrada). E dar CORPO:
   uma silhueta escura de cabeca e ombro saindo de tras do tronco (so um pedaco), com os olhos dentro dela, olhando de lado para
   o caminho. Se nao ficar bom, remover. Mostrar prints de longe, no escuro.
10. [x] MONSTRO NOVO (o atual nao agrada: aranha de pernas finas e olhos vermelhos no alto). Pesquisar referencias de monstros de
   horror (jogos, folclore, cinema) e propor 3 conceitos DIFERENTES de padre-criatura, bonitos e medonhos, que deem muito medo
   quando ele so OLHA para voce. Ideias para comecar: padre esticado com membros longos e rosto de pele rasgada/mascara de
   porcelana trincada; sem rosto com sorriso largo demais; rastejando com juntas ao contrario e batina queimada colada na pele;
   cabeca inclinada demais, pescoço longo. Mostrar print de cada um (de perto, de longe, no escuro, com lanterna), aplicar o melhor,
   deixar os outros prontos para trocar. Low poly PS1, barato; textura CC0 + pintura por codigo.
11. VOZ E GRITOS DO PADRE: a voz do sistema (TTS) foi DESLIGADA (soava artificial). Buscar sons CC0 de terror (freesound CC0,
   OpenGameArt, Kenney, Pixabay so se for CC0): gritos de captura (2 ou 3), sussurros, risada baixa, respiracao, rosnado, passos
   arrastados. Frases: mostrar a legenda e tocar o som na hora. As frases estao em `scripts/falas_padre.gd`.
   OPCAO DE VOZ FALADA: gerar as frases SEM o nome com um TTS neural offline de codigo aberto (Piper, vozes pt_BR faber e
   edresson; o repositorio de vozes diz MIT, mas CONFERIR a licenca de cada voz no model card antes de usar em jogo comercial),
   depois baixar o tom, por reverb e grave/ruido com ffmpeg para soar sobrenatural, e salvar em `audio/voz_padre/<id>.ogg`.
   ATENCAO: o PC e do trabalho do Mateus; so instalar ferramenta nova se ele autorizar (binario oficial do GitHub, nunca pip).
   Alternativa sem instalar nada: o Mateus ou um amigo gravam as frases e o Claude Code aplica efeito.
12. SUSTO DA CAPTURA (`scripts/susto.gd`, mas sem mexer em player.gd): hoje e feio e nao grita. Fazer um rosto medonho (pode ser
   desenhado por codigo ou textura CC0 de rosto de boneca/porcelana rachada + olhos), com zoom rapido, tremor de camera, vinheta,
   flash vermelho curto e o GRITO alto (som novo CC0, ver item 11). Duracao curta (1 a 1,5 s), forte. Mostrar prints/gif.
Regras de sempre: nao mexer em historia.gd, ghost.gd, player.gd; texturas ate 1K; FPS no Baixo; rodar os testes; um commit por item;
zip novo no fim.

## Jaulas feitas pelo Claude do navegador (06/12/2026)
- 4 jaulas + 4 pés de cabra + fluxo das 2 capturas (ver CLAUDE.md, seção Jaulas). Visual é só ferro simples: CC pode texturizar/melhorar
  (`scripts/jaulas_mundo.gd`, funções `_construir`/`_parede`), sem mudar nomes, grupos ("jaulas") nem ids ("jaula_N").
- Padre vigiando puzzles: feito (CLAUDE.md). Falta: ligar `scripts/vozes_padre.gd` do CC no grito/sussurro da captura.

### RODADA 3 feita (Claude Code no PC)
- [x] 9. Vultos nas árvores (`scripts/olhos_espiando.gd`): só árvores das bordas/fundo (|x| >= 36 ou z <= -80, e a mais de
  25 m da pista), 6 vultos. Cada um: cabeça comprida inclinada, pescoço e ombro caído saindo de trás do tronco (2/3 da cabeça
  para fora), 4 dedos compridos agarrados na casca e os olhos "vazio" dentro do rosto. Ao sumir: pisca 2x e desliza para trás
  do tronco; ao trocar de árvore, sai de trás do tronco devagar. Sem luz: o corpo tem um fio de "luar" (emissão 0.11 azulada),
  senão some no breu. FPS igual (ruído).
  OUTRAS: silhueta preta pura (some no escuro, só os olhos aparecem); rosto pálido (emissão 0.6: aparece muito, vira fantasma
  de lençol). Para trocar: `_mat_vulto.emission` em `_criar_vulto`. Para remover: tirar `_olhos_espiando()` do exterior_detalhes.
- [x] Olhos do padre (pedido 2 da rodada 3): já estavam como olho de gente sem brilho/halo/emissão (íris escura, pálpebra
  pesada) antes de acordar e brasa funda no bicho; agora o bicho ficou SEM emissão (`BRILHO_BICHO` 0.0 em
  `scripts/olhos_padre.gd`, vermelho fosco, só aparece com luz). Transição dos olhos: avermelham devagar ao acordar.
  OUTRA: `BRILHO_BICHO` 0.35 (dois pontinhos fracos no escuro).
- [x] 10. Monstro novo (`scripts/padre_monstro.gd`; no ghost.gd só `_build_creature`, a chamada `vestir_em_pe` e o visual do
  `_process`). 3 conceitos, troca com UM valor (`PadreMonstro.FORMA`):
    - APLICADO "esticado": 2,6 m, magro e corcunda (postura de urubu), pescoço projetado, cabeça deitada de lado e rosto
      erguido para quem está na frente; máscara de porcelana encardida com trincas (pintada por código) e órbitas em fenda
      com um ponto vermelho fosco; o queixo de porcelana solta e abre devagar mostrando o escuro e dentinhos; braços até o
      joelho com dedos compridos; batina queimada e rasgada em tiras; colarinho encardido. Quando encara (`_grin_t`) a
      cabeça para e deita mais, e a boca abre.
    - "sem_rosto": corcunda, cabeça lisa de pele, olhos minúsculos lá no alto e um sorriso de orelha a orelha com dentinhos.
    - "rastejante": em ponte de barriga para cima, juntas ao contrário, batina queimada colada, cabeça de ponta-cabeça na frente.
  Referências (só inspiração): bonecas/máscaras de porcelana, noppera-bō e kuchisake-onna (folclore japonês), o "andar de
  aranha" dos filmes de possessão, The Rake, wendigo.
  Forma de padre coerente: trinca fina descendo pela testa até o olho (esticado), barra da batina queimada e rasgada.
  Troca sem "pop": o padre estica, afina e treme (~0,5 s) e o monstro surge esticado e assenta (`TRANSICAO` 1,1 s).
  A aura vermelha (GhostAuraLight) virou contraluz fraca, alta e atrás (antes deixava a cara vermelha de frente).
  Olhos do bicho: a brasa agora acompanha o tamanho do olho de cada forma (olhos_padre.gd). Uma sombra só (cápsula).
  FPS: o monstro não custa nada (medido com e sem ele). ATENÇÃO, Claude do navegador: entre o commit 45c789d e o anterior o
  FPS no Baixo caiu ~18% no exterior (estrada 104 -> 85, portão 128 -> 107, +165 draw calls) e veio com as jaulas/vigia
  (5c35a2a / b50d0f3), não com os itens do Claude Code. Vale juntar as barras das jaulas numa malha só (MultiMesh/SurfaceTool).
- [x] 11. Sons do padre: 34 arquivos em `audio/voz_padre/` (8 sussurros, 4 risadas, 4 respirações, 5 rosnados, 4 gemidos,
  3 gritos de captura, 2 de perseguição, 4 passos arrastados), `scripts/vozes_padre.gd` (`lista`, `sortear`). Volume igualado
  (RMS ~-21 sussurro, -18/-20 resto, -15 gritos; pico -1 dB). Fontes em assets/LICENCAS.md. FALTA: nomes CC-BY na tela de
  créditos (Little Robot Sound Factory, lichreaper) e ouvir/curar (escolhidos por análise, não por ouvido). Claude do navegador liga no padre.
- [x] 12. Susto da captura (`ui/susto_hud.gd` no nó HUD/JumpscareControl do player.tscn): rosto do monstro novo em close
  (renders em `assets/susto/rosto_1..3.png`, boca fechada -> aberta -> escancarada), pulo de 0,09 s, tremor de câmera
  (h/v_offset), vinheta, flash vermelho e o grito de `audio/voz_padre` (VozesPadre). 1ª 1,1 s (grito), 2ª 1,3 s (grito +
  rosnado, flashes), 3ª 1,5 s (estroboscópio, dois gritos + rosnado). O susto antigo do player.gd fica invisível (o HUD zera o
  `modulate` do que ele cria) e o grito antigo do banco ficou mudo. player.gd: só os parâmetros (durações 1,1/1,3/1,5 e volume
  do grito antigo -80). susto.gd: o som gerado virou só a pancada grave. Mandíbula do "esticado" corrigida (dobradiça atrás,
  máscara termina na boca, goela escura) - também no jogo.


### RODADA 4 (pedido de 06/12: susto, jaulas, conferir na tela, auditoria, testes, 2 jogadores, entrega) [Claude Code]
- [x] 1. Susto da captura: ver item 12 acima (commit db8b318).
- [x] 2. Jaulas (`scripts/jaulas_mundo.gd`, só visual/som; nomes, grupo "jaulas", ids "jaula_N" e API iguais): barras de ferro
  enferrujado (rusty_metal_02, triplanar) juntas num mesh só por jaula (grade fixa + porta = 2 draw calls), postes nos cantos,
  dobradiças e ferrolho; piso de 6 tábuas velhas (old_planks_02) com fresta; cadeado de latão com alça de aço, buraco de chave
  e corrente. Sons novos em `audio/jaula/`: grade abrindo (trinco + "Gate_Open_00", Little Robot, CC-BY) e fechando, pé de cabra
  batendo (3 variações, o cadeado chacoalha a cada batida), cadeado quebrando (se houve batida há < 2,5 s) ou destrancando
  (chave / solto pelos 30 s); o cadeado cai no chão e fica lá. Os sons de porta não tocam na sincronização de quem entra
  tarde. O rangido/pancada antigos eram do portão de madeira (pancada a 12 dB a cada batida do pé de cabra): trocados.
  FPS no Baixo igual (85/108/113/111/137/155/155/173). tests/jaulas.gd: 17 OK.
- [x] 3. Conferido na tela (prints mandados): vultos atrás das árvores do fundo; monstro "esticado"; olhos humanos sem brilho
  antes e vermelho fosco depois; os 4 pés de cabra aparecem (2 sorteados em cima, 2 em PES_DE_CABRA_SUBSOLO) e o raio do
  jogador pega ("[E] Pegar Pé de Cabra"); 1ª captura tranca com cadeado, 2ª só encosta; vigia: padre vem até 10 m, para,
  sussurra (sussurro_*.ogg a 4 dB) com legenda a cada ~3,5 s, depois volta a patrulhar (e, se o jogador continua à vista,
  persegue). Arrumado: `VozesPadre.sortear` não repete o último som do tipo (saía o mesmo sussurro 3x).
- [x] 4. Auditoria (script que lista toda malha visível sem textura + prints + leitura do código de som):
  ACHADO e ARRUMADO: estrada de terra e chão do mato da entrada eram cor lisa -> cascalho (rocks_ground_02) e folhas
  (leaves_forest_ground); sem som: pegar/soltar item, acender/apagar vela, retrato, disco do cofre/caixa, erro de combinação,
  marcas do pentagrama, ler bilhete, van (faróis acesos e muda), subsolo (silêncio) -> `audio/efeitos/` (síntese própria) ligados
  em item_pickup.gd (nas 2 máquinas; o lote do sorteio não toca), puzzles_mundo.gd (não toca na sincronização de quem entra
  tarde), interagivel.gd (papel), van.gd (motor em marcha lenta, 22 m) e subsolo_detalhes.gd (goteiras a cada 2,5-7 s).
  Créditos CC-BY (Little Robot Sound Factory, lichreaper) na tela de créditos.
  OK como está: igreja (cruz, altar, bancos, vitrais com textura), portão (rangido/pancada), cemitério, jaulas (item 2), menus:
  todo Button/HSlider/CheckBox/OptionButton do menu e da pausa passa por SomUI (tic, clique, voltar, marca, tique do slider,
  abrir/fechar pausa). Liso de propósito: vidro preto das janelas tapadas, ossos, corvos.
- [x] 5. Testes: escadaria 8, subsolo_salas 9, navegacao 11, menu_ui 9, padre_olha 1, padre_voz 4, padre_observa 4, pausa 6,
  rede_itens 8, portao_entrada_tarde 2, jaulas 17, olhos_espiando 9 OK, 0 falhas; padre_alcanca: pega em todos os pontos.
  mp_host OK. mp_client: "FALHA leitor travou=true depois=true" (o cliente já estava travado pela cena do portão que o host
  bate no mesmo instante; ler_nota só destrava o que ele travou -> corrida do teste) e ~9800 "SCRIPT ERROR previously freed":
  o teste usa `main` depois que o host sai e a cena recarrega, e ainda procura o "AlcapaoFerro"/corda (removidos). Teste velho.
- [x] 6. Simulação 2 jogadores (2 janelas 960x540, host + cliente em 127.0.0.1; scripts no scratch do CC):
  OK: cliente entra tarde e vê portão trancado/fechado, velas 0 e 2 acesas, retrato 1 aceso; 4 pés de cabra nas 2 telas;
  corpo do outro visível; seringa pega pelo raio ("[E] Pegar Seringa"), solta com G e pega pelo host: mesmo nó, cor e modelo
  nas 2 telas; 1ª captura do cliente: host vê o padre carregando (17/17 amostras colado) e a jaula trancada; host sem item lê
  "Está trancada com um cadeado. Procure algo para quebrá-lo."; com pé de cabra: 10 batidas em 5 s, cadeado quebra, porta
  abre, pé de cabra some; 2ª captura: só encosta, o preso lê "A porta está fechada por fora. Grite por ajuda...", o host abre;
  captura do host e o cliente salva com pé de cabra (mesmo fluxo, invertido); 3ª captura: cliente morre, inventário cai no
  chão (visto nas 2 telas), host segue vivo; vigia: padre vem a ~10 m, sussurro nas 2 máquinas, legenda só para quem é
  vigiado, depois persegue; susto nas 3 capturas; sons de jaula/grito/risada/sussurro/itens nas 2 máquinas; pausa nas 2
  pontas com som (abre/fecha) e trava/destrava; cliente sai preso: host segue e a jaula volta a ficar livre; host sai: cliente
  volta ao menu com "O anfitrião saiu da partida." FPS com as 2 janelas abertas ao mesmo tempo: host ~41, cliente ~51.
  ARRUMADO: cor repetida (corpo_jogador.cor_do_jogador; antes 1 em 5 partidas host e cliente ficavam iguais).
  PARA O CLAUDE DO NAVEGADOR (lógica, não mexi):
  a) Amigo parado na FRENTE da jaula quando o padre traz alguém é empurrado para DENTRO (o padre chega no ponto_frente e o
     CharacterBody do amigo desvia para dentro da jaula aberta) e fica trancado junto; `preso_na_jaula` devolve o 1º achado (o
     amigo), então o capturado de verdade não é tratado como preso. Log: host pos (18.95,0,7.95) a 0,50 m do centro da jaula 0,
     cliente a 0,30 m; `preso_na_jaula(0)` = host. Sugestão: tirar outros jogadores de perto do ponto_frente/ dentro antes de
     jogar, e `preso_na_jaula` preferir quem foi preso (guardar o peer em "jaula_N_preso").
  b) Cliente que sai preso: a jaula fica trancada com cadeado e vazia (jaula_livre devolve ela, então funciona), mas fica
     estranho; abrir a porta na desconexão.
  c) Legenda da vigia só aparece para o jogador vigiado (o outro só ouve o sussurro). Se a ideia é "legenda pros dois", mudar
     em `_falar_para`.
  d) tests/mp_client.gd está velho (ver item 5).


### RODADA 5 (pedido de 06/12: olhos, travada do portão, visual PS1, susto/voz/corpo, configurações, entrega) [Claude Code]
- [x] 1. Olhos: os olhos soltos vinham do `_run_eyes_loop` do abertura.gd (par de olhos sorteado na floresta a cada 2-6 s):
  removido (ficou só sussurro de vez em quando). `arvore_viva.gd/.tscn` (árvore com olhos, sem uso) apagados. Vultos do
  cemitério tirados. Agora só 2 vultos (`olhos_espiando.gd`, criados por `entrada_detalhes._vultos`) nas últimas árvores mortas
  de cada lado da estrada (esq. z 39,5, dir. z 45), corpo atrás do tronco (cabeça, pescoço, ombro, corpo, dedos na casca), cabeça
  vira devagar seguindo o jogador, pisca a cada 3-7 s, nunca some. tests/olhos_espiando.gd refeito: 13 OK, inclui "nenhum olho
  fora de um vulto" na cena de abertura (0 soltos, de novo depois de 8 s). `olhos.gd` continua (é a biblioteca usada pelo vulto e pelo padre).
- [x] 2. Travada ao fechar o portão: medido quadro a quadro. Não era shader nem o padre: era `print`. O sorteio dos itens
  imprimia ~25 linhas na batida e cada print no console custava 3-15 ms. Arrumado: sorteio em 1 linha, stdout desligado no
  Release (`run/disable_stdout.release`), malhas dos itens compartilhadas (`item_modelos._malhas`), materiais aquecidos no início.
  Quadro da batida (média 3 rodadas, PC com GPU integrada): com console 420 ms -> 66 ms; sem console (como o .exe) 61 ms -> 40 ms.
  Padre aparecendo e luzes piscando: < 1 ms sem console. (O resto dos 40 ms é criar os ~25 itens no mesmo quadro.)
- [x] 3. Visual PS1: névoa quase preta (antes cinza 0,085 = véu), névoa volumétrica tirada (era o véu cinza-azulado do Alto;
  "Efeitos pesados" agora = só oclusão), glow sem bloom, saturação 0,85 -> 1,15, curva no shader da tela (ponto de preto 0,012 +
  ganho 1,25), dither e granulado não clareiam o preto, texturas com filtro anisotrópico, neblina baixa da entrada mais fraca.
  O `adjustment_contrast` do Godot gira em 0,5 e apagava tudo no escuro (testado, voltou a 1,0). Prints antes/depois de estrada,
  cemitério e capela no Baixo/Médio/Alto mandados.
- [x] 4. Susto: rostos refeitos (órbitas pretas, pupila vermelha, sangue, mandíbula mais comprida a cada captura, recorte
  mais perto) + shader de glitch/aberração; grito novo `audio/susto/grito_susto_N.ogg` (grito humano grave + grito do monstro +
  soco grave, saturado; RMS -10,5 contra -13,9 antes) tocado mais alto. Voz: os 8 sussurros passavam por vocoder (fase sorteada,
  soava sintético) -> refeitos com a voz humana gravada (lichreaper), mais grave e perto do ouvido. TTS do sistema segue desligado.
  Corpo do jogador: inclina e balança no passo (mais na corrida), passada da corrida acompanha a velocidade, parado respira e
  olha em volta, cabeça segue o olhar (cima/baixo); tanque de veneno nas costas com alças e mangueira, faixas refletivas. GIF antes/depois mandado.
- [x] 5. Configurações conferidas (mesmo lugar, vsync off, 1600x900, GPU integrada): Baixo 108 fps, Médio 72, Alto 53;
  Médio sem sombras 92 (34 -> 1 luz com sombra: a lanterna); Médio + efeitos (SSAO) 59; escala 3D 0,5 = 75, 1,0 = 59;
  brilho 0,7/1,5 muda a tela (brilho médio 0,022 / 0,093 contra 0,046) sem mudar o FPS. Normal map só no Médio/Alto. Tudo muda ao vivo.
- [x] 6. Testes: escadaria 8, subsolo_salas 9, navegacao 11, menu_ui 9, padre_olha 1, padre_voz 4, padre_observa 4, pausa 6,
  rede_itens 8, portao_entrada_tarde 2, jaulas 19, olhos_espiando 13 OK, 0 falhas; padre_alcanca sem falha; mp_host OK.
  mp_client: mesmas falhas do teste velho (ver rodada 4, item 5d) - não é do jogo.

### RODADA 6 (pedido de 06/12: conferir o cemitério maior x ±76, z -150..35) [Claude Code]
- [x] 1. Bordas oeste/leste/norte percorridas (dia e noite, de perto e de cima): chão inteiro até o muro, muro completo nos três
  lados com pilares e cumeeira, nada atravessando o muro. Checagem automática (260 túmulos, 100 árvores, 41 postes): nenhum
  túmulo dentro de árvore; 1 árvore dentro de poste já existente (LampPost_Novo6 em x 36, z -50) -> poste para x 33,5.
- [x] 2. FPS (vsync off, 1280x720, GPU integrada) no mapa novo: vista antiga Baixo 92 / Médio 65 / Alto 48 (antes 108/72/53,
  com os 10 postes novos); parte nova oeste 94/76/58; canto norte 84/67/55. Queda de 10-15%, não precisou cortar túmulo/árvore.
- [x] 3. Textura e luz: túmulos do Graveyard Kit (Kenney) eram cor chapada, lisos -> shader em `mapa_expansao.gd`
  (`SHADER_KENNEY`): cor do kit x reboco gasto em triplanar + sujeira escura perto do chão (vale para os túmulos novos e os
  antigos trocados). Parte nova estava no breu: 10 postes novos em `_postes_novos` (só posições). Muro, chão e árvores já tinham textura.

### RODADA 6, parte 2 (2º subsolo, casas longe, selos, fusíveis, som, FPS, 2 jogadores) [Claude Code]
- [x] Testes headless (todos menos mp_*): passam. subsolo2 16, casas_longe 7, mapa_grande 8, escadaria 8, subsolo_salas 9,
  jaulas 19, padre_observa 4 OK. Velhos/só com tela: arvores_entrada, som_ui, pausa_voltar_menu (checagem do mouse).
- [x] Som (00bdee5): rampa de 2 ms em 11 efeitos que começavam no pico (estalo), 1 ms nos sliders da UI; DC tirado de grito_1/2;
  grito_susto_3 e grito_captura_03 passavam de 0 dBFS -> -1. Loop do motor da van sem emenda.
- [x] 2º subsolo (46cd023, 806ac9d): texturas CC0 por sala, 2 buracos sem chão fechados (vão B/D e C/D), teto e parede no poço da
  escada. O teto baixo desligava o 2º subsolo do navmesh (padre não descia): virou placa fina em y -1,07. Conferido: o padre desce.
- [x] Casas/selos (60be0ea): piso dentro das 3 casas (era grama), sarcófago com textura, decalques do chão mais escuros, pórtico e
  placa com o nome em cada selo, travessa dos sinos, mureta do poço, moldura dos espelhos; lampiões do 2º subsolo mais fortes.
- [x] Fluxo inteiro por script (velas -> ... -> final), solo e com padre: 0 falhas; 78/78 interagíveis e 25/25 itens alcançáveis a pé.
- [x] Padre: barulho na sala A do 2º subsolo -> chega em 59 s; lá embaixo vê e persegue; patrulha de 240 s passou 27 s no 2º subsolo,
  44 s no 1º, nunca ficou parado > 1 s fora da espera.
- [x] 2 jogadores (host + cliente + 3º entrando atrasado, 127.0.0.1): fusíveis divididos entre os dois abrem a cela; alavanca errada
  aparece no cliente; porta sobe no cliente; cliente pega o pertence 5 (servidor confirma); quem entra depois vê porta aberta e as
  5 alavancas certas, sem som de batida.
- [ ] Para o Mateus ouvir: vela_acende (RMS -33) bem mais baixo que vela_apaga (-20); ui_a_desmarca baixo (-30,6); timbre dos gritos
  e dos sussurros do padre; se a pancada da porta da cela assusta demais.
- [ ] Para o Claude do navegador (lógica/texto, não mexi): ver o relatório da rodada (bilhete dos selos fala das "ruínas", bilhete
  dos fusíveis "preso no painel" mas nasce no 1º subsolo, tests/subsolo2.gd só compara x/z, erro de navmesh no teste das jaulas).

### RODADA 7 (bateria de partidas, 07/12) [Claude Code]
- [x] Testes headless (menos mp_*, arvores_entrada, som_ui, pausa_voltar_menu) + varias_sementes: todos passam.
- [x] Bateria por robô (anda de verdade pela malha, divide os passos entre os jogadores, foge, solta amigos presos; vidas
  infinitas só no teste, a morte foi testada à parte): 3 dificuldades x solo/2/3 jogadores x 6 sementes = 54 partidas,
  53 terminaram. A que não terminou (dif 2, 3 jogadores, sementes 7236 e 7237) é o bug 1 abaixo. 6 partidas com tela
  (Baixo/Médio/Alto, sombras on/off, escala 0,5/0,8/1,0) terminaram. Padre: nenhuma trava (parado máx. 23 s, 1 vez).
- [x] Capturas: solo 1ª (cadeado) e 2ª soltas sozinhas em 20 s, 3ª = fim de jogo. Grupo: pé de cabra (some), porta
  encostada, chave da cela (some), morte do host com o cliente seguindo, preso sem amigo vivo solto em 30 s.
- [x] Saída no meio (livre e carregado pelo padre): jogo segue, padre destrava. Entrada atrasada depois das velas e dos
  selos: estado, itens, portas e jaulas iguais ao host.
- [x] FPS sem queda; casas leste/oeste/cripta > 90 fps no Alto.
- [x] Corrigido: som de "pegar item" tocando ~25 vezes quando a conexão cai (item_pickup.gd).
- [ ] Para o Claude do navegador (lógica/rede, não mexi): ver relatório da rodada 7 (cliente nasce em (0,0,0); jaula do
  subsolo com a grade fechada; _vigiar_jaulas quebra quando um jogador que já foi preso sai; ghost.gd:1833).

### RODADA 8 (jogar com tela e avaliar, 08/12) [Claude Code]
- [x] 7 partidas com tela (host) + clientes 127.0.0.1, robô andando pela malha e tirando fotos dos momentos:
  solo dif 0 (terminou, 0 capturas), solo dif 2 (3 capturas = morte aos 400 s), 2 jogadores dif 1 (terminou; outra
  não terminou por limite do robô), 4 jogadores dif 1 (terminou), entrada atrasada depois das velas (estado igual
  ao host, nasceu dentro do portão), 3 jogadores com 1 saindo carregado pelo padre (jogo segue, padre solta).
- [x] Corrigido: selos acesos brilham na própria cor (a Pedra Vermelha ficava amarela; peças brancas estouravam);
  retrato tocado mostra o rosto avermelhado (era um plano vermelho chapado); lanterna perto da parede não estoura
  mais num círculo branco (scripts/lanterna_perto.gd); bilhete comprido (fusíveis, diário) cabe na tela em 720p
  (tests/notas_cabem.gd).
- [x] FPS no PC fraco (Ryzen 5700U, gráfico integrado; Baixo + escala 0,5 + sem sombras, vsync off): pior lugar é a
  entrada, média 86 fps e 1% pior 51 fps; cemitério norte 85/68; 2º subsolo 120/91; casas e selos > 180.
- [ ] Para o Mateus ver: a estrada da entrada nos 2 primeiros minutos é muito escura (só a lanterna); a "Dica" de
  4 linhas fica em cima da tela por 9 s; o inventário aparece por cima do papel do bilhete.
- [ ] Para o Claude do navegador (rede, não mexi): quem SAI no meio (cliente) ainda solta "The multiplayer instance
  isn't currently active" em historia.gd:603 (_vigiar_jaulas), abertura.gd:104 e portao.gd:57, uma vez cada, ao
  desconectar (semente 8007, dif 1, 3 jogadores, cliente sai carregado pelo padre).

### RODADA 9 (lanterna/pilhas, monstro, estrada e interface, 08/12) [Claude Code]
- [x] Pilha na tela: ícone de 5 gomos no canto de baixo à direita (com a lanterna ligada ou < 30%; vermelho piscando < 20%).
- [x] Pilha no mapa: modelo maior, faixa amarela com brilho leve (de 8 m se vê um pontinho verde sem lanterna).
  `Historia.pos_pilha(spot)` + tests/pilhas_lugares.gd: os 25 lugares estão no chão, fora de colisor e perto da malha.
- [x] Sons: recarga (clique), lanterna falhando (pisca e estala abaixo de ~10%), padre atordoado (grito curto).
  Padre atordoado treme e recua para todos (ghost._rpc_atordoado). Teste: tests/padre_atordoado_visual.gd.
- [x] Equilíbrio: atordoar custa 25 (era 20). Medido com o padre perseguindo: atordoa em 0,92 s; partindo de 5 m só dá
  tempo no Casual (no Médio/Pesadelo ele pega antes); cada atordoamento abre 18-39 m e no Casual/Médio o padre perde o
  jogador (entra em busca). 8 min de luz e 0,9 s ficaram iguais.
- [x] Rede: o servidor não conseguia apagar a lanterna de um cliente sem pilha (RPC "authority"); corrigido (dono ou
  servidor). Teste de 2 terminais: tests/mp_lanterna.gd (pilha do cliente gasta e chega, ícone, luz fraca do outro).
- [x] Parte C: faróis da van acesos (estrada), Dica no rodapé e mais curta, inventário some com o bilhete aberto.
- [x] Parte B (monstro): o Mateus trocou o Wendigo pelo PADRE QUEIMADO (Padre Eugênio, morto no incêndio). Candidatos em
  docs/rodada9_candidatos_padre_queimado.jpg; escolhido "Charred Spirit" (Vasian-Digital3D, CC BY 4.0, 21 mil triângulos,
  esqueleto de 139 ossos). No Blender: pele de carvão com brasa, batina rasgada presa no esqueleto, olhos em brasa; a
  animação de 30 s virou 5 clipes (parado, andar, correr, atacar, atordoado), sem andar sozinho e virados para a frente
  (não precisou de Mixamo). `assets/padre_queimado/padre_queimado.glb` (3,7 MB); .blend em fonte/.
  `padre_monstro.FORMA = "queimado"`; o "esticado" é o plano B (e entra sozinho se o .glb faltar). Clipe pelo estado:
  atordoado (lanterna), atacar (quando encara/sorri), correr/andar pela velocidade, parado. Teste: tests/padre_queimado.gd.
  FPS com ele na frente da câmera: igual ao antigo (Fraco ~73-74, Baixo ~73, Alto ~37 nos dois, nessa vista pesada).
- [ ] Falta conferir jogando: parado ele fica curvado de cabeça baixa (os olhos só aparecem correndo/atacando); as
  transições entre clipes são cortes de 0,25 s; a cena do padre carregando o jogador usa o clipe "andar".
- [ ] Para o Claude do navegador: atordoar com a lanterna sempre termina a perseguição (o padre entra em busca e perde o
  jogador no Casual/Médio); talvez no Pesadelo ele devesse voltar a perseguir se ainda vê o jogador.

### RODADA 10 (monstro, olhos, visual normal, subsolo, grito, puzzles; 08/12) [Claude Code]
- [x] Entrada: lanternas de vidro dos pilares viraram braseiros com chama (scripts/tocha.gd, luz sem sombra); árvores tortas com
  copa rala (sem "ovo"); o último bilhete fica pregado no pilar (antes deitado no chão parecia um tapete vermelho); corvo fora do bilhete.
- [x] Olhos nas árvores: só olhos e dedos, pequenos, longe da estrada; somem quando olhados (tests/olhos_espiando.gd).
- [x] Visual normal como padrão (retro no menu). FPS (5700U, 1280x720, vsync off), antes -> depois:
  Baixo estrada 60 -> 60, entrada 68 -> 72, cemitério norte 56 -> 63, 2º subsolo A 81 -> 92 (Baixo igual ou melhor).
  Alto estrada 33 -> 30, entrada 32 -> 38, cemitério norte 37 -> 36, 2º subsolo A 33 -> 40 (sombra suave média, penumbra
  da lua e MSAA custavam 40%: tirados).
- [x] 2º subsolo: as 4 salas vazias ganharam ambientação (scripts/subsolo_ambiente.gd, tests/subsolo_ambiente.gd).
- [x] Grito ambiente de longe (grave, abafado, eco) e o padre descendo aos subsolos. Causa de ele travar: a cápsula de 2,4 m
  batia na laje do subsolo na saída da escada; agora tem 1,8 m (tests/padre_desce.gd).
- [x] Padre queimado: boca abre no grito, andar torto e arrastado, cabeça aos trancos, corrida inclinada, transformação com estalos
  (scripts/padre_queimado_mod.gd).
- [x] Padre humano sentado: o Mateus escolheu o nº 4 "Corrupted Fallen Priest" (Pigcraft, CC BY). Reduzido de 1,9 milhão de
  faces para 30 mil, esqueleto novo e 3 clipes (sentado respirando, levantar 2,3 s com estalos, em pé dando trancos). Brasas no
  capuz acendem ao acordar; depois vira o queimado como antes. FPS olhando para ele: Baixo 126 -> 124, Alto 66 -> 61.
  tests/padre_humano.gd (16 OK).
- [ ] Puzzles (não mexi na lógica). Repetitivo: 7 de 10 são "toque na ordem do bilhete" (velas, retratos, 4 selos) ou
  "gire 6 discos" (cofre e caixa iguais). Pouco claro: o bilhete do selo não diz em qual ponta do mapa ele fica; o
  cofre (casa do coveiro, em cima) precisa de um bilhete que só existe no subsolo, e a dica não avisa; fusíveis "da esquerda para a direita"
  depende de onde se olha. Ideias no relatório da rodada (som/sino, confessionário + lápide, símbolo que só aparece na lanterna).

## Rodada 11 (Claude Code, PC)
- [x] Armário de verdade (guarda-roupa de veneziana, portas com frestas: de dentro se vê o lado de fora), portas abrem ao
  entrar/sair com rangido, o padre ARRANCA a porta (4,3 s) antes do susto, respiração abafada e coração com o padre perto.
  Bug achado: o jogador escondido (sem colisor) caía pelo chão e a segurança da abertura o mandava pra entrada; agora fica parado.
  Lugares (log [ESCONDERIJOS]): todos encostados na parede. Feio: (11,75; -3,5; -17,5) no salão dos retratos, o armário
  tapa metade dos quadros da Clara e do Tomás.
- [x] Tela de morte: VOCÊ MORREU com sangue escorrendo (shader), encolhe pra espiar; Jogar de novo (host recomeça pra todos com a
  mesma dificuldade, cliente reconecta sozinho), Menu, Sair. tests/tela_morte.gd.
- [x] Fim: cutscene de 15 s na sala do pentagrama, créditos, FIM com Jogar de novo / Outro mapa (em breve) / Outra dificuldade /
  Menu / Sair. tests/final_jogo.gd.
- [x] Stamina: ofegante, FOV +5 correndo, passos no ritmo da velocidade. tests/stamina_visual.gd.
- [x] Lanterna: dica "Aponte a luz pro padre" (1x por partida). tests/dica_lanterna.gd.
- [x] Feixe forte (botão direito segurado): atordoa em 0,4 s, de até 24 m, 1,6x mais tempo, custa 35 e gasta a pilha 4x. tests/lanterna_forte.gd.
- [x] Padre: ritmo do passo medido no clipe (andar 1,9 m/s, correr 1,15 m/s), sem patinar; modificador menos torto.
- [x] Escada do subsolo: faixa verde = z-fighting da laje do chão com a parede; bloco cinza = ponta do teto antigo (CSG Roof).
- [x] Análise dos puzzles e da voz: docs/ANALISE_RODADA_11.md.
- FPS médio (5700U, 1280x720, visual normal, sem vsync): Baixo 122 (entrada 92, cemitério 99, capela 109, subsolo 155, fundo 154);
  Médio 66 (55-84).

## Rodada 12 (Claude Code, PC)
- [x] Voz do padre (pt): medida gravando o jogo, ficava só 2-7 dB acima do vento (o 3D cortava em max_db 3). Agora +18 dB a 5 m.
  Robótica? Pouco: o Kokoro soa limpo e humano; o que faltava era volume. Arquivos não mudaram.
- [x] Sino de verdade na capela (armação, sino torneado, badalo, corda), balança a cada toque; a sequência toca no próprio sino
  (sino_nota_N = nota do órgão uma oitava acima). Ficava em cima do candelabro (x -2,6): mudou para x -4,7.
- [x] Retratos com tubos de órgão dos lados (o teto do salão fica em y -1,03, não cabe nada em cima); acendem na nota.
  Os tubos têm colisor: o armário-esconderijo que tapava Clara/Tomás foi para outro lugar.
- [x] Sons novos por síntese (tools/gerar_sons_sino_orgao.py): sino, nota_0..3 (órgão, Ré menor com sétima), sino_nota_0..3.
- [x] Espelhos de pé (base, forquilha, moldura), giro animado, feixe fino da pedra da parede oeste até o olho de vidro da
  caixa, só até espelhos_alcance. Caixa sem discos/botão: porta que abre em caixa_aberto.
- [x] Vela do ritual: castiçal no altar (acesa só depois do pentagrama cheio), vela acesa na mão (o dono vê na tela, os outros
  na frente do corpo), luz que tremula; apagou = fumaça + sopro + volta ao castiçal; no centro fica acesa. tests/vela_ritual.gd.
- [x] Revisão: puzzles_novos, esconderijo, pentagrama_um_a_um, voz_pt, final_jogo, subsolo_salas OK. Caminho inteiro pelo
  servidor até a cena final: tests/caminho_completo.gd (OK nas 3 qualidades).
- FPS do caminho (5700U, 1280x720, visual normal, sem vsync), por parada (velas, sino, órgão, alavancas, espelhos, selos,
  fusíveis, pentagrama, vela, final):
  Baixo 136/136/112/128/157/197/177/135/140/121; Médio 55/62/56/59/66/75/64/58/59/55; Alto 48/51/49/53/55/70/59/52/54/47.
  Igual à rodada 11 (os puzzles novos não pesaram).
- [ ] Achados da revisão (lógica, Claude no navegador):
  - Dica de `historia._proxima_dica` dos retratos ainda diz "um bilhete diz a ordem em que as vítimas morreram" (agora é o sino).
  - A cadeia de dicas não tem passo para os espelhos (caixa_aberto / pertence 4).
  - tests/puzzles_novos.gd falhava 1 em 7 sorteios (espelho seguinte já certo): corrigido para `>=`.
  - Espelhos alinhados em x: um reflexo de verdade não leva a luz em linha reta; o visual mostra uma pose que faz sentido no
    ângulo certo (o 2 reflete de verdade para a caixa).
  - Não testado com 2 jogadores: a vela na frente do corpo de quem leva (só vi a do próprio jogador).
- [x] Partidas em rede de verdade (um processo por jogador), caçando bugs:
  - Vela do ritual com 2, 3 e 4 jogadores: todos veem a vela na mão de quem leva (host e cliente), apagar e voltar ao
    castiçal chega a todos, fumaça em todos. tests/mp_vela.gd (`-- --host N` + N-1 vezes `-- --cli`).
  - Nascimento com 4 jogadores: cada cliente na estrada, lado a lado (MP_N=4 no mp_spawn_host).
  - Lanterna/pilha em rede e host caindo: OK.
  - BUG corrigido: `ghost._trigger_single_blackout` chamava `multiplayer.is_server()` depois de um await com o padre já fora
    da árvore (fim de partida) -> erro "is_server on a null value".
  - tests/mp_client.gd: abria o bilhete durante a cena da abertura (jogador já travado) e mexia na cena velha depois que o
    host fechava; agora testa o leitor depois de solto e para quando o host sai.
  - [x] tests/mp_host.gd + mp_client.gd atualizados: a captura vem logo depois do teleporte e a jaula fica perto, então o
    host conta a carga desde o teleporte (antes começava tarde e dava 0); a "corda" virou a grade do subsolo. 3 rodadas OK.

## Rodada 13 (Claude Code): corpo, respiração, andar, chão
- [x] 1 e 3. O boneco do Kenney não servia: olhando para baixo só apareciam o peito e as alças, correndo a câmera entrava no tronco, e sem
  joelho o andar era sempre igual. Refeito por código (`corpo_boneco.gd`). Mixamo não foi necessário.
- [x] 2. Respiração refeita por síntese com formantes (`tools/gerar_ofegante.py`). Conferida por espectro e gravando o som do jogo; falta o
  Mateus ouvir. Se não agradar: gravação CC0 do Freesound.
- [x] 4. Relevo do caminho e do gramado suavizado (`texturas.FORCA_POR_TIPO`).
- FPS igual ao da rodada 12 (Baixo 102-167, Médio 56-81; 1280x720, sem vsync). O Alto não foi medido de novo.
- Continua aberto para o navegador: dica dos retratos desatualizada e falta dica dos espelhos em `historia._proxima_dica`.

## Rodada 14 (Claude Code): padre e monstro novos (escolhidos pelo Mateus)
- [x] Padre 3 ("Père Matthieu") no lugar do encapuzado: sentado (respira, a cabeça estala), levanta, encara de frente, olhos em brasa ao acordar; também no fim.
- [x] Monstro 2 ("Hollow Stalker") no lugar do queimado: parado, andar, correr de quatro, atacar, atordoado, boca no grito, estalos na transformação.
- [x] Rosto do susto refeito com o monstro novo. Câmera de quem é carregado afastada (ficava dentro da cabeça dele).
- FPS (1280x720, alternando com e sem o monstro, com outro jogo aberto no PC): Baixo 94 -> 89, Médio 57 -> 55, Alto 61 -> 48.
- [x] Malhas refeitas com ferramenta que permite vender (Stable Fast 3D; as do TRELLIS saíram): mesmo padre e monstro, rosto mais nítido.
- [x] Joelho do monstro não vira mais para trás na corrida.
- [ ] ANTES DE VENDER: cadastro grátis em https://stability.ai/community-license (ver assets/LICENCAS.md).
