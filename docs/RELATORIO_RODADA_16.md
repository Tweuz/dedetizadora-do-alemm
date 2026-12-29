# Relatório da rodada 16 (Vigília, fase 1: visual) — Claude Code

Tudo pedido em `docs/PROMPT_RODADA_16.md` foi feito, um commit por item. Não mexi em `historia.gd`, `ghost.gd`,
`player.gd` nem na rede. A casa é uma cena solta (`scenes/casa_velorio.tscn`): **ainda não está em nenhuma partida**,
quem liga é a lógica.

## Commits

| Item | Commit | O quê |
|---|---|---|
| 1 | `4397f92` | Casa de velório: térreo, andar de cima, porão, quintal; 16 portas; 141 móveis |
| 2 | `3419528` | Marcadores do contrato (seção 20) e navegação da casa |
| 3 | `119ec6c` | Iluminação (escura, luzes pequenas e quentes, sombra seletiva, neblina barata) |
| 4 | `f7bf6b2` | Pós-processamento num shader só (granulado, vinheta, desfoque nas bordas) |
| 5 | `b001b3a` | Texturas PBR CC0 (Poly Haven) e sujeira |
| 6 | `fd4c9de` | Som de ambiente em camadas, em 3D, e sino das horas |
| 7 | `6eeac07` | Observador (só visual) |
| 8 | este | FPS, otimização, capturas e este relatório |

## 1. A casa (`scripts/casa_velorio.gd`)

- **Térreo (y 0):** hall com relógio de pêndulo, sala de estar, cozinha e capela do velório (caixão na essa, altar, castiçais, coroas, cadeiras).
- **Andar de cima (y 3,4):** quarto do casal, quarto do falecido, banheiro, rouparia e corredor com guarda-corpo.
- **Porão (y -3):** cripta com sarcófago e nichos, caldeira com fornalha, depósito e corredor.
- **Quintal:** muro, varal com lençol, poço, árvores mortas, cruzes e sineta.
- **Construção:** a estrutura é montada por código, com uma malha por material (41) e colisão por caixas. Os móveis são 72 modelos do Poly Haven (CC0), reduzidos para 700 a 6000 triângulos cada.
- **Portas (`scripts/porta_casa.gd`):** são 16. O servidor manda: `pedir_alternar` (any_peer, valida o remetente) leva a `definir` e depois a `_aplicar` (call_local). Cada porta tem a propriedade `trancada` e o sinal `mudou`, e o cliente pede o estado ao entrar.
- **Teste:** `tests/casa_velorio.gd`.

## 2. Marcadores (Marker3D por grupo, dentro do nó `Marcadores`)

| Grupo | Quantos | Observação |
|---|---|---|
| `spawn_jogador` | 4 | hall, olhando para dentro |
| `chamado_velas/sino/espelhos/fusiveis/radio/altar/pocos` | 1 cada | o marcador olha para o objeto |
| `ponto_observador` | 16 | fim de corredor, alto da escada, janela de fora, atrás do lençol… |
| `esconderijo` | 9 | guarda-roupa, cristaleira, sob o caixão, banheira, atrás da caldeira… |
| `ponto_item` | 20 | em cima de móveis (o teste confere que tem superfície embaixo) |
| `rota_cacador` | 37 | meta `ordem`; os três andares e o quintal |
| `luz_piscar` | 11 | luz principal de cada cômodo (meta `comodo`) |

- **Navegação:** a casa assa uma `NavigationRegion3D` ("Navegacao") ao montar, só no servidor ou sem rede, com agente de 0,25 m de raio e 1,75 m de altura.
- **O teste confere três coisas:**
  - cada ponto da rota liga ao seguinte;
  - spawn, observador e chamados ficam a menos de 0,6 m da malha;
  - os pontos de item estão apoiados.
- **Para o outro Claude:** o padre/caçador usa raio 0,45 no cemitério. Com esse raio ele **não passa nas portas de 1,1 m** da casa, por isso assei com 0,25. Se o agente do caçador for outro, refazer a malha com o raio dele.

## 3. Luz (`scripts/casa_luz.gd`, nó `Luzes`)

