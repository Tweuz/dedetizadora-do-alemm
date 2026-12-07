# Rodada 8 (Claude Code): jogar de verdade, avaliar e melhorar

Objetivo: o Mateus não pode jogar agora. Quero que VOCÊ jogue o jogo rodando, com tela, como jogador de verdade (não só por script e testes headless), e depois avalie e melhore o que achar. Não leia só o código linha por linha: veja o jogo funcionando.

## Regras
- git pull origin claude/jogo-completo (HEAD 4b0bec1 ou mais novo; me diga o hash). Apague a pasta .godot antes de abrir.
- Não instale nada novo (pip, TTS, Piper, plugins). Só material CC0 ou CC BY com crédito em assets/LICENCAS.md.
- NÃO reescreva commits (sem amend, sem rebase). Commits pequenos e separados, um por assunto, com mensagem dizendo o que mudou.
- Antes de cada commit rode os testes headless (todos em tests/, menos mp_*, arvores_entrada, som_ui, pausa_voltar_menu). Se um teste quebrar por causa da sua mudança, conserte ou desfaça.
- Pode mexer em: visual, luz, som, sensação de jogo, balanceamento e comportamento do padre, UI/menu, textos, desempenho. Para coisas grandes de lógica ou rede (estado da história no servidor, RPCs, sincronização, sorteios), NÃO reescreva: anote com o passo exato para reproduzir (semente, dificuldade, solo/grupo) que eu corrijo depois. Correção pequena e óbvia pode fazer, com teste.

## O que fazer
1) Abra um host COM TELA e jogue como gente de verdade: ande, use a lanterna, leia os bilhetes, esconda-se, fuja do padre, seja capturado, peça ajuda. Para simular outras pessoas, abra 1 a 3 instâncias clientes (127.0.0.1) e faça elas jogarem junto (pode ser por robô simples, mas ande de verdade pela malha e dívida os puzzles). Jogue pelo menos: 
 - 2 partidas SOLO (dificuldade 0 e 2),
 - 2 partidas em GRUPO com 2 jogadores (dificuldade 1),
 - 1 partida em GRUPO com 4 jogadores,
 - 1 partida com um jogador que entra atrasado e outra com um que sai no meio.
 Tire capturas de tela e, se der, trechos curtos de vídeo dos momentos importantes.

2) Avalie como jogador, momento a momento, e anote o que acha ruim, confuso, chato, injusto, feio ou assustador de menos:
 - Os 2 primeiros minutos: estrada, van, portão, placas e bilhetes. Dá vontade de entrar? Dá pra se orientar sem ajuda?
 - Os bilhetes: dá para ler (tamanho, contraste, posição)? Estão bem espalhados? Alguma pista está muito fácil ou impossível?
 - Cada puzzle (velas, retratos, alavancas, cofre, caixa, 4 selos, fusíveis, pentagrama final): é claro o que fazer? Quanto tempo leva? Algum trava ou frustra?
 - O padre: comportamento, velocidade, quanto tempo persegue, se perde o jogador, se fica parado à toa, se atravessa algo, se aparece cedo ou tarde demais, se é injusto ou fácil demais. A diferença entre as 3 dificuldades é perceptível? As falas e os sons dele combinam com o momento?
 - Capturas e jaulas: 1ª, 2ª, 3ª. Está claro como se salva alguém? O susto assusta?
 - Subsolos (1 e 2) e as 3 casas: iluminação, textura, escala, onde dá para se perder, partes vazias ou repetitivas.
 - Som: mistura (nada muito alto ou baixo), sons ausentes onde deveria ter, sons repetitivos.
 - Visual: texturas esticadas, peças flutuando, entrar na parede, sombras estranhas, estilo PS1 consistente, partes feias.
 - Menu, configurações (som, gráfico, brilho, tela cheia), pausa, mensagens na tela e legendas.
 - Desempenho em PC fraco: qualidade Baixo, resolução 3D 0,5, sombras desligadas. Meça FPS (média e 1% pior) nos mesmos lugares da rodada 7 e em pontos novos. Aponte qualquer engasgo.

3) Melhore o que achar que vale (priorize o que mais afeta a experiência): visual, som, luz, sensação de jogo, ritmo, comportamento do padre, textos de bilhetes. Teste de novo depois de cada mudança.

4) Procure erros no log durante tudo isso (SCRIPT ERROR, Invalid, null, freed, avisos que se repetem) e liste os que se repetem.

5) Gere o zip final: C:\Users\mateu\OneDrive\Documentos\jogo\build_teste\dedetizadora-teste-v0.1-<hash curto do HEAD>.zip e confirme que o hash dentro do exe é o do HEAD.

## O que me devolver (curto e organizado)
- Hash do HEAD e resultado dos testes.
- Lista das partidas jogadas (modo, dificuldade, jogadores, terminou? tempo? o que aconteceu).
- Os 10 maiores problemas ou oportunidades de melhoria, do mais importante ao menos, com: o que viu, por que importa, e se você corrigiu ou deixou para mim.
- O que você corrigiu (commits).
- Bugs de lógica/rede para eu corrigir, com passos para reproduzir.
- FPS e erros do log.
- Caminho do zip.
- Sugestões do que fazer depois (jogabilidade, conteúdo, polimento), mesmo que ninguém tenha pedido.
