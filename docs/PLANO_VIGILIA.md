# Plano completo — Vigília (nome provisório)

Versão 1 para o Mateus revisar. Nada aqui está fechado: a gente ajusta e só depois vira prompt pro Claude Code.
Complementa o docs/NOVO_JOGO_VIGILIA.md (resumo da ideia).

## 1. Pilares (o que não pode faltar)
1. Medo vem de ESPERAR, não de ver. Mais som, escuro e silêncio; menos monstro na tela.
2. Cada partida é diferente (chamados, eventos e regra da noite sorteados).
3. Partida curta (15-20 min) e fácil de entender em 30 segundos.
4. Jogável sozinho (você não tem com quem jogar; precisa testar e se divertir solo) e em grupo de até 4.
5. Barato de fazer com ferramentas grátis: poucos modelos bons, muita luz/som/código.

## 2. Loop da partida
1. Lobby: escolhe noite/dificuldade, compra equipamento (pilhas, lanterna melhor), pronto.
2. Começa 0h: todos na entrada do velório. Só a luz de vela e a lanterna.
3. A cada ~3 min toca o sino (1h, 2h... 6h) e surge um CHAMADO (uma luz acende / som vem de um cômodo). Cumprir o chamado dá "tempo de graça" (o relógio avança) e dinheiro.
4. Entre chamados: explorar, achar pilhas, chaves, itens; se esconder; fugir.
5. Se o chamado não é cumprido a tempo, o Caçador fica mais agressivo e a casa piora (luzes caem).
6. 6h: amanhece. Vitória. Pontuação, dinheiro, desbloqueios. Morreu todo mundo: perde parte do dinheiro.

Solo: 1 chamado de cada vez, Caçador mais lento. 4 jogadores: 2 chamados ao mesmo tempo (obriga a se separar, que é onde dá medo).

## 3. Chamados (as tarefas) — reaproveitam o que já existe
Todos têm: lugar, tarefa curta (30-90 s), risco e som próprio.
1. Velas da capela na ordem certa (puzzle de velas atual).
2. Melodia do sino (puzzle do sino/retratos atual).
3. Espelhos (alinhar a luz — puzzle atual).
4. Procissão da vela (levar a vela acesa até o altar sem apagar — atual).
5. Fusíveis: religar a luz no porão (a luz volta só por um tempo).
6. Rezar no altar: segurar interagir enquanto NÃO olha pra trás (se olhar, o Observador está lá).
7. Rádio: sintonizar uma estação com chiado e anotar o número (o código abre o cofre).
8. Caixão: achar a chave do caixão e pegar o objeto do morto.
9. Bonecas/fotos: colocar as fotos nas molduras certas (já tem "retratos").
10. Água benta: encher o frasco no poço e levar sem correr (se correr, derrama).
11. Resgate: amigo preso na jaula (já existe) vira um chamado de grupo.
12. Cozinha/sacristia: achar o objeto pelo som (tic-tac, chiado), sem lanterna.
Cada noite sorteia 6 (solo) de uma lista de 12. Depois dá pra adicionar mais sem mexer na estrutura.

## 4. Monstros
### Caçador (padre atual, reformulado)
- Patrulha lenta, ouve passos e a lanterna, procura esconderijos, tem stamina. Já existe a IA; muda o jeito de aparecer: poucas vezes, quase sempre de relance.
- Novo: "teatro de ameaça": antes de atacar, ele pode parar, virar o rosto e andar devagar (assusta mais do que correr direto).
### Observador (novo)
- Aparece parado onde você NÃO olha (fundo do corredor, atrás de você, na janela, no espelho).
- A cabeça gira devagar até você; ele não corre nem ataca. Some se você olhar direto por ~2 s ou se acender a luz forte.
- Cada vez que você demora a notar ele, a "tensão" sobe e o Caçador fica mais perto.
- Caso especial do Mateus: terminar o chamado, virar, e ele estar lá encarando e falando baixinho uma frase curta.
### Ideias para depois (não entram na fase 1)
- A Voz: imita o som de um amigo chamando de outro cômodo (chamado falso).
- A Noiva do espelho: só se move quando o espelho dela está virado pra você.
- Um terceiro monstro só nas noites mais difíceis.

## 5. Diretor de medo (ideia minha, é o que mais ajuda)
Um sistema de código que controla o ritmo, como em Left 4 Dead:
- Mede a "tensão" de cada jogador (perto do monstro, no escuro, sozinho, parado olhando pra algo).
- Se a tensão está alta há tempo demais, dá uma pausa (silêncio e clima). Se está baixa há muito, solta um susto.
- Evita dois sustos grandes seguidos; garante pelo menos um momento de pavor "lento" por noite.
- Dá pra regular por dificuldade e testar sem ninguém: o diretor registra o ritmo da partida em um arquivo.
Assim o jogo fica imprevisível sem precisar de scripts de susto fixos.