- **As luzes:** são 14 OmniLight pequenas e quentes: velas, lampiões, a lâmpada pelada do porão (falha de vez em quando) e a fornalha. Todas tremem e todas somem com a distância.
- **Sombras por qualidade:** Baixo nenhuma; Médio 3 (hall, altar, porão); Alto 7.
  - As sombras usam paraboloide duplo (2 passes, e não os 6 do cubo).
  - Objetos menores que 0,9 m não fazem sombra.
- **Lua:** azulada e bem fraca, com sombra só no Alto.
- **Neblina:** placas transparentes rente ao chão no quintal e na frente, mais a névoa leve do ambiente. Não usei névoa volumétrica.
- **Ambiente:** a casa cria um `WorldEnvironment` próprio só se a cena não tiver outro. Ele tem a meta `ssao_so_alto`, então dentro da casa o SSAO fica só no Alto (ver a seção de FPS).
- **LightmapGI: não deu.** A casa é montada por código na hora, e o LightmapGI só assa no editor, sobre geometria salva em cena. Para usar, seria preciso salvar a casa como `.tscn` com as malhas e assar no editor. Isso trava a casa (mudar a planta = assar de novo), então deixei para quando a planta estiver fechada.

## 4. Pós-processamento (`scripts/pos_processo.gd`)

- **Normal:** um shader só, na tela, com curva de contraste, vinheta, granulado, desfoque e leve aberração cromática nas bordas.
- **Retrô:** no mesmo shader. Fica pixelado, com poucas cores e dither. Liga com `Config.retro` ou com o parâmetro `ps1`.
- **Configuração:** opção nova `Config.pos_processo` (salva no arquivo), com caixa no menu: "Granulado, vinheta e desfoque".
- **Qualidade:** o Baixo usa a versão sem desfoque, que não pede mipmaps da tela.
- **Onde aparece:** a casa cria o filtro só se a cena ainda não tiver um filtro de tela (`tela_ps1`). No jogo atual quem cria é o `visual_polish`: quando a casa entrar na partida, decidir qual dos dois fica (o novo já faz o PS1).

## 5. Texturas (`assets/casa/texturas/`, 13 MB)

- **Conjuntos:** 21 do Poly Haven, todos CC0: papel de parede descascado, reboco rachado, lambri, assoalho velho, taco, ladrilho gasto, pedra do porão, concreto, telhas, madeira de porta, terra de floresta e outros. Cada um tem cor, normal e AO/aspereza. A lista está em `assets/LICENCAS.md`.
- **Sujeira:** 12 manchas de umidade e fuligem (Decal) em parede, teto e chão, do Médio pra cima. As texturas em si já são sujas.
- **Normal map:** só do Médio pra cima, como no resto do jogo.
- **Bug achado:** as texturas copiadas por fora do editor foram importadas **sem mipmaps e sem compressão**, porque o Godot só detecta o uso em 3D quando a textura aparece no editor. Corrigi os `.import`: VRAM comprimida, com mipmaps, e os normals marcados como normal map. Também corrigi as 279 texturas dos modelos. Só isso tirou mais de 10 FPS da casa.

## 6. Som (`scripts/casa_som.gd`, nó `Som`; arquivos em `audio/casa/`, 0,4 MB)

Tudo é síntese própria (`tools/gerar_sons_casa.py`), sem material de terceiros.

- **Camadas em 3D:**
  - vento em laço, em 4 frestas;
  - tique-taque no relógio de pêndulo do hall, com alcance curto;
  - goteiras soltas no porão, a cada 2,5 a 9 s;
  - rangidos de madeira em pontos aleatórios, a cada 18 a 55 s, deixando silêncios longos.
- **Sino das horas:** `tocar_horas(n)` toca n badaladas na sineta do quintal, com 6 variações diferentes (afinação, batida e eco) e alcance de 120 m. No fim emite `horas_terminaram`. Quem chama em todas as máquinas é a lógica.
- **Portas:** `porta_abre`/`porta_fecha` já tocam nas portas.
- **Música:** não pus nenhuma. O plano pede poucas, então a lógica decide quando tocar.
- **Limite:** os sons são sintéticos. O vento e o sino ficaram bons; o rangido e a goteira funcionam, mas são menos convincentes que uma gravação. Eu não consigo ouvir: conferi pelo espectro. **Vale o Mateus escutar.**

## 7. Observador (`scenes/observador.tscn`, `scripts/observador.gd`)

