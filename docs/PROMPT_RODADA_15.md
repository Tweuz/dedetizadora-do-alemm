# Rodada 15 — testes como se houvesse vários jogadores (para o Claude Code)

O Mateus não tem com quem jogar agora. Você faz o papel dos amigos: roda várias cópias do jogo ao mesmo tempo (um processo por jogador, como em tests/mp_vela.gd,
mp_host.gd, mp_client.gd, mp_spawn_host.gd) e joga/automatiza partidas procurando bug. Não precisa pedir nada a ele. Português curto.

`git pull origin claude/jogo-completo`, apague `.godot`, `godot --headless --import`. Não rode duas baterias de teste ao mesmo tempo (porta de rede).

## 1. Partidas em rede (2, 3 e 4 jogadores), do começo ao fim
Um host e N-1 clientes, cada um andando de verdade (use scripts de "bot" em tests/ que mandam os mesmos pedidos que o jogador: `Historia.pedir`, movimento, E, lanterna).
Jogar a história inteira em cada dificuldade (casual, normal, pesadelo) até a cutscene final e a tela de fim. Registre: travou? ficou impossível de terminar? dessincronizou
(um vê a porta aberta e outro fechada)? erro no log (`SCRIPT ERROR`, `ERROR:`)?

## 2. Casos de borda de rede (um teste por item, com resultado OK/FALHA)
- Cliente entra no meio da partida (depois do portão trancar, depois do subsolo abrir, no meio de uma perseguição).
- Cliente sai no meio: segurando a vela do ritual, dentro do armário, carregado pelo padre, preso na jaula, com item na mão.
- O HOST sai no meio (os clientes voltam ao menu sem erro?).
- Dois jogadores tentam o mesmo armário, o mesmo espelho, a mesma alavanca, a mesma vela ao mesmo tempo.
- Todos morrem/ficam presos ao mesmo tempo (tela de morte, "jogar de novo" para todos, "jogar de novo" com um cliente que já saiu).
- Jogador morto/espectador: vê os outros? algum puzzle ainda funciona para ele? (não deveria)
- Cliente lento/perda de pacote (se der para simular com atraso: `tc` não existe no Windows; use um sleep no processo ou pausa do processo).

## 3. Segurança dos pedidos (cheat/fuzz simples)
O servidor manda em tudo. Um "cliente mal-intencionado" (script) deve falhar ao: pedir id inexistente/negativo/gigante, pedir `esc_sair`/`ritual_vela`/`pent_k` de longe,
chamar RPC com id de outro jogador, teleportar a posição e pedir item longe, spammar `sino` e `pedir`. Nada pode travar o servidor nem dar item/avanço.

## 4. Teste de resistência (soak)
Uma partida de 30 a 40 minutos com o padre ativo (bots rodando/parando/se escondendo): FPS ao longo do tempo (cai?), memória (`Performance.get_monitor(MEMORY_STATIC)`),
contagem de nós (vaza nó?), erros no log. Faça com e sem o monstro (transformação).

## 5. Jogabilidade: o que melhorar
Jogue (ou simule e leia o log/FPS) e responda com honestidade, em `docs/RELATORIO_TESTES.md`:
- Quanto tempo leva para terminar com 1 jogador e com 4? É longo demais/curto demais?
- Onde o jogador fica perdido (sem saber o que fazer)? Onde fica entediado (trecho longo sem nada acontecer)?
- O padre é injusto ou fácil demais (stamina, armário, lanterna, atordoar sempre termina a perseguição)? Sugira números concretos.
- O que dá medo de verdade e o que não dá? Top 5 melhorias que mais mudariam a diversão, em ordem, cada uma com tamanho (pequena/média/grande).
- Pensando que o Mateus está desanimado: o que seria o menor conjunto de mudanças para o jogo ficar "bom o bastante para lançar"?

## 6. Corrigir
Bug de visual/som/FPS: corrija e faça commit (um por bug). Bug de lógica/rede: se for simples, corrija também e rode o teste que cobre; se for grande, descreva no relatório com o arquivo e a linha
para o Claude do navegador. Todo bug corrigido ganha um teste em tests/. No fim: lista dos bugs achados (corrigidos/abertos) no topo do relatório e push.
