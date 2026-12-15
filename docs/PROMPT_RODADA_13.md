# Rodada 13 — para o Claude Code (só o que precisa de tela)

`git pull origin claude/jogo-completo`, apague `.godot`, `godot --headless --import`. Um commit por item, push no fim, português curto.

O Mateus reclama há tempo de: (1) não ver o corpo/skin do próprio personagem, (2) respiração de cansaço estranha, (3) o personagem andar sempre do mesmo jeito.
Eu (navegador) mexi na lógica e não consigo ver a tela. Você confere e ajusta.

## 1. Corpo do próprio jogador (scripts/corpo_jogador.gd)
Antes o dono NÃO via o corpo (só a sombra da cápsula, por isso ele via uma silhueta escura no chão). Agora `PROPRIO_VISIVEL = true`: vê o corpo do pescoço pra baixo
(cabeça e máscara escondidas, boneco recuado `PROPRIO_RECUO` = 0,2 m, animação ligada pela velocidade).
- Olhe pra baixo andando, correndo, agachando e parado: o peito/ombros não podem cortar a câmera nem aparecer "dentro" da tela. Ajuste `PROPRIO_RECUO`,
  o `near` da câmera, ou esconda o tronco de cima se precisar. Braços e pernas devem aparecer naturalmente.
- Lanterna/item na mão em primeira pessoa são do player (não do corpo): confira que não aparece uma lanterna duplicada.
- Se não ficar bom de jeito nenhum, `PROPRIO_VISIVEL = false` volta ao antigo, mas me diga o motivo.

## 2. Respiração de cansaço
Troquei `audio/efeitos/ofegante.ogg` por uma respiração nova (2 respirações de 1,6 s em loop: inspira curto e fraco, expira longo e forte; script `tools/gerar_ofegante.py`).
O antigo era chiado agudo em pulsos. Ouça no jogo (zerar a stamina) e me diga se parece respiração. Se ainda estiver ruim, ajuste/grave outro (CC0 do Freesound, anote em `assets/LICENCAS.md`).
O volume e a entrada/saída estão em `ui/stamina_hud.gd` (`_sensacao`).

## 3. Andar variado (corpo_jogador.gd, vale para os outros jogadores também)
Agora: de costas toca a passada ao contrário, de lado inclina o corpo, agachado andando acompanha a velocidade, cansado (`cansado_vis`, sincronizado) fica corcunda, cabeça caída,
passada mais lenta e peito subindo rápido. A animação base ainda é a do Kenney (walk/sprint/idle/crouch), dura e igual.
- Veja se está natural. O ideal é trocar por animações melhores: Mixamo (grátis, uso comercial em jogo permitido; exige conta Adobe do Mateus): "Walking", "Running",
  "Sneaking/Crouch walk", "Walk backwards", "Strafe left/right", "Tired walk / Injured walk", "Idle". Reaproveite o esqueleto do `character-keeper.glb` (retarget) ou troque o modelo por um
  humanoide do Mixamo com o macacão + máscara. Faça só se couber; anote a licença.
## 4. Textura do chão com sombra
Print do Mateus: chão de terra muito granulado/ondulado com um papel em cima ("NÃO ..."), onde se via a silhueta escura. Veja onde é (qual material/normal map do chão do cemitério?)
e suavize o relevo se estiver exagerado.
