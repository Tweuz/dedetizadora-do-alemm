# Relatório da rodada 17 (testar a Vigília sozinho e em grupo) — Claude Code

A Vigília agora vai do hall até o amanhecer, sozinho e com 2, 3 e 4 jogadores. Antes não ia: o jogador não conseguia
sair das escadas. **O maior problema que sobrou é de equilíbrio, não de bug:** o padre ouve o jogador andando na casa
quase toda, e quem não foge morre em 2 a 5 minutos (ver "10 coisas").

## Como testei

- **Robô** (`tests/robo.gd`): anda com W/Shift, abre porta e usa objeto com E só se o raio de interação acertar. Se algo
  estiver fora de alcance, o teste falha.
- **Grupo:** um processo por jogador, na mesma máquina. Também com internet ruim simulada (proxy UDP: 150-210 ms em cada
  sentido e 3% de perda).
- **Não testado:** internet de verdade entre duas casas, e pessoas jogando.

| Teste | O que confere | Resultado |
|---|---|---|
| `noite_solo.gd` (sementes 77, 4242, 9 e 31) | noite de 960 s, pilhas, chamados, padre preso, AMANHECEU, jogar de novo | OK |
| `noite_captura.gd` | 3 capturas em andares diferentes, tela de morte, jogar de novo | OK |
| `noite_observador.gd` | 640 posições; olhar -> some -> só então as luzes piscam | OK |
| `mp_grupo_host.gd` + `mp_grupo_client.gd` | 2, 3 e 4 jogadores; entrar e sair no meio; todos morrem; recomeçar | OK |
| o mesmo com internet ruim (3 jogadores) | idem | OK |
| `noite_soak.gd` / `mp_soak_host.gd` | 30 min simulados, sozinho e com 3 | OK, memória fixa em 321 MB |

Comandos: `godot --headless --fixed-fps 60 --path . --script tests/noite_solo.gd -- 4242`. Os de grupo:
`mp_grupo_host.gd -- 3 [tardio]` e, em outros terminais, `mp_grupo_client.gd -- Nome`.

## O que quebrou e foi consertado

| Bug | Como acontecia | Commit |
|---|---|---|
| Jogador preso no topo das duas escadas | subir ao andar de cima ou voltar do porão: parava a 23 cm do topo (erro meu, da rodada 16) | `5d45d35` |
| Padre travava na casa | flutuava e batia a cabeça na laje da escada, raspava em quina, tentava subir em móvel. De até 101 travadas por noite para 0 a 3, nenhuma acima de 10 s | `ddf7ff2` |
| A noite seguia depois de todos morrerem | dava para "amanhecer" por cima da tela de morte; o texto falava do cemitério | `77183a5` |
| Padre solto depois do amanhecer | podia pegar alguém nos segundos antes da tela final | `d196356` |
| Chamado das velas impossível | falhar com uma vela acesa: na vez seguinte ela não acendia | `e0a1072` |
| Quem entrava no meio não via os objetos do chamado | entrar com um chamado aberto | `1f462ae` |
| Nome do cliente virava "Jogador" | sempre, em rede | `f24ecc8`, `94ce701` |
| Dicas da história antiga | apareciam a cada 70/200 s falando de cofre e pentagrama | `9cbd5ac` |
| Cliente que cai carregando | o servidor criava um jogador sem dono (visto no código, sem teste próprio) | `cc66abd` |
| Medida de corrida em rede | a posição do cliente chega aos pulos; medida agora em janelas de 0,25 s (visto no código, conferido em rede) | `593d146` |
| Observador na parede ou no ar | encostado na parede, na escada, rezando no altar | `75a7465` |
| Relógio cortado à direita | nomes de chamado compridos | `cf64a67` |
| Cilindros no lugar dos objetos | poço, altar e velas | `2d001da` |
| Aviso mandava para o lugar errado | há dois altares e só vale o da cripta; as velas são na capela, não na sala | `ebe871c` |
| Pilhas uma dentro da outra | pilhas de cada hora no mesmo ponto | `4920a45` |

## Respostas às perguntas do prompt

