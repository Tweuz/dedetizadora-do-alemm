# Rodada 11: análise dos puzzles e voz em português (Claude Code)

Itens 8 e 9 do PROMPT_RODADA_11. Aqui não tem nada implementado: o Mateus escolhe.

## 8. Puzzles: o que cada um faz

| Puzzle | Onde | Como resolve | Erro | Dá |
|---|---|---|---|---|
| Velas | altar da capela | acender 5 velas na ordem do bilhete | apaga tudo e faz barulho; 3 erros acordam o padre | chave do subsolo (e o padre acorda) |
| Cofre | casa do coveiro | girar discos (E soma 1) até o código do bilhete e confirmar | volta a zero; no 2º erro toca o alarme, o padre vem e o cofre trava | chave da cripta |
| Retratos | salão do subsolo | tocar 4 retratos na ordem do bilhete | reseta e faz barulho | pertence 2 |
| Alavancas | sala leste | 2 alavancas puxadas com até 2,6 s de diferença (2 pessoas) | a alavanca volta sozinha | pertence 3 |
| Caixa de ferro | sala sul | igual ao cofre, com os discos | igual ao cofre | pertence 4 |
| Selos | 4 pontas do mapa | em cada ponta, tocar as peças na ordem | reseta e faz barulho alto | parte do pertence 5 |
| Fusíveis | 2º subsolo | deixar ligados os interruptores que o bilhete manda (2 ou 3 de 5) | nada (só barulho a cada clique) | parte do pertence 5 (com os selos) |
| Pentagrama | sala do pentagrama | pôr cada pertence na ponta da sua vítima | não aceita o pertence errado | diário e o fim |

### O que está parecido

- **"Tocar na ordem do bilhete" aparece 3 vezes:** velas, retratos e selos (os selos são 4 cópias desse mesmo puzzle). A regra é a mesma, só o objeto muda: N coisas, ordem escrita num papel, errou reseta e faz barulho.
- **"Copiar o código do bilhete" aparece 3 vezes:** cofre e caixa são iguais (girar discos e confirmar). Os fusíveis seguem a mesma ideia, só que com liga/desliga.
- **O que dá trabalho é sempre achar o papel.** Achado o bilhete, a resposta é copiada sem pensar. O puzzle em si não pede raciocínio, nem espaço, nem som, nem tempo.
- **Só as alavancas pedem duas pessoas,** e são as únicas com tempo. A lanterna, a stamina, os esconderijos e o padre (as mecânicas novas) não entram em nenhum puzzle.

### 3 ideias de puzzle com mecânica nova

1. **O sino e o órgão (som e comunicação).**
   - **Como funciona:** não tem bilhete. Um sino na torre (ou caixa de música) toca uma sequência de notas, sorteada pela semente. Quem está perto ouve; é preciso repetir a sequência num órgão ou em tubos em OUTRO lugar (ex.: subsolo).
   - **No co-op:** um fica ouvindo e passa as notas pela voz para quem está no teclado.
   - **No solo:** a sequência se repete a cada 40 s, e tocar o órgão faz barulho que chama o padre.
   - **O que muda:** memória e comunicação, no lugar de ler um papel.
2. **Espelhos e a luz da lua (espaço e lanterna).**
   - **Como funciona:** 3-4 espelhos de pé, que giram de 45 em 45 graus. É preciso levar um raio de luz (a lua entrando pelo vitral, ou a própria lanterna) até um símbolo na parede. O símbolo só aparece iluminado e mostra o próximo passo.
   - **O que muda:** dá para resolver olhando para o mundo, sem papel nenhum, e usa a lanterna (pilha) como ferramenta.
   - **Tensão:** a lanterna ligada parada muito tempo chama o padre.
3. **A procissão da vela (movimento e furtividade).**
   - **Como funciona:** uma vela acesa precisa ir do altar até o pentagrama sem apagar.
   - **O que apaga a vela:** correr ou ficar cansado (usa a stamina que já existe), e passar por correntes de vento (portas abertas, a escada).
   - **Com o padre perto:** quem leva a vela não pode correr, então os outros distraem o padre ou abrem caminho. Esconder-se no armário segurando a vela também apaga.
   - **O que muda:** o "objeto" vira escolta, e os sistemas novos (stamina, esconderijo, padre) viram parte do puzzle.

Sugestão: trocar os **retratos** pela ideia 1 e a **caixa de ferro** pela 2 (são as repetições mais claras). A ideia 3 cabe como o último passo antes do pentagrama.

## 9. Voz em português: recomendação

**Recomendo gravar a voz do próprio Mateus e processar,** e deixar o nome do jogador só na legenda.

### Voz gravada pelo Mateus

**Vantagens:**
- Sem licença de terceiros.
- Nada a declarar na Steam.
- A atuação fica com a cara do jogo.

**Como fazer:**
- Gravar umas 30-40 frases curtas em celular, num lugar quieto. As listas já estão em `falas_padre.gd` (PERTO, PROCURANDO, PERSEGUINDO, VOU_PEGAR, ESCONDERIJO, OBSERVANDO).
- Processar no Audacity (grátis):
  - pitch -4 a -6 semitons;
  - um pouco de distorção;
  - reverb de igreja;
  - uma segunda cópia em sussurro, 30-60 ms atrasada e mais baixa.
- Fazer isso em lote, num preset só.

**O nome do jogador:**
- Não dá para gravar todos os nomes. Gravar a frase com uma pausa ("Vou te pegar...") e deixar "<nome>" só na legenda, que já existe.
- Outra opção: gravar uns 10 apelidos genéricos ("menino", "intrusa", "pecador"...).

### TTS offline (Piper)

**O motor:**
- Roda no PC e é leve.
- O projeto original (rhasspy/piper, MIT) foi arquivado. A versão que continua é GPL-3, e isso precisa ser conferido antes de embutir no jogo.

**A voz pt-BR "faber":**
- O cartão do modelo diz dataset da NabuCasa, CC0.
- Ela foi ajustada a partir da voz inglesa "lessac", que vem de dados com licença restrita. Isso é uma dúvida de licença.

**O que a Steam exige:**
- Usar TTS conta como conteúdo gerado por IA e tem que ser declarado.
- Arquivos gerados antes de lançar contam como "pre-generated".
- Gerar ao vivo com o nome do jogador conta como "live-generated": além da declaração, é preciso explicar as proteções contra conteúdo ilegal.
- Isso também deixa um aviso de IA na página da loja.

**Resultado:** a voz soa robótica sem muito ajuste. Para um padre assustador, a voz gravada e processada ganha fácil.

### Fontes

- [Cartão do modelo pt_BR-faber (Piper)](https://huggingface.co/rhasspy/piper-voices/blob/refs%2Fpr%2F11/pt/pt_BR/faber/medium/MODEL_CARD)
- [PC Gamer: formulário de IA da Steam (2026)](https://www.pcgamer.com/software/ai/steam-updates-ai-disclosure-form-to-specify-that-its-focused-on-ai-generated-content-that-is-consumed-by-players-not-efficiency-tools-used-behind-the-scenes/)
- [GamingOnLinux: regras da Steam para conteúdo de IA](https://www.gamingonlinux.com/2024/01/valve-announces-new-rules-for-games-with-ai-content-on-steam/)
