# Plano: mapa maior + 2º subsolo + 9 puzzles (decidido com o Mateus em 06/12/2026)

Feedback do primeiro teste solo: o cemitério em cima é pequeno (pega a chave e já dá de cara com o portão), bilhetes colados,
poucos puzzles. Decisões: cemitério maior + 2º subsolo grande; 9 puzzles no total (hoje são 5: velas, retratos, alavancas, cofre, caixa)
para achar os 5 pertences; o portão de entrada deixa de ter chave.

## Já feito (4f432ac, 078cf85)
- Menu: JOGAR SOLO / JOGAR EM GRUPO; solo: jaula solta em 20 s, +10 s de folga depois das velas.
- Padre levanta 30/20/6 s (Casual/Médio/Pesadelo) depois das velas e vai até onde o jogador ESTAVA.
- Configurações valem ao vivo (sombras, brilho, efeitos); volume com curva; tela cheia por padrão.
- Bilhetes de cima em postes longe uns dos outros (±38 de largura, 12,-62).

## Fazer (Claude do navegador, em etapas, cada uma com teste)
1. [FEITO] Cemitério maior (x ±76, z -150..35; 260 túmulos, 100 árvores, 48 pontos de item, 25 pontos de patrulha novos; teste tests/mapa_grande.gd). Antes: subir `oeste_x/leste_x/norte_z/sul_z` em mapa_expansao.gd, deslocar capela/casas/cripta/galpão, refazer
   perímetro e navmesh; `_pontos_de_item_novos` e postes acompanham. Teste de navegação do padre nas pontas.
2. [NÃO PRECISA] O portão de entrada já abre sem chave. O que prende é a grade do subsolo (chave no altar): fica.
3. [FEITO] 2º subsolo (nível y -7): escada a partir da sala do pentagrama, 4 salas, puzzle dos fusíveis (abre a cela do 5º pertence).
4. 4 puzzles novos (ideias): fusíveis/quadro de luz (religa a luz do subsolo 2), sino da capela (3 badaladas
   na ordem dos túmulos), espelhos/relógio (hora do bilhete), lápides com símbolos. Cada um dá uma pista ou um pertence.
5. Bilhetes e pools (SPOTS, NOTAS_CIMA/BAIXO) para os 9 puzzles; atualizar dicas do `_proxima_dica`.
6. Teste solo completo (headless) e depois com o amigo.

## Fazer (Claude Code, no PC)
Olhos nas árvores, gráfico PS1 menos borrado/cinza, susto, voz, skin/animação, texturas, travada ao fechar o portão.
Texturas e luz do cemitério/2º subsolo depois que eu terminar a geometria.

## Atualização (06/12, noite)
- [FEITO] 4 SELOS: construções nas pontas (SEQ_POS em historia.gd: (-58,-110), (58,-110), (-62,-60), (62,-60)), cada uma com 4 peças
  (cordas de sino, pedras, lápides, espelhos) tocadas numa ordem sorteada; 4 bilhetes (n_h_seq_N) espalhados; com os 4 acesos aparece o
  pertence 5 na cela do 2º subsolo (precisa dos 4 selos + fusíveis). Total de puzzles: 5 antigos + 4 selos = 9. Teste: tests/selos.gd.
- Visual dos selos é provisório (pedra + peças simples): Claude Code pode texturizar/ornamentar (puzzles_mundo.gd `_construir_selos`).
- [FEITO] casas longe da entrada (scripts/casas.gd) e 2º subsolo (scripts/subsolo2.gd).