## 6. Eventos e sustos (baralho)
- Menores: luz piscando, porta rangendo, passos no andar de cima, rádio ligando sozinho, sussurro sem palavras, objeto caindo.
- Médios: porta abre e fecha, vulto passa na janela, vela apaga, retrato muda de lugar, o espelho mostra o Observador.
- Grandes: Observador atrás de você, apagão com o Caçador ao lado, chamado falso, o amigo desaparece.
Regras: no máximo 1 grande a cada 2-3 min; nunca no primeiro minuto; cada evento só uma vez por noite (menos os menores).

## 7. Regra da noite (ideia minha)
Cada noite tem 1 regra sorteada escrita num cartaz na entrada (e o jogador descobre o castigo errando). Exemplos:
- "Não corra no corredor."
- "Se ouvir seu nome, não responda."
- "Nunca fique de costas pra porta da capela."
- "Mantenha a vela acesa."
Dá variedade, vira "conhecimento do jogo" (como Phasmophobia) e é fácil de programar com o diretor.

## 8. Progressão e variedade (pra não ficar enjoativo)
- Dinheiro por noite → loja entre partidas: pilhas, lanterna com mais alcance, sapato silencioso, cruz (afasta o Observador 1x), vela longa, mapa.
- Modificadores de noite: neblina, sem lanterna forte, Caçador rápido, chamados mais curtos, só velas.
- Dificuldade sobe sozinha em 5 noites seguidas ("a semana de vigília"), ou modo "uma noite" livre.
- Conquistas internas leves (zerar sem se esconder, noite sem usar lanterna).
Não precisa de tudo na fase 1.

## 9. Mapa
- Casa de velório de 3 níveis (térreo: capela, entrada, sala do caixão, cozinha; andar de cima: quartos, biblioteca; porão: cripta, caldeira) + jardim pequeno.
- Poucos cômodos, MUITO detalhe (móveis, sujeira, teias, flores, retratos) em vez do cemitério gigante e vazio.
- Portas trancadas e atalhos que abrem durante a noite (para a casa "mudar" ao longo da partida).
- Reaproveitar: subsolo atual, esconderijos e pentagrama como cripta final.
- Chamados em salas diferentes a cada noite, e alguns objetos mudam de lugar (sorteio).

## 10. Visual (CC) — barato e com cara de jogo bom
- Iluminação: luz quase toda da lanterna e de poucas velas/abajures; LightmapGI assado nos cômodos (bonito e leve em PC fraco).
- Neblina baixa com custo baixo (não usar volumétrica pesada no Médio/Baixo).
- Pós-processamento leve: granulado de filme, vinheta, aberração leve ao se assustar, desfoque de movimento fraco; tudo com opção de desligar.
- Estilo: realista sujo OU retrô PS1 (pixel, baixa resolução, tremido de vértice). O PS1 é muito popular em terror indie, esconde modelos simples e roda em qualquer PC. A decidir (item 16).
- Materiais CC0 (ambientCG / Poly Haven), props de Kenney/Quaternius; sempre registrar em assets/LICENCAS.md.
- Monstros: iluminados só por trás ou de lado, com luz pouca. Modelos gerados por IA ficam melhores assim.

## 11. Áudio (peso 40% do medo)
- Ambiência em camadas: vento, madeira estalando, goteiras, coração distante, tudo posicionado em 3D.
- Música só quando a tensão sobe (camadas somando, sem melodia) + silêncios longos.
- Sons do Observador: nenhum quando aparece (o susto é o silêncio); só um tom grave quando você percebe ele.
- Sino das horas e relógio. Sussurros processados (sem palavras).
- Batimento do jogador sobe com a tensão (já há respiração).

## 12. Voz
Menos falas. O Caçador quase não fala; o Observador fala UMA frase curta por noite (sussurro processado). O nome do jogador, uma vez.
Opções: sussurros sem texto; vozes CC0; você ou amigos gravando uma vez (processado). A voz atual da IA fica só como reserva.

## 13. Rede, co-op e solo
- Servidor manda em tudo (como hoje). Novo: o diretor de medo e o relógio da noite rodam só no servidor.
- Jogador morto vira espectador e pode ser resgatado em chamado de resgate (jaula) para não ficar parado.
- Modo solo completo (sem precisar de amigo) e bots simples só para testes.
- Chat de voz: no começo, Discord/Steam. Voz de proximidade no jogo fica para depois (é trabalhoso).

## 14. Nome e identidade
Opções: Vigília, Até o Amanhecer, Relicário, Os Que Ficam. Escolher depois de jogar a fatia. Conferir se o nome existe na Steam.
Trocar nome em: menu, créditos, project.godot, loja_steam/, CLAUDE.md, ícone.

