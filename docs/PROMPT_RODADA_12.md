# Rodada 12 — para o Claude Code (PC do Mateus)

`git pull origin claude/jogo-completo`, apague `.godot`, rode `godot --headless --import`. Lógica nova feita no navegador e testada (NÃO reescreva):
leia a seção "Puzzles novos (rodada 12)" do CLAUDE.md. O seu trabalho é visual, som e sensação. Um commit por item, push no fim, português curto.

## 1. Voz do padre em português (OUVIR e avaliar)
As falas agora têm áudio gerado por IA (Kokoro `pm_alex`, Apache 2.0): `audio/voz_padre/fala/*.ogg` (52 arquivos), tocadas em `ghost._voz_fala`.
Ouça dentro do jogo (perseguição, armário, jaula). Se estiver fraca/robótica/baixa, ajuste volume/efeito em `_voz_fala` (volume_db 8) ou me diga o que está ruim.
O áudio não tem o nome do jogador (a legenda tem). Não gere nada novo sem avisar: ver `tools/gerar_vozes.py` e `assets/LICENCAS.md` (Steam: IA pré-gerada).

## 2. Sino e órgão (puzzle que substituiu a ordem dos retratos)
- Capela: o sino (`sino`, hoje um cone de bronze num poste em (-4, 0.2, -41.2)) precisa parecer um SINO de verdade pendurado, com balanço ao tocar
  (o estado `sino_toque` sobe a cada toque; `puzzles_mundo._tocar_sino` toca o som e as 4 notas). Confira se a posição não colide com banco/altar e ajuste.
- Subsolo: os 4 retratos agora são os "tubos do órgão" (cada um toca uma nota). Dê a eles um jeito de parecer um órgão (tubos atrás/ao lado dos quadros, sem trocar os ids
  `retrato_0..3`), e a luz do retrato acesa ao tocar já existe.
- Trocar os sons `nota_0..3.ogg` e `sino.ogg` (síntese simples minha) por sons melhores (sino de igreja, notas de órgão), mesmos nomes de arquivo.

## 3. Espelhos e luz (substituiu os discos da caixa de ferro)
Sala sul do subsolo, 3 espelhos de pé em x 12.6 / 15.0 / 17.4, z -17 (ids `espelho_0..2`; giram 45° por clique; `estado.espelho_i`, `espelhos_alcance`).
- Modelo de espelho de verdade (moldura, pé) e o clique gira com animação suave.
- RAIO DE LUZ: desenhe um feixe fino (emissivo) saindo de uma fonte na parede (ex.: lampião/fresta) até o espelho 0, e de cada espelho acertado ao próximo, e do
  último até a caixa de ferro. Mostre o feixe SÓ até `espelhos_alcance` espelhos acertados (0 = só a fonte até o espelho 0 apagado/fraco; 3 = até a caixa). É o feedback do puzzle.
- Os discos e o botão da caixa de ferro continuam no mundo mas não fazem mais nada: remova/esconda (ids `caixa_d*` e `caixa_ok`) e deixe a caixa como cofre com a porta que abre em `caixa_aberto`.

## 4. Procissão da vela (último passo antes do pentagrama)
Hoje: depois dos 5 pertences (`pentagrama_cheio`), o jogador pega a vela no altar da capela (`ritual_vela`, em (4, 0.2, -41.4)) e leva ao centro do pentagrama
sem correr/esconder; apaga se correr (> 4,8 m/s), esconder, ser pego ou morrer; o servidor avisa pela legenda.
- Quem leva a vela: modelo de vela acesa NA MÃO (use `item_na_mao.gd`/Corpo; todos devem ver) com luz tremida de chama pequena. Quando `estado.ritual_vela` vira 0
  sem ter terminado, mostre a vela apagando (fumaça, som de sopro) e a vela volta ao castiçal do altar.
- Ao completar (`pentagrama_completo`), o efeito do pentagrama que já existe continua.
- Sem tela de morte nova; isso é só visual.

## 5. Revisão geral
Rode: `tests/puzzles_novos.gd`, `tests/esconderijo.gd`, `tests/pentagrama_um_a_um.gd`, `tests/voz_pt.gd`. Jogue o caminho inteiro até o final (retratos → sino, alavancas, caixa → espelhos,
selos, fusíveis, pentagrama, vela, cutscene final) e me diga onde ficou confuso ou quebrou. Anote os FPS no TAREFAS.md.
