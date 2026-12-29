# Dedetizadora do Além

Jogo de terror co-op em primeira pessoa, estilo PS1 (retrô). Godot 4.7.2, GDScript.
Multiplayer ENet, host + clientes. O servidor (host) manda em tudo (autoridade).
Precisa rodar em PC fraco/médio. Dono do projeto: Mateus (GitHub Tweuz), estudante de
Ciência da Computação, fala português do Brasil.

## Como trabalhar com o Mateus
- Responder em português, curto e direto. Pouca pergunta, assumir o razoável.
- Branch de trabalho: `claude/jogo-completo`. Sempre `git pull origin claude/jogo-completo`
  antes de mexer e `git push origin claude/jogo-completo` depois.
- Duas pessoas/IAs mexem no repositório (Claude no navegador e Claude Code no PC).
  Avise no commit o que mudou. Evite editar o mesmo arquivo ao mesmo tempo.
- Divisão sugerida: Claude Code (PC) cuida de visual, luz, som e sensação de jogo, que
  precisam de tela e GPU de verdade. Claude no navegador cuida de lógica, multiplayer,
  revisão e testes automáticos.
- Depois de puxar, apagar a pasta `.godot` antes de abrir o jogo.
- Material de terceiros (textura, som, modelo 3D): conferir a licença. ambientCG e Poly
  Haven são livres. Meshy gratuito exige citar o Meshy. Não usar pesos Qwen-Image 2.1
  (licença de pesquisa, sem uso comercial).

## Arquitetura (resumo)
- `scripts/historia.gd` (nó Historia): estado da história no servidor. `pedir` (any_peer)
  -> `_servidor_processa` -> `_definir` -> `aplicar` -> sinal `mudou`. Visuais em
  `scripts/puzzles_mundo.gd` (`_on_mudou`). Bilhetes: SPOTS, POOL_CIMA, POOL_BAIXO.
- `scripts/ghost.gd`: o padre (IA, só roda no servidor; o visual é criado em todos).
  Capturas: `server_handle_caught` em `player.gd`, trava `_em_captura`, o padre carrega o
  jogador (`levar_ate`) e prende numa JAULA (`prender_na_jaula`).
- `scripts/player.gd`: jogador, inventário, `cutscene_lock`, `rpc_carregar`, `rpc_falar`.
- `scripts/network_manager.gd`: host/join, spawn, itens do sorteio, desconexões.
- `scripts/portao.gd`: portão (um Tween só, sempre matar o anterior antes de criar outro).
- `scripts/mapa_expansao.gd`: capela, bancos (colisor alto), chão. `scripts/interagivel.gd`:
  ids `n_`/`diario` = bilhete, outros = `pedir` no servidor.

## Regras de código
- RPC: validar o remetente (`get_remote_sender_id()`). Nada de confiar em posição do cliente.
- Tween: nunca dois na mesma propriedade. `await` -> checar `is_instance_valid`.
- Rotação: frente é -Z; para olhar um ponto use `atan2(-dx, -dz)`.
- Área de interação (Area3D, máscara 8): o raio do jogador não detecta se a origem está dentro.
- Não criar estacas/tochas com lanterna espalhadas (o Mateus não gostou). Bilhetes só
  em postes de luz (em cima) ou caixotes (subsolo).

## Nome do jogador
Não é digitado: `scripts/identidade.gd` (`Identidade.nome()`) pega o nome da Steam via GodotSteam (`Steam.getPersonaName()`)
quando o plugin existir; senão usa o usuário do computador. O menu (`ui/menu.gd`) só mostra "Jogando como: <nome>".
As descrições de dificuldade não citam o monstro (não entregar que é um padre).

## Voz do padre
`scripts/falas_padre.gd` guarda as frases (`PERTO`, `PROCURANDO`, `PERSEGUINDO`; `%s` = nome do jogador, vem de `player_name`).
`ghost.gd` (`_vigiar_voz`, `_falar_para`) só fala quando está perto (9 m; 16 m na busca), com cooldown. Legenda via `Historia._avisar_peer`,
voz do sistema via `rpc_falar` (TTS, se existir) e sussurro 3D. Grito ao começar perseguição (cooldown 14 s). Teste: `tests/padre_voz.gd`.

