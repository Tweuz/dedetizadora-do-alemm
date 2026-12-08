# Rodada 9 (Claude Code): lanterna e pilhas (visual/som), monstro melhor com o Blender, estrada e interface

Antes: git pull origin claude/jogo-completo (HEAD com a lanterna com pilha). Apague a pasta .godot antes de abrir.

## Regras
- Não instale nada além do que o Mateus já ligou (o Blender com o plugin mcp-for-blender).
- Só CC0 ou CC BY (nunca ND nem NC). Cada modelo ou som usado entra em assets/LICENCAS.md com autor e link.
- NÃO reescreva commits (sem amend nem rebase). Commits pequenos, um por assunto. Rode os testes headless antes de cada commit.
- Lógica e rede grandes: não reescreva, anote como reproduzir.

## Parte A: lanterna com pilha (a lógica já está pronta, falta o resto)
Já existe (scripts/player.gd, ghost.gd, historia.gd, item_pickup.gd, tests/lanterna.gd):
- A lanterna gasta 100/480 por segundo ligada (cerca de 8 min de luz contínua). Sem pilha não liga.
- Luz firme no padre por 0,9 s o atordoa (5 s casual, 4 médio, 2,5 pesadelo) e gasta 20 da pilha. Depois ele tem um tempo em que não pode ser atordoado de novo.
- Pilhas no chão ao lado de lugares de bilhete: 7 casual, 5 médio, 3 pesadelo. Pegar com E recarrega 50 na hora (não vai ao inventário).
- Pilha fraca (menos de 20) enfraquece a luz (meta "bateria_fator" lida por scripts/lanterna_perto.gd).

Seu trabalho, jogando com tela:
1. Mostre a pilha na tela de forma discreta (ícone ou barrinha no canto, aparece quando a lanterna está ligada ou a pilha está abaixo de 30%). Hoje só aparece texto de aviso.
2. Veja se o modelo da pilha (scripts/item_modelos.gd, _pilha) aparece no escuro e dá para achar. Melhore o visual se precisar. Confira se alguma pilha nasceu dentro de parede, caixa ou fora do alcance (posições em historia.gd, _spawn_pilhas) e corrija o deslocamento.
3. Sons: pegar pilha (clique de recarga), lanterna acabando (um pisca ou estalo), e o padre atordoado (grito curto ou recuo). Use o que já existe em audio/ ou CC0 novo com crédito.
4. Efeito visual do atordoamento: padre treme ou recua levemente enquanto está atordoado (pode usar _stun_t em ghost.gd).
5. Equilíbrio: jogue e me diga se 8 min de luz, 20 de custo e 0,9 s de luz estão bons nas 3 dificuldades. Ajuste as constantes se precisar (estão no topo dos blocos "PILHA DA LANTERNA" em player.gd e "LANTERNA NA CARA" em ghost.gd) e me diga o que mudou.
6. Em grupo (host + 1 cliente): a pilha do cliente é gasta e mostrada certo? A luz fraca de um jogador aparece fraca para os outros?

## Parte B: o monstro (padre) mais bonito e semirrealista, com o Blender
Pré-requisito: o Blender está aberto, com "Start MCP Server" ligado. Confirme com um teste simples. Se não conectar, pule a parte B e me avise.
1. Busque 4 candidatos de padre ou entidade (Poly Haven, Sketchfab, Quaternius, Kenney etc.). Para cada um mostre captura, quantidade de polígonos, licença, autor e link. Descarte qualquer um com ND ou NC. PARE AQUI e me deixe escolher (cole as capturas no relatório).
2. Com o escolhido: no Blender, reduza para 20 a 40 mil polígonos, ajuste proporções e materiais (pele, roupa rasgada, olhos), textura de no máximo 2048 px, e exporte .glb para o jogo.
3. Animações (idle, andar, correr, atacar, atordoado): use as do próprio modelo ou Mixamo/CC0. Se faltar alguma, diga qual.
4. No Godot, troque o visual do padre mantendo o comportamento, colisões e sons (o padre atual é montado por código em ghost.gd/padre_monstro.gd). Mantenha o modelo antigo como plano B até o novo estar testado.
5. Meça o FPS (qualidade Baixo e Alto) antes e depois, nos mesmos lugares da rodada 8, e me diga o custo.
6. Compare o visual retrô (PS1) e o normal (sem o filtro de pixel e de tremor de vértice) no padre e no mapa, com capturas lado a lado, e me diga qual fica melhor e quanto custa de FPS. Não apague o modo retrô: deixe como opção nas configurações.

## Parte C: itens da rodada 8 que ficaram
- A estrada nos 2 primeiros minutos é escura demais: um pouco de luz (lua mais forte ou um poste perto da van), sem estragar o clima.
- A "Dica" de 4 linhas cobre a cena por 9 s: encurte ou mova para o rodapé.
- O inventário aparece por cima do papel do bilhete: esconda com o bilhete aberto.

## Devolva
Hash do HEAD e resultado dos testes; capturas dos candidatos de monstro (antes de continuar a parte B); FPS antes e depois; o que ajustou no equilíbrio da lanterna; commits; problemas de lógica ou rede com passos para reproduzir; novo zip em build_teste\dedetizadora-teste-v0.1-<hash>.zip com o hash conferido no exe.
