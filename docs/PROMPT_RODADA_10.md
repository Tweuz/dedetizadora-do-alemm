# Rodada 10 (Claude Code): o que o Mateus achou jogando

Antes: git pull origin claude/jogo-completo (HEAD com o padre descendo aos subsolos e o grito ambiente), apagar .godot. Sem instalar nada novo. Só CC0 ou CC BY com crédito em assets/LICENCAS.md. Sem amend/rebase. Commits pequenos, testes antes de cada um. Lógica/rede grande: anote como reproduzir.
Faça jogando com tela, tire capturas antes e depois de cada item e me mande.

O Mateus jogou e disse (em ordem de importância):

## 1) Monstro (a maior queixa)
Ele acha o padre feio, o andar estranho e sem medo. Quer:
- DUAS FORMAS. Começo: um padre queimado SENTADO no banco da capela, com cara de padre (batina rasgada e chamuscada, pele carbonizada, parte do corpo queimada, rosto e olhos fundos), quieto e humano. Quando fazem o primeiro puzzle e ele acorda: ANIMAÇÃO DE TRANSFORMAÇÃO (levanta, o corpo cresce e estala, os olhos afundam, ele grita de boca bem aberta). Depois fica na forma de monstro e persegue.
- O andar do monstro atual não combina e não dá medo: trocar por outro (arrastado, desajeitado, torto, parando e virando a cabeça; correr com o corpo inclinado). Quando grita, abre a boca grande.
- A história do jogo: é o Padre Eugênio, que no incêndio da capela salvou os objetos da igreja e deixou as pessoas morrerem. Por isso o modelo deve ser um PADRE/MONGE humano queimado, não o Wendigo (o Wendigo não combina). Se já baixou o Wendigo, deixe de lado.
- Procure na API do Sketchfab (só CC0/CC BY, sem ND/NC, sem personagem de jogo ou filme): burned priest, charred monk, burnt zombie priest, scorched monk, fire victim, charred corpse robe. Prefira modelo com rig humanoide (Mixamo anima). Traga 4 candidatos com captura, autor, licença, polígonos e rig. PARE e deixe o Mateus escolher (ele baixa o arquivo no Sketchfab logado e põe em Documentos\jogo\modelos\<nome>\).
- Plano B se nenhum for bom: pegar um padre/monge humano com rig e "queimar" no Blender (material de carvão, rasgos, partes expostas, olhos brilhando).
- Meça o FPS antes e depois no PC fraco.

## 2) Olhos nas árvores
Hoje (scripts/olhos_espiando.gd) aparece o corpo todo, branco, com olhos vermelhos brilhando muito, nas árvores perto da estrada. Ele quer:
- SÓ OS OLHOS e as MÃOS (dedos na casca). Sem corpo, sem cabeça visível.
- Olhos sem aquele brilho todo (menos intensos, menores).
- Nas árvores MAIS LONGE de onde o jogador passa (não nas da beira da estrada). Quanto mais longe e escondido, melhor.
- Quando o jogador VIRA para olhar na direção deles, eles SOMEM (só para sentir que algo observa). Podem reaparecer depois em outra árvore fora de vista.
- Atualize o CLAUDE.md (a seção diz que "nunca somem"; agora somem ao serem olhados).

## 3) Gráfico mais realista (mas que rode em PC fraco)
O Mateus mudou de ideia: acha o visual retrô feio e quer gráfico MAIS REALISTA para dar mais medo, ainda otimizado. A opção "Visual retrô" nas configurações já existe: deixe o NORMAL como padrão e melhore o normal (iluminação, sombras suaves, névoa, ambient occlusion, bloom discreto, texturas melhores, materiais com rugosidade), com as opções Baixo/Médio/Alto cortando o que for pesado. Meça o FPS em Baixo (PC fraco, Ryzen 5700U) e Alto. Não apague o retrô.

## 4) Bugs vistos nas capturas
- Um poste com lanterna NO MEIO da escada do subsolo (ocupa os degraus). Tire ou mova para o lado.
- Ao descer a escada o jogo TRAVOU e depois voltou. Reproduza com o frame time (F3 ou profiler) e ache a causa (compilação de shader? navmesh rebake ao abrir a grade? colisor?). O rebake da navegação roda ao abrir a grade (puzzles_mundo._rebake) e pode ser o culpado: se for, faça em segundo plano.
- Na entrada: as "tochas" de cada lado do portão parecem ovos/balões marrons (cabeça redonda em cima de um cabo fino) e há um tapete vermelho em losango e uma bacia de pedra com chão vermelho que o Mateus não entendeu. Diga o que cada coisa é e, se não fizer sentido, melhore (tocha de verdade com chama, brasa) ou tire.

## 5) Salas vazias
As salas do subsolo (1º e 2º) estão vazias: "só uma carta". Encha com coisas de ambientação sem atrapalhar o caminho: túmulos/ossários, caixões, estantes caídas, caixas, barris, teias, velas, ossos, correntes, manchas de sangue, cadeiras quebradas, esqueletos, nichos na parede. Cada sala com um tema (ossário, sala de tortura, arquivo da igreja, depósito). Mantenha a navegação do padre livre (ele precisa passar) e o FPS bom (use malhas únicas e poucas luzes).

## 6) Puzzles
O Mateus achou os puzzles "ruins e parecidos" (quase todos são código/sequência). NÃO mexa na lógica agora. Jogue todos e me diga: o que é repetitivo, o que não ficou claro, quanto tempo cada um leva, e proponha 3 ideias de puzzles diferentes (ex.: luz/sombra com a lanterna, ouvir um som e achar a origem, levar um objeto a um lugar com o padre perto, espelhos, fios). Eu implemento depois que ele escolher.

## 7) Padre mais assustador
O padre deve gritar às vezes do nada (já coloquei: _vigiar_grito_ambiente em ghost.gd, a cada 30-140 s conforme a dificuldade). Veja se o som e o volume funcionam bem e se precisa de grito diferente do de perseguição (grave, longe, ecoando). Veja também se agora ele desce aos subsolos atrás de quem está lá (_jogador_no_fundo).

## Devolva
Hash do HEAD, resultado dos testes, capturas antes/depois de cada item, FPS antes/depois em Baixo e Alto, os 4 candidatos de monstro (pare ali), o que descobriu do travamento da escada, as 3 ideias de puzzle, e novo zip em build_teste.