## Jaulas (capturas)
`scripts/jaulas_mundo.gd`: 4 jaulas (2 no cemitério, 2 no subsolo; `LUGARES`). Estado no Historia: `jaula_N_porta` (true = aberta) e
`jaula_N_cadeado` (ausente = com cadeado). 1ª captura: o padre joga o jogador e TRANCA com cadeado; só abre com pé de cabra (5 s, barulho, o
pé de cabra some; são 4: 2 sorteados em cima, 2 fixos no subsolo em `PES_DE_CABRA_SUBSOLO`) ou chave da cela. 2ª captura: só encosta a
porta (sem cadeado); um amigo abre. Quem está preso nunca abre. Sem amigo livre por 30 s (20 s no solo), o preso é solto. Sem jaula livre: jeito antigo
(`captured_spots`). Mensagem sem item: "Está trancada com um cadeado. Procure algo para quebrá-lo." Teste: `tests/jaulas.gd`.
Visual/som das jaulas (Claude Code): barras num mesh só por jaula, sons em `audio/jaula/` (grade, pé de cabra, cadeado quebra/abre).

## Padre vigiando puzzles
`ghost.gd` (`_on_puzzle_mexido`, `_observar`): ao mexerem num puzzle (vela/retrato/alavanca/cofre/caixa/pentagrama) com o padre longe (12-70 m)
e em patrulha, ele vai até ~10 m, fica parado olhando e sussurrando (`FalasPadre.OBSERVANDO`) por 6-9 s; se o jogador chega a < 5 m vira perseguição.
Cooldown 50-80 s. Teste: `tests/padre_observa.gd`.

## Pausa
`ui/pausa.gd` (CanvasLayer criado pelo network_manager): Esc abre; o jogo continua; o jogador local fica travado (`cutscene_lock`).
Host caindo: `_on_server_disconnected` recarrega a cena e o menu mostra o aviso (`Engine.meta menu_status`).

