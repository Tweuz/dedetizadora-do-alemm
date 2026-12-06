# Integração com a Steam (passo a passo, para fazer quando o app existir)

NADA aqui foi testado: precisa da conta de parceiro, do App ID e da Steam aberta. Hoje o jogo usa ENet (IP e porta 7777).
O nome do jogador já está pronto: `scripts/identidade.gd` usa `Steam.getPersonaName()` se o plugin GodotSteam estiver instalado.

## O que o jogo já tem pronto
- Nome vem de `Identidade.nome()` (nenhum campo de nome no menu).
- O menu tem o botão CONVIDAR AMIGOS (hoje só mostra aviso, em `ui/menu.gd`, `_convidar_amigos`).
- A criação e a entrada na sala estão só em dois lugares de `scripts/network_manager.gd`:
  `_on_host_requested` (cria o servidor) e `_on_join_requested` (conecta). É só aí que o transporte muda.

## Passos (ordem)
1. Criar o app no Steamworks e anotar o App ID. Colocar `steam_appid.txt` (só o número) ao lado do .exe para testar.
2. Instalar o plugin GodotSteam para Godot 4 (AssetLib ou GitHub, GDExtension) e o GodotSteam MultiplayerPeer
   (`SteamMultiplayerPeer`), que faz o multiplayer do Godot passar pela rede da Steam (relay, sem abrir porta e sem IP).
3. Na inicialização (um autoload): `Steam.steamInitEx()` e conferir o resultado. Se falhar, seguir sem Steam (modo IP).
4. Host: criar o lobby (`Steam.createLobby(...)`, só amigos) e o peer `SteamMultiplayerPeer` como servidor no lugar do ENet.
5. CONVIDAR AMIGOS: `Steam.activateGameOverlayInviteDialog(lobby_id)`.
6. Cliente: ao aceitar o convite (sinal `join_requested` do GodotSteam) entrar no lobby e criar o peer cliente.
7. Manter o modo "TESTE (sem Steam)" por IP para desenvolvimento.
8. Exportar com os arquivos da Steam (DLL do Steam API) e testar com 2 contas Steam em PCs diferentes.

Conferir os nomes exatos das funções na documentação do GodotSteam da versão instalada: eles mudam entre versões.
Docs oficiais: https://partner.steamgames.com/doc/features/multiplayer/networking e https://godotsteam.com/