- **Chamados:** os três dão para cumprir andando, em 10 a 18 s a partir de onde o robô estava. Objetos dentro da casa e ao alcance.
- **Pilhas:** as testadas foram todas alcançadas e recolhidas (térreo, andar de cima e quintal).
- **Jaulas:** não existem na casa, foram embora com o cemitério. A captura usa o plano B: o padre larga o jogador no meio do hall.
- **Esconderijos: não existem na casa.** Os antigos (`esc_N`) sumiram com o cemitério e os 9 marcadores `esconderijo` não são usados.
  Proposta: criar um interagível `esc_N` em cada marcador, com as metas `dentro`, `frente_pos` e `yaw`. O resto da lógica já existe.
- **Observador:** todos veem, no mesmo lugar, não só o alvo. Se for para ser só do alvo, é trocar `.rpc` por `.rpc_id`.
- **Regra "não corra":** o barulho existe, mas não muda nada (item 1 abaixo). O aviso aparece no começo.
- **2 chamados com 3+ jogadores:** cabem no relógio.
- **Dois na mesma vela / morto pedindo:** conta uma vez / é ignorado.
- **Quem sai no meio:** o jogador e o Observador dele somem, e o chamado continua para os outros. O anfitrião saindo leva todos ao menu.
- **Carregamento do cliente:** 1,5 s sem tela, cerca de 5 s com três janelas neste PC, 3 a 6 s com internet ruim. Ninguém caiu.

## FPS em partida (1280x720, 3 jogadores, padre solto, Observador)

| Qualidade | Média | 1% pior |
|---|---|---|
| Baixo | 113 | 86 |
| Médio | 71 | 55 |
| Alto | 46 | 37 |

Só a tela do anfitrião foi desenhada; os outros dois rodaram sem tela no mesmo PC.

## Testes do projeto

Rodei os testes de um processo e os pares de rede. Sobraram:
- `pausa_voltar_menu`: já falhava antes, só sem tela.
- `arvores_entrada`: 2 falhas (árvore no muro, troncos juntos). É do cemitério, que não mudou nesta rodada. Não consertei.
- `som_ui`: a checagem do slider falha às vezes sem tela.
- `mp_host_cai`: falhou uma vez ao conectar e passou ao repetir.
- `menu_ui` e `som_ui` procuravam os nomes antigos dos botões: atualizados.

**Erros no log:** nenhum SCRIPT ERROR do jogo. Em rede ruim aparecem "Node not found: Players/..." quando uma mensagem chega
antes do jogador ser criado; não perdeu estado em nenhum teste. Ao fechar aparece "resources still in use", sem efeito na partida.

## As 10 coisas que mais atrapalham a diversão e o medo

1. **O padre ouve tudo.** Andar faz barulho a 14 m e correr a 28 m, números do cemitério. Com ele no andar de cima, ouviu 8 de 8
   percursos andando e 8 de 8 correndo. "Não corra" vira enfeite. Sugestão: 4 a 5 m andando e uns 14 m correndo, só na casa.
2. **Morre-se rápido demais.** Um robô que só cumpre tarefas e não foge durou de 124 a 279 s em 6 noites, inclusive no Casual (151 e 173 s).
   Uma pessoa foge, mas o começo está duro. Sugestão: dar tempo depois da 1ª badalada.
3. **Não há onde se esconder.** Com o item 2, só resta a lanterna.
4. **A captura perdeu a graça:** sem jaula, solta no hall com o padre a uns 4 m, sem resgate por amigos.
5. **Só 3 chamados**, que se repetem numa noite de 5. Faltam sino, espelhos, fusíveis e rádio (os marcadores existem).
6. **A `pressao` não faz nada.** Falhar o chamado só pisca a luz; compensa ignorar.
7. **Os jogadores se bloqueiam** nas portas de 1,1 m: um parado prende o grupo, inclusive fugindo.
8. **As velas do chamado ficam atrás do caixão**, e as da decoração seguem acesas enquanto o aviso diz que se apagaram.
9. **O sino da casa não toca.** `casa_som.tocar_horas(n)` existe e ninguém chama; toca sempre um som só, sem contar a hora.
10. **Nada na mão ao levar a água**, só o aviso inicial. Fácil esquecer e correr.

Não mudei os itens acima porque são decisões de design ou trabalho maior.

## Precisa do Mateus

- **Ouvir:** o sino das horas, os passos e sussurros do diretor (vêm do lugar certo? assustam ou cansam?).
- **Sentir:** o escuro da casa sem lanterna; o Observador assusta ou parece estátua?
- **Jogar com um amigo pela internet**, uma noite inteira no Médio.
- **Decidir:** itens 1, 2 e 7, e se o Observador é só do alvo.

Capturas em `docs/rodada17/`.