## 15. Etapas (quem faz o quê)
Fase 0 — limpeza (eu, 1 dia): congelar a história antiga em uma pasta "legado" (nada é apagado), criar o menu "Nova noite".
Fase 1 — fatia jogável (1 a 2 semanas):
- Eu: relógio da noite e badaladas, sorteio de chamados, diretor de medo v1, Observador (lógica), regra da noite v1, solo, testes.
- CC: casa pequena (térreo+porão), luz assada + neblina + granulado, 3 chamados com cara boa, Observador (modelo e olhar), sons de ambiência.
- Critério: 1 noite de ~10 min, solo e em 2 pessoas, que você acha assustadora e quer repetir.
Fase 2 — conteúdo (2 a 3 semanas): 12 chamados, mais salas, eventos, loja entre partidas, trocar o monstro, mais som.
Fase 3 — polimento: menu, tela de morte/final novo, desempenho em PC fraco, localização EN, nome final.
Fase 4 — Steam: licenças, declaração de IA, trailer, página.
Teste a cada fase: relatório automático (diretor, tempo, bugs) e sessão com 2-3 amigos.

## 16. Decisões (respondidas pelo Mateus em 29/12)
1. Estilo visual: realista sujo ou retrô PS1?
2. Mapa: 1 casa só (térreo+andar+porão) como acima, ou manter algo do cemitério?
3. Observador: gostou da ideia de encarar e sumir se olhar? Alguma mudança?
4. Voz: tirar quase toda a fala, ou manter alguma do padre?
5. Dinheiro/loja já na fase 1 ou só na 2?
6. A história antiga (diário, puzzles em cadeia, final) vira "modo história" separado ou sai de vez?

## 17. Riscos
- Escopo: por isso a fatia da fase 1 vem antes de tudo.
- Visual não sair como o Mateus quer: testar luz e o monstro CEDO (primeira semana).
- Monstro IA ainda ficar feio: reservar tempo pra trocar de modelo/animação.
- Rede: chamados simultâneos no servidor precisam de testes (eu faço).

## 18. Decisões tomadas
1. Visual: realista sujo primeiro. O estilo PS1 fica como teste depois (por isso o visual deve ser feito com um shader/filtro final que dê pra ligar e desligar, não misturado nos materiais).
2. Mapa: casa de velório com quintal (térreo, andar de cima, porão, quintal pequeno). Não é mais o cemitério grande.
3. Observador: encara, some DEVAGAR (vai ficando transparente/escuro), e só quando some por completo as luzes piscam. Ou seja, a pessoa está olhando, nada pisca, ele some, e aí piscam. (Isso evita o jogador achar que o susto foi só a luz.)
4. Voz: o monstro fala pouquíssimo, com as vozes que já temos. Não buscar vozes novas agora.
5. História antiga: ver seção 19 (proposta).
6. Tem que haver um MOTIVO para a noite. Ver seção 19.

## 19. Motivo da partida (história) — proposta para o Mateus aprovar
Premissa: vocês são VELADORES contratados por uma família para fazer a vigília de um defunto numa casa de velório. A regra antiga é: o corpo nunca pode ficar sem alguém acordado até o amanhecer, senão "ele se levanta".
- O sino toca a cada hora porque o morto "chama" e vocês precisam fazer o rito daquela hora (os chamados). Cada chamado é um rito para manter o espírito em paz.
- O Observador é o próprio morto, que quer ser visto e velado; se ninguém olha, ele chega mais perto. Por isso ele some quando você o encara.
- O Caçador é o padre que falhou no rito décadas atrás e ficou preso na casa. Ele quer completar o rito com um vivo. (Reaproveita o padre/pentagrama atuais.)
- Por que voltar noite após noite: a família paga bem e a cada noite vocês acham um pedaço da verdade (bilhete, foto, gravação) sobre quem era o morto e o que o padre fez. Na 5ª noite (a "semana de vigília") o final revela tudo e vocês escolhem: quebrar o ciclo (como o final atual) ou fugir com o dinheiro.
- Resposta ao ponto 5: a história antiga NÃO vira modo separado, ela é absorvida. Os bilhetes e a cutscene final viram as "pistas" das noites. Os puzzles viram chamados. O diário e o pentagrama viram o final da semana. Assim nada se perde.
- Cada noite sorteada tem: o morto (nome/foto diferente), 1 pista nova, 1 regra da noite.

## 20. Contrato entre mim e o Claude Code (para não conflitar)
O CC constrói a CASA como cena nova (scenes/casa_velorio.tscn) e marca lugares com Marker3D nos grupos abaixo; eu leio esses grupos pela lógica da noite:
- spawn_jogador (4), chamado_<tipo> (ex.: chamado_velas, chamado_fusiveis, chamado_radio...), ponto_observador (vários, com boa linha de visão), esconderijo (armários/camas), ponto_item (pilhas, chaves), rota_cacador (pontos de patrulha), luz_piscar (grupo das luzes que piscam).
- O CC NÃO mexe em historia.gd, ghost.gd, player.gd nem na rede. Eu NÃO mexo em visual.
