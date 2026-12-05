# Tarefas para o Claude Code (PC do Mateus)

Como usar: o Claude (navegador) escreve aqui o que precisa de tela/GPU. O Claude Code
faz uma tarefa por vez, marca [x], faz commit e `git push origin claude/jogo-completo`.
Sempre `git pull origin claude/jogo-completo` antes. Ler o CLAUDE.md primeiro.

## Para fazer no PC (precisa de tela e GPU)
- [ ] Abrir o jogo (Godot 4.7.2) e medir FPS no cemitério perto de 3-4 postes (`--print-fps`).
      Desligar SSAO / névoa volumétrica em `scripts/visual_polish.gd` e comparar. Se ganhar
      muito FPS, criar opção simples (constante no topo do arquivo) e deixar desligado por padrão.
- [ ] Conferir se o fade de luz dos postes (`scripts/lamp_post.gd`, sombra some a 14 m, luz a 22-30 m)
      está feio ou aparece "estalo" ao andar. Ajustar valores se precisar.
- [ ] Ver visualmente a capela: velas no corredor (x = ±1.6, z = -32), vitrais, bancos. Reportar o que estiver estranho.
- [ ] Testar andar pelas ruínas (z -84 a -68): as vigas não bloqueiam mais. Ver se ficou natural.
- [ ] Ouvir os sons (grito, sussurro, rangido, vento): estão bons ou muito altos/baixos?
- [ ] Testar host + cliente na mesma máquina (2 janelas) e relatar bugs.

## Para o Claude (navegador) fazer depois
- Validar distância por id no `pedir` (alavancas, retratos, diário).
- Decidir se o padre desce a corda para o subsolo.
- Estado do portão para quem entra tarde; host caindo.
- Cor do item ao soltar (chave_cela, pe_de_cabra).

## Regras
- Mudou muito um arquivo? Avisar no commit. Não mexer em `historia.gd`/`ghost.gd`/`player.gd` sem necessidade (o Claude do navegador cuida de lógica).
- Apagar `.godot` depois de puxar mudanças grandes.
