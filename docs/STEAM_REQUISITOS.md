# O que precisa para o jogo ser aceito na Steam

Resumo feito a partir da documentação oficial do Steamworks (links no final). Conferir sempre as páginas oficiais antes de pagar ou enviar, porque as regras mudam.

## 1. Conta e dinheiro (o que o Mateus precisa resolver)
1. Criar a conta de parceiro no Steamworks e assinar o NDA e o acordo de distribuição (Steam Distribution Agreement).
2. Informar o nome legal completo (pessoa física entra como "Sole Proprietorship"). Tem que bater com o nome do banco e dos documentos. Não pode apelido.
3. Pagar a taxa do app: **US$ 100 por jogo**.
4. Dados do banco (a conta tem que estar no mesmo nome).
5. Questionário de imposto (W-8BEN para quem é de fora dos EUA, como o Brasil). A verificação leva **2 a 7 dias úteis**.
6. Verificação de identidade.
7. Existe uma espera de **30 dias** entre pagar a taxa e poder lançar o primeiro jogo.

## 2. Página da loja
- Criar o app no Steamworks e preencher o checklist "Your Store Presence".
- Nome do jogo em inglês (idioma padrão), descrição detalhada, plataformas, idiomas e EULA (se tiver).
- **Pelo menos 5 screenshots** de gameplay e **pelo menos 1 trailer** de gameplay.
- Imagens da loja (cápsulas e arte): só arte e o nome do jogo, o mesmo nome da página.
- Questionário de classificação de conteúdo (terror/violência) preenchido direito.
- **Declaração do uso de IA**: a Steam pergunta se o jogo tem conteúdo gerado por IA. Se usar modelo do Meshy/Tripo ou código escrito com ajuda de IA, é preciso responder isso com honestidade.
- Clicar em "Mark as Ready for Review". Depois de aprovada, "Post as Coming Soon".
- A página "Coming Soon" fica no ar **pelo menos 2 semanas** antes do lançamento. Enviar a revisão com **pelo menos 7 dias úteis** de antecedência.

## 3. O jogo (build)
- Build de **Release** (não de debug), com instalação limpa pela Steam e botão Jogar funcionando.
- Os revisores jogam pelo menos 5 minutos. **Não pode travar ao abrir.**
- Tudo que a loja promete tem que funcionar no build (multiplayer, conquistas, etc.). O que não estiver pronto, tirar da página.
- Nome do jogo igual em todo lugar, sem "placeholder" ou nome de teste.
- Se for online, explicar nas notas de envio como testar (como entrar numa partida).
- Revisão leva **1 a 5 dias**.

## 4. O que o jogo precisa ter para multiplayer na Steam
- Hoje o jogo usa ENet direto (IP e porta 7777). Para a Steam, o certo é usar **Steam Networking** (relay da Valve, esconde o IP e evita problema de roteador) e **lobbies/convites de amigos** da Steam.
- No Godot isso é feito com o plugin **GodotSteam** (gratuito, de código aberto), que também dá o nome do jogador (`getPersonaName`) e o convite de amigos.
- O nome do jogador já vem de `scripts/identidade.gd` (usa a Steam quando o plugin existir).
- O botão "Convidar amigos" do menu hoje só mostra um aviso. Quando o GodotSteam entrar, ele abre o convite.
- O jogo precisa de um arquivo `steam_appid.txt` só para testar durante o desenvolvimento (o id vem do Steamworks).

## 5. Ordem sugerida
1. Terminar o jogo e testar com amigos (rede virtual).
2. Integrar GodotSteam (nome, lobby, convite).
3. Abrir conta de parceiro, pagar a taxa, mandar imposto e banco (começa a contar os 30 dias).
4. Fazer trailer, 5+ screenshots e a arte da loja.
5. Publicar "Coming Soon" (2 semanas no ar).
6. Enviar o build e a página para revisão.
7. Lançar.

## Fontes oficiais
- Onboarding: https://partner.steamgames.com/doc/gettingstarted/onboarding
- Processo de revisão: https://partner.steamgames.com/doc/store/review_process
- Página "Coming Soon": https://partner.steamgames.com/doc/store/coming_soon
- Rede multiplayer: https://partner.steamgames.com/doc/features/multiplayer/networking
- Matchmaking e lobbies: https://partner.steamgames.com/doc/features/multiplayer/matchmaking
- Taxa do app: https://partner.steamgames.com/doc/gettingstarted/appfee
