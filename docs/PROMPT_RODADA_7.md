# Rodada 7 (Claude Code): bateria de partidas e zip final

git pull origin claude/jogo-completo (HEAD bbc0760 ou mais novo; me diga o hash). Apague a pasta .godot. Não instale nada, não reescreva commits.

1) Rode todos os testes headless (exceto mp_*, arvores_entrada, som_ui, pausa_voltar_menu) e tests/varias_sementes.gd. Diga se algum falhou.

2) Jogue por script (como na rodada 6, jogador teleportado só depois de conferir que dá pra chegar andando) o FLUXO COMPLETO, do portão ao final, nestas combinações. Em cada uma me diga se terminou, quanto tempo levou e se o padre travou, ficou parado ou perdeu o jogador:
 - Dificuldade 0, 1 e 2, SOLO e em GRUPO (host + 1 cliente em 127.0.0.1; e uma com 3 jogadores).
 - Pelo menos 6 sementes diferentes por combinação.
 - Qualidade Baixo, Médio e Alto, sombras ligadas e desligadas, resolução 3D 0,5 / 0,8 / 1,0.
 - Uma partida em que um cliente SAI no meio (durante a captura e fora dela): o jogo continua? o padre destrava?
 - Uma partida com um cliente entrando atrasado depois das velas e outra depois dos selos: estado, portas e itens ficam iguais ao do host?
 - Capturas: 1ª, 2ª e 3ª (morte) em grupo e no solo; jaula aberta com pé de cabra e com chave; preso solto sozinho (30 s grupo, 20 s solo).

3) Meça FPS (média e 1% pior) nos mesmos lugares da rodada 6 e em um cemitério leste/oeste com as casas novas. Me diga qualquer queda.

4) Procure erros no log (SCRIPT ERROR, 'Invalid', 'null', 'freed') durante tudo isso e liste os que se repetem, com o passo para reproduzir.

5) Se achar problema VISUAL, de som ou de FPS, corrija. Se for de LÓGICA ou REDE, não conserte: anote a semente, a combinação e o passo exato.

6) Gere o zip final: C:\Users\mateu\OneDrive\Documentos\jogo\build_teste\dedetizadora-teste-v0.1-<hash curto>.zip e confirme que o hash dentro do exe é o do HEAD.

Me devolva: hash, tabela (combinação -> terminou? tempo? travou?), FPS, erros do log, lista do que corrigiu, lista de bugs de lógica/rede e o caminho do zip.