- **Corpo:** o mesmo modelo do padre, com shader de defunto: sem cor, cinza-azulado e com um contorno fraco que aparece no escuro.
- **Postura:** em pé, quase imóvel (clipe `em_pe` a 25%), e **não anda**.
- **Cabeça:** um `LookAtModifier3D` no osso `cabeca`, com limite de ±65°. Gira devagar (0,45 rad/s) até o jogador local (a câmera) ou até `alvo`, se definido, só a menos de 25 m. A propriedade `olhando` diz se ele está encarando.
- **`desvanecer(duracao)`:** some devagar, tremula no fim, fica invisível e emite `sumiu`. `aparecer()` reaproveita o nó.
- **Luzes:** a casa **não** pisca luz nenhuma sozinha. Piscar depois do `sumiu` é da lógica, pelo grupo `luz_piscar`.
- **Teste:** `tests/observador.gd`.

![cabeça](rodada16/observador_cabeca.jpg)
Na imagem, da esquerda para a direita: jogador na frente, à direita dele, à esquerda dele, e a 30 m (ele não olha).

## 8. FPS (1280x720, `tools/ver_casa.gd ... jogo <q> fps`, 20 vistas, 4 s cada, câmera balançando, lanterna com sombra)

PC: AMD Radeon integrada. **O Roblox estava aberto em segundo plano** em todas as medições, como na rodada 14.

| Qualidade | Mínimo | Médio | Máximo |
|---|---|---|---|
| Baixo | 76 | ~100 | 121 |
| **Médio** | **48,5** | **~55** | 64 |
| Alto | 27 | ~35 | 45 |

- **Meta (Médio ≥ 50):** a média passou. Quatro vistas ficaram entre 48,5 e 49,6: corredor de cima, corredor do térreo, porão e sala vista do canto.
- **O que mais pesava:**
  - **SSAO:** no Médio cortava o FPS pela metade (20 → 40 na capela). Agora, dentro da casa, ele só liga no Alto.
  - **Texturas sem mipmaps:** ver o item 5.
  - **Triplanar nas paredes:** trocado por UV gerada na própria malha (projeção de caixa), com tangentes.
  - **Sombras:** objetos pequenos sem sombra, paraboloide duplo e lua sem sombra no Médio.
- **Alto abaixo de 50:** é esperado nesta GPU integrada, por causa do SSAO médio e das 7 sombras.
- **Carga da casa:** ~6,5 s para montar com GPU e mais ~0,1 s para assar a navegação. É quase tudo a carga dos 72 `.glb` (~90 ms cada). **Precisa ir para uma tela de carregamento** ou carga em thread quando a lógica ligar a casa.

## Capturas

- Médio, 20 vistas: ![medio](rodada16/medio_20_vistas.jpg)
- Baixo × Médio × Alto: ![bma](rodada16/baixo_medio_alto.jpg)
- Sala, caixão e cripta no Médio: `rodada16/medio_03_sala.jpg`, `medio_07_caixao.jpg`, `medio_16_cripta.jpg`
- Observador no fim do corredor: `rodada16/observador_corredor.jpg`

## Licenças

Tudo está registrado em `assets/LICENCAS.md`:

- **Modelos e texturas:** Poly Haven CC0.
- **Sons, chamas e manchas:** feitos por código.
- **Observador:** o modelo do padre, que já estava no jogo.

Não instalei nada novo.

## O que ficou de fora / limites

- **LightmapGI:** ver o item 3.
- **Casa fora do jogo:** ela fica na origem e ocupa o mesmo lugar do cemitério antigo. Quem decide onde ela entra é a lógica. Ela foi feita como cena separada exatamente para isso.
- **Dois filtros de tela:** o `pos_processo` e o `visual_polish` não devem rodar juntos (item 4).
- **Médio:** quatro vistas ficaram em 48,5 a 49,6 FPS (com o Roblox aberto).
- **Lençol do varal:** estoura de branco com a lanterna muito perto.
- **Sem conferência ao vivo:** não testei a casa dentro de uma partida com o padre andando nem com dois jogadores, porque ela ainda não está ligada à partida. O teste da casa cobre portas, marcadores, navegação, luz e som. O da porta em rede ficou para quando a lógica ligar a casa.
- **Teste que já falhava:** `tests/pausa_voltar_menu.gd` falha em "mouse modo 0" no modo sem tela. Já falhava antes desta rodada; conferi voltando os arquivos.
