# Vigília (nome provisório) — reformulação do jogo

Terror co-op (1 a 4 jogadores). Inspiração: Devour, Phasmophobia e os jogos de Roblox de "chamados" (atender chamado, fazer a tarefa, fugir).
Regra do projeto: nada de recomeçar do zero. Rede, esconderijos, stamina, lanterna/pilha, IA do monstro, jaulas, itens e testes continuam.

## A ideia em uma frase
Vocês passam uma noite num velório assombrado. A cada hora o sino chama alguém a um lugar da casa; vocês fazem a tarefa antes que ele chegue, e sobrevivem até o amanhecer.

## Como é uma partida (15 a 20 min)
- A noite tem 6 "badaladas" (1h a 6h). A cada badalada nasce um CHAMADO: um lugar acende uma luz ou toca um som, e vocês têm que ir lá e fazer uma tarefa curta.
- As tarefas vêm de um sorteio (não são sempre as mesmas, não têm bilhete): ordem das velas, melodia do sino, espelhos, fusíveis, levar a vela sem apagar, rezar no altar sem olhar pra trás, achar a chave, etc. Os puzzles que já existem viram esse sorteio.
- Entre os chamados há tensão e eventos aleatórios (baralho de eventos): luz apaga, porta bate, sussurro com o nome, rádio chiando, o espelho mostra algo, o Observador aparece.
- Amanheceu (6ª badalada feita): vitória. Todos mortos/presos: derrota e jogar de novo.
- Cada noite sorteia a casa/andar, os chamados e os eventos; cada dificuldade aperta o tempo.

## Os dois monstros (isso é o que dá o medo)
1. O CAÇADOR (o padre/monstro de hoje): persegue, tem stamina, acha esconderijo. Aparece pouco: o jogador deve ouvir muito mais do que ver.
2. O OBSERVADOR (novo): um vulto parado que só ENCARA. Aparece onde você não está olhando (atrás de você ao terminar uma tarefa, no fim do corredor, na janela).
   A cabeça vira devagar até você. Some quando você olha direto por 2 s ou vira o rosto. Não ataca: aumenta o medo e, se você ignora, chama o Caçador.
   Já existe a lógica dos "olhos que somem quando você olha" (olhos_espiando.gd) para reaproveitar.

## Sustos (cardápio, usar com moderação e em ritmo variado)
silêncio longo e depois barulho; Observador atrás de você após terminar uma tarefa; chamado falso (nada lá, e o Caçador do outro lado); luz que apaga com o monstro ao lado;
porta que abre sozinha; sussurro do seu nome (uma vez por partida); cabeça do Observador girando; reflexo no espelho; amigo preso na jaula chamando.
Regra: no máximo um susto "grande" a cada 2-3 minutos. O resto é clima.

## Visual (o que mais incomoda o Mateus)
- MENOS MAPA, MAIS DETALHE: trocar o cemitério enorme e vazio por uma casa de velório densa (capela, sala do caixão, sacristia, cozinha, porão, cripta), com móveis, sujeira, objetos, e 1 jardim pequeno.
- Escuro de verdade: a lanterna é quase toda a luz; neblina baixa; luzes pequenas e quentes de vela/abajur com sombra; granulado leve e profundidade de campo discreta.
- Materiais PBR de ambientCG/Poly Haven (CC0), props de Kenney/Quaternius/Sketchfab CC0 e ajustados; nada de brilho exagerado.
- O monstro aparece pouco e de longe/meio escondido. Modelos feitos por IA ficam melhores com pouca luz e movimento curto.

## Monstro: rosto, andar, olhar (pedido do Mateus)
- Olhar: o modelo vira a cabeça e os olhos para o jogador por código (LookAtModifier3D no osso da cabeça), mesmo parado; pausas e "estalos" na virada.
- Andar: poucas animações bem escolhidas (parado encarando, andar lento arrastando, correr); o Caçador não é rápido na maior parte do tempo, só na perseguição.
- Se o modelo atual não convencer, trocar por um humanoide de um banco com licença que permite vender (anotar em assets/LICENCAS.md).

## Voz (incomoda o Mateus)
Menos fala. O monstro quase não fala: respiração, sussurros processados, uma melodia/caixa de música, o sino. Frase com o nome do jogador só uma vez por partida (sussurro bem processado).
Se a voz de IA continuar ruim, trocar por: sussurros sem palavras, vozes de áudio livre (CC0), ou o próprio Mateus/amigos sussurrando uma vez e processar.

## O que sai / fica / muda
- Fica: rede, esconderijos, stamina, lanterna, pilhas, IA, jaulas, itens, tela de morte, finais, testes.
- Muda: história linear vira noite com chamados sorteados; mapa grande vira casa densa; bilhetes viram pistas dentro das tarefas.
- Sai (ou fica para depois): cemitério grande vazio, corrente fixa de 10 puzzles, diário/cutscene longa (o final vira o amanhecer).
- Nome e identidade (menu, ícone, loja, créditos) mudam no fim. Conferir se o nome já existe na Steam antes de usar.

## Etapas
1. Protótipo de 1 a 2 semanas (a "fatia"): 1 casa pequena e bonita, 3 chamados, o Observador, o Caçador, 3 badaladas. Testar com amigos de verdade e ver se é divertido.
2. Se divertir: 6 chamados, mais tarefas e eventos, mais salas, trocar o monstro, trilha e sons.
3. Só depois: nome definitivo, loja, trailer.

## Divisão
Claude do navegador: lógica (noite, badaladas, chamados sorteados, baralho de eventos, Observador, vitória/derrota, testes em rede).
Claude Code: casa nova (modelagem/ambientação/luz), olhar do monstro, sons, visual e FPS.