## Menu e configurações
`ui/menu.gd` monta tudo por código: intro -> principal (Jogar, Convidar amigos, Configurações, Sair) -> dificuldade -> `host_requested`.
Configurações em `scripts/configuracoes.gd` (salva em user://configuracoes.cfg): volume, qualidade Baixo/Médio/Alto, resolução 3D,
sombras, efeitos pesados, brilho, tela cheia, vsync. `visual_polish.gd` e `lamp_post.gd` leem esses valores.
Rodada 10: visual NORMAL é o padrão (`retro = false`; save antigo passa uma vez via `visual_versao`). Retrô continua no menu.
`configuracoes._render_por_qualidade`: Baixo = sombra dura, sem SSAO, sem FSR/FXAA; Médio = sombra suave baixa, SSAO baixo, FSR, FXAA;
Alto = igual com SSAO médio e escala 1,0 (penumbra da lua e MSAA custaram 40%: tirados). `texturas._ajustar_visual`: filtro linear e
rugosidade pelo cinza da textura (só pedra/piso/ferro, `BRILHAM`) no normal; nearest no retrô. Steam: ver docs/STEAM_REQUISITOS.md.

## Subsolo
Escadaria a pé (sem corda): vala ao leste da capela (x 7.5..10, z -12..-26), grade de ferro no topo
(id `porta_subsolo`, chave `chave_subsolo`), rampa invisível + degraus só visuais, patamar em y -3.5, porta
para a sala em x 10. O padre desce andando (navmesh; `ghost._acompanhar_chao` segue a altura do chão,
ele não tem gravidade). Constantes `ESC_*` em `mapa_expansao.gd`. Teste: `tests/escadaria.gd`.
Subsolo em 4 salas (função `_subsolo_ampliado` em mapa_expansao.gd): salão (retratos + armário dos retratos), sala sul
(caixa de ferro, passagem em x 14..16), sala leste (alavancas + armário, passagem em z -25..-23), sala do pentagrama
(nordeste, passagem em x 24..26, centro em `PENT_CENTRO`). Deslocamentos em puzzles_mundo.gd: `ALAV_DX`, `CAIXA_DZ`.
Teste: `tests/subsolo_salas.gd`.
(O código de corda foi removido.)

## 2º subsolo (y -7)
`scripts/subsolo2.gd` (constantes) + `mapa_expansao._subsolo_fundo()`. Escada a pé que desce da parede norte da sala do pentagrama (x 24..26, z -38 -> -47,5),
4 salas: A casa de força (centro), B oeste, C leste, D norte com a cela do cofre. Lampiões e o painel em `puzzles_mundo._construir_subsolo_fundo()`.
Puzzle dos FUSÍVEIS: 5 interruptores `fus_0..4` (toggle), `dados["fusiveis"]` = quais ficam ligados (2 ou 3), bilhete `n_h_fusiveis`; certo = `fusiveis_ok`
e a porta da cela sobe. O 5º pertence só aparece na cela com `selos_ok` E `fusiveis_ok` (`Historia._checar_cofre_fundo`). 3 spots novos de bilhete
`s_sub_6..8` (zona "fundo"), 4 pontos de patrulha `PatrulhaFundo*`. Teste: `tests/subsolo2.gd`.
Ambientação (rodada 10): `scripts/subsolo_ambiente.gd` — A depósito/gerador, B ossário, C tortura, D arquivo; uma malha por material
por sala, tudo encostado na parede, sem luz nova. Nada pendurado a menos de ~3 m do chão em passagem (um cabo a 2,3 m na porta A->D
cortou a navegação da sala D). Teste: `tests/subsolo_ambiente.gd`. Falta (Claude Code): textura/luz/teste de FPS lá embaixo.

## Casas longe da entrada
`scripts/casas.gd` (`DESLOC`): cripta (-32,-105), casa do coveiro (-58,-11), galpão (59,-24). O `cemiterio.tscn` ainda tem as posições ANTIGAS;
`mapa_expansao._mover_casas()` move os nós e os marcadores dentro de cada retângulo (`Casas.RETS`). Todo código com coordenada fixa de casa soma
`Casas.d("cripta"|"coveiro"|"galpao")` (puzzles_mundo, historia SPOTS cima_7/8/9, exterior_detalhes). Teste: `tests/casas_longe.gd`.

## Nascimento do cliente e jaulas (rodada 7)
O cliente é dono da própria posição (MultiplayerSynchronizer), então o ponto de nascimento do servidor não chega sozinho: o `player.gd` do cliente chama
`server_pedir_spawn` ao entrar e o servidor responde com `rpc_teleport` (`network_manager.spawn_pos_de`). Quem entra depois do portão trancar nasce logo
dentro (z ~31). Teste de rede: `tests/mp_spawn_host.gd` + `tests/mp_spawn_client.gd` (dois terminais). `Historia.jaula_livre` ignora jaula do subsolo
enquanto `porta_subsolo_aberta` não existe. `preso_na_jaula` não tipa `_preso_de[i]` (o nó pode já ter sido apagado; `_vigiar_jaulas` limpa).

## Pendências conhecidas
- Botões do menu já desabilitam ao conectar. Item na mão/slot: `scripts/item_na_mao.gd` (nó ItemNaMao no player.tscn).
- Revisão linha por linha ainda não feita em mapa/cenas.

## Sons de efeito e susto
`audio/efeitos/` (síntese própria): itens (item_pickup.gd), puzzles (puzzles_mundo.gd `_efeito`, não toca na sincronização
inicial), bilhete (interagivel.gd), van (motor), subsolo (goteiras). Susto da captura: `ui/susto_hud.gd` no HUD/JumpscareControl.
Cor do jogador: `corpo_jogador.cor_do_jogador` (sem repetir entre os jogadores, igual em todas as máquinas).

## Visual, olhos, susto (rodada 5, Claude Code)
- Olhos na floresta (rodada 10): `scripts/olhos_espiando.gd` (criado por `entrada_detalhes._vultos`). 2 pares de olhos SÓ com
  as mãos (dedos na casca), sem corpo/cabeça, pequenos e fracos, nas árvores da floresta longe da estrada (|x| >= 9, z 36..100).
  Somem quando o jogador olha direto (16 graus) e voltam em outra árvore FORA da vista (> 70 graus, 10-42 m) depois de 3,5-8 s.
  Não criar olho solto (o teste conta olho fora de nó "Vulto"). Teste: `tests/olhos_espiando.gd`.
- Visual PS1 (`visual_polish.gd`): névoa quase preta, sem névoa volumétrica (era o véu cinza), glow sem bloom; contraste vem da curva
  do shader da tela (`ps1_preto`, `ps1_ganho`), não do `adjustment_contrast` do Godot (ele gira em 0,5 e apaga o escuro).
- Não pôr `print` em coisa que roda na hora da batida do portão/susto: cada print no console custava 3-15 ms (era a travada do portão).
  Release tem `run/disable_stdout.release=true`.
- Susto: `ui/susto_hud.gd` (rostos `assets/susto/rosto_N.png`, gritos `audio/susto/grito_susto_N.ogg`, shader de glitch).

## Testes
Scripts em `tests/` (rodam com Godot, SceneTree, sem tela: `--headless --path . --script tests/arquivo.gd`).
Os de rede: abrir DOIS terminais, um com `tests/mp_host.gd` e outro com `tests/mp_client.gd`.
Os testes esperam `main._on_host_requested("Nome", 1)` e `main._on_join_requested("127.0.0.1", "Nome")`.
Em modo `--headless` os frames passam rápido: alguns testes de tempo ficam mais confiáveis com tela.


## Lanterna com pilha (rodada 9)
- Servidor manda: `player.bateria` (0..100). `_bateria_servidor` gasta enquanto a luz está acesa e envia `rpc_bateria` a cada 0,5 s. Em zero apaga e não liga.
- Item `pilha` (historia.gd `_spawn_pilhas`, sorteio próprio por `dados["semente_pilhas"]`, quantidade por dificuldade) recarrega 50 na hora e não vai ao inventário (item_pickup.gd).
- Padre: `ghost._vigiar_lanterna` — luz firme por 0,9 s a até 16 m atordoa (`_stun_dur` por dificuldade) e gasta 20 de pilha; depois tem espera. Teste: tests/lanterna.gd.
- Guarda de rede: abertura.gd, portao.gd e historia._vigiar_jaulas conferem o status da conexão antes de `multiplayer.is_server()` (evitava o erro "multiplayer instance isn't currently active" de quem sai no meio).

- Padre nos subsolos: com jogador abaixo de y -2 vivo, `ghost._pick_next_patrol_point` vai para perto dele com chance >= 55% (`_jogador_no_fundo`). Antes quase nunca descia (os subsolos são ~7% da malha; só ficam ligados à superfície depois que a grade abre e a navegação é refeita). Grito ambiente: `_vigiar_grito_ambiente` (30-140 s, só fora da perseguição); rodada 10: toca sem posição para todos, mais grave,
  abafado e com eco (bus `GritoLonge`), volume/atraso pela distância. Teste: tests/padre_fundo.gd.
- Padre e monstro (rodada 14): `assets/padre/padre.glb` ("Père Matthieu", clipes sentado/levantar/em_pe) e `assets/monstro/monstro.glb`
  ("Hollow Stalker", FORMA "magro", clipes parado/andar/correr/atacar/atordoado). Esqueleto, pesos e clipes saem de
  `tools/rig_padre_monstro.py` (Blender sem tela; lê `fonte/*_bruto.glb`): mudar animação = mudar o script e rodar, não editar o .glb.
  Malhas feitas com Stable Fast 3D a partir de imagem CC0: uso comercial liberado, mas fazer o cadastro grátis na Stability AI antes de
  vender (assets/LICENCAS.md). Não voltar para o TRELLIS (partes não comerciais).
  Ossos com ponto no nome (`ombro.L`, `pe.R`). `padre_monstro.construir_humano`/`animar_humano`, `_magro`/`_animar_magro`;
  `ghost._humano` null = corpo antigo de caixas. Olhos em brasa: `_olhos_brasa` (padre acende ao acordar; monstro mais forte correndo).
- `scripts/monstro_mod.gd` (SkeletonModifier3D, depois do AnimationPlayer): mandíbula (grito, `ghost._boca_t`), cabeça, tronco torto, estalos da
  transformação. Valores em `padre_monstro._ajustar_magro`. Não inclinar o tronco na corrida: o clipe já é de quatro e os dedos entram no chão.
- Rosto do susto: `tools/gerar_rosto_susto.gd` (rodar com tela). Testes: tests/monstro.gd, tests/padre_humano.gd.
- Jogador carregado fica a 1,15 m do monstro (`player._physics_process`): a cabeça dele vai até 0,65 m na frente; mais perto a câmera entra no crânio.
- Cápsula do padre: 1,8 m (era 2,4 m; com o padre 0,5 m acima do chão ela batia na laje do subsolo e ele travava na saída da escada).
  Teste: tests/padre_desce.gd (desce andando até o 2º subsolo).

## Stamina, esconderijos, "Vou te pegar" (rodada 11, lógica)
- Stamina do jogador (`player.gd`): correr 12 s seguidos, recupera em ~9 s depois de 1,2 s de espera; zerou = cansado (anda 85%) até 25%. HUD `ui/stamina_hud.gd`.
  Padre (`ghost._fator_cansaco`): ~22 s perseguindo e cansa (x0,68 de velocidade, menor que o jogador andando) até recuperar 50%. Teste: tests/stamina.gd.
- Padre fala "Vou te pegar, %s" ao começar a perseguição e a cada 9-14 s (`FalasPadre.VOU_PEGAR`).
- Esconderijos: `scripts/esconderijos_mundo.gd` acha lugares por física (parede atrás, frente livre, cercado), ids `esc_N`; `Historia._pedido_esc`/`esc_sair`;
  `player.rpc_esconder` (invisível, travado, colisor desligado); `ghost.State.ESCONDERIJO` (viu/perseguia = vai direto; patrulha sente a 16 m, busca a 35 m; debocha 2x
  com `FalasPadre.ESCONDERIJO`, abre aos 4,8 s e captura normal). Não dá pra sair com ele na porta. Teste: tests/esconderijo.gd.

## Rodada 11 (Claude Code): armário, morte, fim
- Armário: `esconderijos_mundo._construir` (malha por código, portas "PortaE/PortaD" com pivô), `_process_visual` anima as portas pelo
  `escondido_em` de cada jogador; `ghost._rpc_arrancar_porta` (4,3 s) abre a porta antes da captura. `player._physics_process`: escondido
  fica parado em `esc_dentro` (sem isso caía pelo chão).
- Tela de morte e fim: `ui/tela_fim.gd` (grupo "tela_fim", criada pelo network_manager). `morreu()` (rpc_become_spectator do dono),
  `todos_morreram()` (rpc_show_game_over), `final()` (historia._rodar_final). Jogar de novo: `network_manager.recomecar_partida()` (host:
  avisa clientes com `rpc_recomecar`, guarda `Engine.meta auto_host`, recarrega; cliente guarda `auto_join` e tenta conectar até 12x).
  `ir_ao_menu(aviso, tela)`: `menu_ir` = ["dificuldade", solo] abre direto a escolha. Testes: tests/tela_morte.gd, tests/final_jogo.gd.
- Stamina visual em `ui/stamina_hud.gd` (ofegante, FOV). Dica da lanterna: `player._dica_lanterna`.
- Passo do monstro: `padre_monstro.VEL_ANDAR/VEL_CORRER` = passada / tempo de apoio do clipe (tools/rig_padre_monstro.py); mudou um, mude o outro.
- Paredes da vala da escada ficam 2 cm pra dentro do buraco da laje (z-fighting).
- Feixe forte da lanterna (pedido do Mateus): segurar o BOTÃO DIREITO com a luz acesa. `player.set_feixe_forte` (rpc, dono/servidor,
  servidor confere pilha > 8), gasta 4x (`FEIXE_DRENO`); `ghost`: `FEIXE_TEMPO` 0,4 s, `FEIXE_ALCANCE` 24 m, cone `FEIXE_COS` 0,96,
  atordoa 1,6x o tempo, custa 35. Visual em `lanterna_perto.gd` (meta "forte": 20 graus, 32 m, energia x5, mais branca). Teste: tests/lanterna_forte.gd.

## Puzzles novos (rodada 12, lógica)
- Sino e órgão (no lugar da ordem dos retratos escrita no bilhete): `sino` na capela (`historia._pedido_sino`, espera 7 s, atrai o padre) toca as notas de
  `dados.ordem_retratos`; cada retrato do subsolo toca a nota do seu índice (`audio/efeitos/nota_N.ogg`); ordem certa = `retratos_ok` como antes.
- Espelhos e luz (no lugar dos discos da caixa de ferro): `espelho_0..2` (sala sul, x 12.6/15/17.4, z -17) giram 45° (`estado.espelho_i` 0..7);
  `dados.espelhos` = ângulo certo de cada; `espelhos_alcance` = quantos acertados em sequência; 3 = `caixa_aberto` + pertence 4. Os discos/bilhetes numéricos
  da caixa não valem mais (bilhetes n_h_caixa_* falam dos espelhos).
- Procissão da vela (último passo): 5 pertences = `pentagrama_cheio` (NÃO mais `pentagrama_completo`). `ritual_vela` (altar da capela, x 4) pega a vela;
  `_vigiar_ritual` (servidor) apaga se correr (> 4,8 m/s medido), se esconder, ser pego ou morrer; chegando a < 2,3 m do centro vivo = `pentagrama_completo`.
  Visual provisório em `puzzles_mundo._construir_novos`. Teste: tests/puzzles_novos.gd.
- Visual dos puzzles novos (rodada 12, Claude Code): sino em `puzzles_mundo._construir_sino` (SINO_C (-4,7; 0; -41,2), balança em
  `_balancar_sino`, sequência com `sino_nota_N`); tubos de órgão `_tubos_orgao` (dos lados dos retratos, com colisor); espelhos
  `_construir_espelhos` (pose certa = `ESP_POSE` + (valor - certo) * 45°, feixe `_feixe_alcance`); caixa com porta `_abrir_caixa`;
  vela do ritual em `scripts/vela_ritual.gd` (castiçal, mão, fumaça, fica no pentagrama). Sons: `tools/gerar_sons_sino_orgao.py`.
  Testes: tests/vela_ritual.gd, tests/caminho_completo.gd (caminho todo, com tela mede FPS por parada).
- Voz do padre em português (IA, Kokoro; `audio/voz_padre/fala/`, gerada por `tools/gerar_vozes.py`): `ghost._voz_fala`, teste tests/voz_pt.gd. Steam: declarar IA (assets/LICENCAS.md).

## Corpo do jogador (rodada 13, Claude Code)
- `scripts/corpo_boneco.gd` = modelo (malhas por código, estáticas) e andar calculado: pé plantado + joelho/cotovelo por duas barras (`_duas_barras`), passo na direção
  `dir` (frente/costas/lado), corrida, cansado, mãos nos joelhos. Não usa AnimationPlayer nem o modelo do Kenney. `scripts/corpo_jogador.gd` lê o player e chama `mover()`.
- O dono vê o corpo (`PROPRIO_RECUO`, recua mais ao olhar para baixo; tronco não inclina com `proprio`), a cabeça dele é só sombra. A mão direita segura a lanterna
  (modelo `LanternaMao`, só um) ou o item (`held_pivot`); a esquerda o detector e a vela do ritual (`com_vela`, ligado por `vela_ritual.gd`).
- Som do passo e pé andam juntos: `player.walk_step_interval`/`sprint_step_interval` = `RITMO_ANDAR`/`RITMO_CORRER` (mudar um, mudar o outro).
- Sombra do próprio boneco no Médio/Alto; no Baixo, só a cápsula. Teste: tests/corpo_proprio.gd.
- Relevo do chão: `texturas.FORCA_POR_TIPO` (terra/cascalho fracos; com 0,8 parecia gosma).

## Vigília: casa de velório (rodada 16, Claude Code)
- `scenes/casa_velorio.tscn` (`scripts/casa_velorio.gd`): casa montada por código (malha por material, UV de caixa em mundo, sem triplanar),
  72 modelos Poly Haven em `assets/casa/modelos`, texturas PBR em `assets/casa/texturas` (os `.import` PRECISAM de mipmaps + VRAM comprimida;
  copiar textura por fora do editor importa sem isso e derruba o FPS). Portas: `scripts/porta_casa.gd` (servidor manda).
- Marcadores do contrato (grupos `spawn_jogador`, `chamado_*`, `ponto_observador`, `esconderijo`, `ponto_item`, `rota_cacador` com meta `ordem`,
  `luz_piscar`) no nó `Marcadores`; navegação assada no servidor com agente 0,25 m (0,45 não passa nas portas). Teste: tests/casa_velorio.gd.
- Luz `scripts/casa_luz.gd` (sombra: Baixo 0 / Médio 3 / Alto 7; SSAO da casa só no Alto, meta `ssao_so_alto`), som `scripts/casa_som.gd`
  (`tocar_horas(n)`), pós `scripts/pos_processo.gd` (`Config.pos_processo`; também faz o PS1). Observador: `scenes/observador.tscn`
  (`desvanecer(d)` -> `sumiu`). Relatório e FPS: docs/RELATORIO_RODADA_16.md.

## Vigília: lógica da noite (rodada 16, Claude do navegador)
Modo novo, separado da história antiga. Só liga com `--noite` na linha de comando (`godot -- --noite`) ou chamando `Noite.iniciar(semente, dif, solo)` no host. Sem isso o nó "Noite" não faz nada e o jogo antigo segue igual.
- `scripts/noite.gd` (nó "Noite", ao lado do "Historia"): servidor decide, clientes mostram. Relógio: badalada em 60 s e depois a cada 210/180/150 s (casual/médio/pesadelo); 1h..5h nascem chamados (2 com 3+ jogadores), 6h amanhece. Chamado estourado: `pressao` +1 (sinal `pressao_mudou`, ainda sem efeito no padre) e as luzes caem.
- Chamados prontos (`scripts/noite_catalogo.gd`): `velas` (3 velas), `rezar` (8 s parado, olhar pra trás chama o Observador), `agua` (poço -> altar sem correr). Ids de pedido: `ch_vela_N`, `ch_rezar`, `ch_poco`, `ch_agua_altar` (passam por `Historia.pedir` e vão para `Noite.processar`). Para criar outro: entrada em CHAMADOS, `_rpc_montar_chamado`, `processar` e teste.
- Marcadores da casa (grupos): `chamado_velas`, `chamado_altar`, `chamado_poco`, `ponto_observador`, `luz_piscar` (sem a casa, usa posição perto do jogador e os postes `street_lights`).
- `scripts/diretor_medo.gd`: tensão por jogador, respiro depois de ~25 s muito tenso, grandes espaçados (180/150/110 s), nada no 1º minuto, silêncio longo às vezes. Eventos em `Catalogo.EVENTOS` (sons procedurais + luz piscando + Observador).
- `scripts/observador_logica.gd` + `scenes/observador.tscn`/`scripts/observador.gd` (visual, do CC): encara; olhar direto 1,5 s -> some em 3,5 s -> SÓ ENTÃO as luzes piscam; ninguém olha por 25 s -> some sem piscar e a tensão sobe.
- Regras da noite: `nao_correr` (correr faz barulho que o padre ouve), `nao_sozinho` (só com 2+; sozinho 45 s chama o Observador).
- Testes: `tests/noite_logica.gd`, `tests/noite_jogo.gd`, par `tests/mp_noite_host.gd` + `tests/mp_noite_client.gd` (rede).
- Ainda NÃO feito: menu "Nova noite", efeito da `pressao` no padre, loja/dinheiro, chamados com a casa nova, vitória/derrota integradas ao fim da partida, voz do Observador.

### Vigília jogável (casa na partida)
- Menu principal: "NOVA NOITE (VIGÍLIA) SOLO / EM GRUPO" (liga `Engine.meta modo_noite`; `godot -- --noite` faz o mesmo). Os botões antigos viram "HISTÓRIA ANTIGA" e desligam o modo.
- `Noite.iniciar()` com `monta_casa`: tela de carregamento, remove Cemiterio/Abertura/WorldEnvironment/DirectionalLight/VisualPolish, instancia `scenes/casa_velorio.tscn`, põe os `rota_cacador` no grupo `patrol_points` e cria o marcador `ghost_vigil` na cripta. Só depois os jogadores nascem (em `spawn_jogador`) e o padre dorme na cripta até a 1ª badalada (`Noite.preparar_padre`).
- Cliente que entra: `Noite.preparar_cliente` manda montar a casa, espera `_rpc_mundo_pronto` e só então `network_manager._concluir_entrada` faz ele nascer.
- Padre abre e destranca as portas da casa ao chegar perto (`Noite._tick_portas`); porta aberta não tem colisão (`porta_casa._aplicar`). Navegação da casa: raio 0,3 e células de 0,1 (com 0,4 o vão da escada do porão fecha; teste `tests/noite_casa.gd`).
- Pilhas: 9/7/5 no início (casual/médio/pesadelo) e mais 2/1/1 a cada hora, nos `ponto_item`.
- Amanhecer: `ui/tela_fim.gd.amanheceu()` (AMANHECEU + jogar de novo/menu/sair). Tela de morte é a de sempre.
- Testes: `tests/noite_casa.gd`, par `tests/mp_casa_host.gd` + `tests/mp_casa_client.gd`.
- Falta: efeito da `pressao` no padre, chamados que usam os marcadores `chamado_sino/espelhos/fusiveis/radio`, loja/dinheiro, voz do Observador, escolha entre o filtro velho e o novo (na casa só o novo liga).

### Rodada 17: testes da Vigília (Claude Code)
- Robô `tests/robo.gd` (anda pelos comandos de verdade). `noite_solo`, `noite_captura` e `noite_soak` rodam com `--fixed-fps 60`; grupo: `mp_grupo_host.gd -- N [tardio]` + `mp_grupo_client.gd -- Nome`; `mp_soak_host`, `mp_fps_host`. Todos usam a porta 7777: um de cada vez.
- Escadas: a laje passa 0,1 m da borda, então a rampa termina 0,1 m antes (`casa_velorio._escada`); mexeu na escada, rode `noite_solo`.
- Na casa o padre usa cápsula 0,26 x 1,7, pé no chão (`_chao_off` 0) e `path_desired_distance` 0,25 (`Noite.preparar_padre`); a malha tem raio 0,3 e degrau 0,1.
- Velocidade do jogador na noite: janelas de 0,25 s (`_atualizar_jogadores`). Nome do cliente: `network_manager._nomes`.
- Pendente (docs/RELATORIO_RODADA_17.md): barulho de andar alto demais na casa, sem jaula nem esconderijo na casa, `tocar_horas` não é chamado.

## Vigília: equilíbrio (rodada 18)
- Padre ouve ~60% menos na casa (`casa_ouvido` 0.4: andar ≈5,6 m, correr ≈11 m); `aplicar_pressao(n)` (chamado falho) deixa ele mais rápido e com ouvido mais afiado.
- Folga de 25 s (`FOLGA_PADRE`) depois da 1ª badalada antes do padre acordar; badalada toca as horas (`Som.tocar_horas`).
- Jogadores não se bloqueiam (collision_mask = 1 em modo noite).
- Na casa: 4 jaulas no porão (varredura física em `Noite._montar_jaulas`), 4 pés de cabra, esconderijos (`EsconderijosMundo.modo_casa`). `Historia.jaula_livre` ignora a trava `porta_subsolo_aberta` em modo noite.
- Testes: noite_casa, noite_captura (captura → jaula do porão), mp_casa e mp_noite (host+cliente).

### Velas e balde da Vigília (Claude Code)
- Chamado das velas: na casa, `ch_vela_0..2` são os 3 castiçais altos na frente do caixão (z -1,8; marcador em z -1,2). `_rpc_capela(false)` apaga as velas da capela
  (`casa_luz.velas_do_comodo`) quando o chamado abre; só `_concluir` reacende (falhou = fica escura). `_capela_apagada` vai para quem entra no meio.
- Balde: `scripts/balde_mao.gd`. O servidor compara `_agua` com `_baldes` e manda `_rpc_baldes(peers)`; nunca mexer no balde direto. Mão: `corpo_jogador.com_balde`.
- Testes de rede em paralelo: copiar o projeto para uma pasta temporária e trocar `PORT` no network_manager da cópia.

### Esconderijos da casa: posição e vista (Claude Code)
- Cada marcador `esconderijo` tem as metas `olho` (Vector2: metros à frente do centro, altura do chão) e `saida` (onde a pessoa reaparece e o padre para; tem que ser chão livre).
  `dentro` = olho - 1,6 m, então a posição do jogador escondido pode ficar abaixo do piso (normal, ele está sem colisor).
- `esconderijos_mundo._mostrar_fresta`: fresta escura só para quem está escondido. O boneco some em `corpo_jogador` (`escondido_em`).
- Teste: `tests/esconderijo_casa.gd` (com tela e `FOTOS=<pasta>` salva o que o escondido enxerga).

## Vigília: chamados novos (rodada 18)
- Agora 7 chamados: velas, rezar, agua + `sino` (sineta do quintal, faz muito barulho: 40 m), `espelhos` (cobrir 2, quarto de cima), `fusiveis` (3 na ordem sorteada, mostrada no aviso; errar recomeça e faz barulho; porão), `radio` (desligar; estalo 22 m atrai o padre).
- Ids: ch_sino, ch_esp_0/1, ch_fus_0..2, ch_radio. Lógica em `Noite._pedido_*`; objetos criados em `_rpc_montar_chamado` nos marcadores chamado_sino/espelhos/fusiveis/radio (são só áreas de interação; visuais ficam com o Claude Code).
- Teste: tests/noite_chamados_novos.gd (lógica) e noite_solo (robô cumpre todos os tipos).

### Visual e som dos chamados novos (Claude Code)
- `scripts/chamados_visual.gd` (nó "Chamados" da casa): só escuta. Os objetos `ch_*` que o `noite.gd` cria emitem `ajustado(ligado)` (interagivel.gd) quando o `enabled` é
  escrito, em todas as máquinas: `ch_esp_*` desligado = pano; `ch_fus_*` desligado = alavanca em cima/verde, religado = caiu + estalo; `ch_radio` existe = estática. Trocar o visual não mexe no noite.gd.
- Posições: `casa_velorio.ESPELHOS`, `QUADRO`, `RADIO`, `SINO`. O marcador do chamado fica JUNTO do objeto (o dos fusíveis, dentro da parede), porque de dentro da área a mira não pega.
  Os 2 espelhos ficam no quarto do falecido, a 1,6 m um do outro (igual ao noite.gd: ±0,8).
- Fusíveis abertos = lâmpada do porão apagada (`casa_luz.lampada`), luz vermelha no quadro. `casa_som.tocar_horas` no meio de outra batida soma as badaladas; `badalou` balança a sineta.
- Sons: `tools/gerar_sons_chamados.py` -> `audio/chamados/`. Teste: `tests/chamados_visual.gd` (`--fixed-fps 60`).
- Pendente: o padre às vezes fica > 10 s preso em (-0.9, 3.36, -4.8) e (0.1, -3, -4.8), perto das escadas; `noite_solo` falha de vez em quando por isso.
- Padre travado (rodada 18): em modo noite `_check_stuck` age após 2 s e, na 1ª trava, empurra 0,7 m pro próximo ponto do caminho; na 2ª, recoloca na navmesh e manda para ponto do mesmo andar. Jaulas do porão ficam ≥1,5 m de qualquer reta entre pontos de rota (cage no corredor travava o padre). Teste: tests/trava_padre.gd.
