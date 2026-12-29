# Rodada 17 — Testar a Vigília (solo e em grupo) e achar bugs

Antes: `git pull origin claude/jogo-completo`, apague `.godot`, `godot --headless --import`.
Leia o fim do CLAUDE.md (seções "Vigília: lógica da noite" e "Vigília jogável") e docs/PLANO_VIGILIA.md.
Objetivo: jogar/simular a Vigília como um jogador de verdade, SOZINHO e COM 2, 3 e 4 JOGADORES, e achar bugs antes do Mateus jogar.
Ele não tem com quem testar, então você faz o papel dos jogadores. Um commit por bug corrigido. Pode corrigir em qualquer arquivo, mas conserte só o bug (sem mudar o design); se for grande, anote no relatório em vez de refatorar. Relatório em docs/RELATORIO_RODADA_17.md.

Como abrir a noite: menu "NOVA NOITE (VIGÍLIA) SOLO/EM GRUPO", ou `godot -- --noite`. Tests de exemplo: tests/noite_casa.gd e o par tests/mp_casa_host.gd + tests/mp_casa_client.gd (copie e estenda).

## 1. Solo (uma noite inteira, com tela se der; se não, simulada)
- Rode uma noite do começo ao fim (use `escala_tempo` do nó Noite para acelerar, ex.: 6). Confira: carregamento, nascer no hall, padre acordar na 1ª badalada, 5 chamados nascerem, amanhecer e a tela AMANHECEU, e os botões dela (jogar de novo recomeça a NOITE e não a história antiga; menu; sair).
- Cada chamado: velas (3), rezar (8 s, olhar pra trás), água (poço -> altar sem correr). Dá para cumprir de verdade andando até lá? Os objetos estão visíveis, no lugar certo, dentro da casa (não dentro de parede/móvel)? O texto do aviso e o relógio no canto estão legíveis?
- O padre: acorda, anda, abre portas, sobe e desce escadas, te pega, a jaula/tela de morte funcionam na casa? Ele trava em algum lugar (faça ele ficar parado >10 s e registre onde)? Esconderijos da casa (grupo `esconderijo`) funcionam, ou os esconderijos antigos (esc_N) deixaram de existir? Se deixaram, diga e proponha o que fazer.
- Lanterna e pilhas: dá para achar pilhas na casa? Estão em cima de móveis alcançáveis, a menos de 1,8 m de altura?
- Observador: aparece atrás depois de um chamado e some quando olha? As luzes piscam só depois que ele some? Ele aparece dentro de parede ou no chão errado?
- Regra da noite: "não corra" faz barulho de verdade? O aviso da regra aparece no começo?
- Morrer: tela de morte, e "jogar de novo" volta para a Vigília.

## 2. Em grupo (2, 3 e 4 jogadores, vários processos)
- Host + 1, host + 2, host + 3 clientes. Todos nascem em pontos diferentes do hall (4 spawns)?
- Todos veem os mesmos chamados, a mesma casa, o mesmo Observador (só para quem foi o alvo?) e o mesmo padre. Portas abertas por um aparecem para os outros?
- Com 3+ jogadores nascem 2 chamados por hora. Dá certo? Os dois cabem na tela do relógio?
- Cliente que entra com a partida em andamento (1h, 2h...). Cliente que sai no meio (o chamado dele, a água que ele carregava, o Observador mirando nele). Host que sai.
- Dois jogadores pedem o mesmo objeto ao mesmo tempo (velas, poço). Um morto pede algo.
- Um morto vira espectador e a noite continua? Todos mortos: tela de morte para todos?
- Latência: rode com atraso simulado (se tiver como, `tc` ou um sleep no RPC) e veja se os chamados não ficam presos.
- Carregamento do cliente: o servidor espera o cliente montar a casa (~7 s). Se o cliente demorar mais, desconecta? Registre o tempo.

## 3. Estabilidade
- Soak: 30 min simulados (escala 10) em solo e em 3 jogadores sem travar nem vazar memória (veja o contador de objetos/nós a cada 5 min).
- Erros no log (SCRIPT ERROR, ERROR:) durante tudo isso: liste e conserte.
- FPS na casa durante a partida de verdade (com padre, luzes, Observador e 3 jogadores), em Baixo/Médio/Alto.
- Rode todos os testes existentes (tests/*.gd) e o par mp_* e diga os que falham (o `pausa_voltar_menu` já falhava antes).

## 4. Relatório
Em docs/RELATORIO_RODADA_17.md: o que testou, o que quebrou (com passos para repetir), o que consertou (commit), o que ficou sem conserto e por quê, e uma lista das 10 coisas que mais atrapalham a diversão/medo (na sua opinião de quem acabou de jogar), em ordem. Se algo só dá para avaliar com som e olho humano, diga que precisa do Mateus e o que olhar.
