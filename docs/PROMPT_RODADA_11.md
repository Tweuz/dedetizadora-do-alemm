# Rodada 11 — para o Claude Code (PC do Mateus)

Antes de tudo: `git pull origin claude/jogo-completo`, apague a pasta `.godot` e rode `godot --headless --import`.
Lógica nova (feita no navegador, já testada, NÃO reescreva): stamina, "Vou te pegar, <nome>", esconderijos (armários), pentagrama um a um.
Seu trabalho é o que precisa de tela. Responda em português curto. Faça commit por item e dê push no fim.

## 1. Esconderijos (armários) — visual e sensação
Código: `scripts/esconderijos_mundo.gd` (lugares achados por física, construídos em `_construir`; o servidor decide em `historia._pedido_esc`;
o jogador usa `player.rpc_esconder`; o padre usa `ghost.State.ESCONDERIJO`). Teste: `tests/esconderijo.gd`.
- Troque a caixa de madeira por um armário/guarda-roupa de verdade (modelo CC0 ou feito no Blender, leve). Mantenha: frente = -Z local, ~1,0 x 2,0 x 0,9 m,
  colisor só nas costas/laterais/teto (sem colisor na frente), nó Interagivel "Esconder-se" na frente.
- Visão de DENTRO: a câmera fica no centro do armário olhando pra frente. A porta tem que deixar uma fresta (listras de luz) pra ver o lado de fora,
  sem a câmera atravessar a parede. Ajuste o `near` da câmera se cortar.
- Quando o padre abre a porta (4,8 s depois de chegar), faça a porta ABRIR de verdade (animação rápida) antes do susto. Som de porta de madeira rangendo ao entrar/sair.
- Respiração abafada de quem está escondido (só pra ele) e batida de coração mais forte com o padre perto.
- Verifique se os lugares escolhidos fazem sentido (o log `[ESCONDERIJOS] ... lugares` mostra as posições). Se algum ficou em lugar feio, me diga a posição; não mexa nas regras.

## 2. Tela de morte
Hoje: `GameOverControl` (HUD do player). Faça: tela "VOCÊ MORREU" com sangue escorrendo (shader ou textura animada, barato), e 3 botões:
**Voltar ao lobby/menu**, **Jogar de novo**, **Sair do jogo**. Quem é host: "jogar de novo" recarrega a partida pra todos (use o fluxo que já existe de
host `_on_host_requested` com a mesma dificuldade). Cliente: "jogar de novo" espera o host (mostre "aguardando o anfitrião"). Quem morreu pode
espiar os outros (modo espectador já existe): deixe os botões num canto pra não atrapalhar.

## 3. Final do jogo (cutscene) e as mesmas 3 opções
Quando `pentagrama_completo` (ou o fim que existir): cutscene curta de câmera (o padre se desfazendo / o pentagrama acendendo, 15-25 s), créditos curtos,
depois a tela com: **Jogar de novo**, **Outro mapa** (por enquanto só um: deixe o botão desabilitado com "em breve"), **Outra dificuldade** (volta pra seleção de
dificuldade), **Menu**, **Sair**. Sem mexer na lógica do pentagrama.

## 4. Stamina (só visual)
`ui/stamina_hud.gd` já mostra a barra fina embaixo. Capriche: respiração ofegante quando cansado (sem stamina) e passos mais rápidos ao correr.
Leve ajuste de FOV ao correr (bem leve, barato).

## 5. Lanterna — decidir com o Mateus (NÃO implemente antes)
Hoje: F liga/desliga; luz firme no padre ~0,9 s atordoa e gasta 25 de pilha. O Mateus não entendeu isso. Proponha na tela do jogo uma dica clara
("Aponte a luz pro padre") na primeira vez que ele chega perto com a lanterna ligada. Se ele pedir 2º modo (feixe forte = atordoa mais, gasta mais), eu faço a lógica.

## 6. Padre: andar estranho
O andar (clip do glb humano / `padre_queimado_mod.gd` entortando) ficou estranho. Teste na tela e acerte: menos entortado, passo no ritmo da velocidade
(patrulha 2,8 m/s, perseguição 4,2 m/s), pés sem deslizar. Se precisar, reduza os efeitos do modificador.

## 7. Textura bugada perto da escada / parede
O Mateus mandou prints: uma faixa musgosa esticada na parede junto da escada do subsolo e um bloco cinza na porta. Ache onde é (UV/triplanar estourado ou material
errado), corrija e me diga o arquivo e a causa.

## 8. Puzzles repetitivos — só ANÁLISE
Jogue/leia `puzzles_mundo.gd` e `historia.gd`. Liste o que cada puzzle faz (velas, retratos, alavancas, caixa, cofre, fusíveis, pentagrama), diga o que está parecido e
proponha 3 ideias novas de puzzle que mudem a mecânica (não só "achar objeto e usar"). Não implemente: o Mateus escolhe e eu faço a lógica.

## 9. Voz em português (só pesquisa)
O padre fala "Vou te pegar, <nome>" e debocha em TEXTO (legenda) + sons sem palavras. Pesquise (sem baixar nada com licença duvidosa) opções de voz em português:
gravar a voz do próprio Mateus e processar (grave/eco), ou TTS offline (Piper) — se for TTS, anote que a Steam exige declarar conteúdo gerado por IA.
Entregue uma recomendação curta; não integre.

## No fim
Rode `tests/esconderijo.gd`, `tests/stamina.gd`, `tests/lanterna.gd`. Dê FPS médio num PC fraco com o jogo normal (sem retrô) e me diga.
Se criar assets de terceiros: anote a licença em `assets/LICENCAS.md`.
