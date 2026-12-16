# Testar com um amigo em outro estado

## 0. Pegar o jogo
O Mateus manda o arquivo `dedetizadora-teste-v0.1-<versão>.zip` (uns 60 MB). Os dois descompactam numa pasta qualquer (não rodar de
dentro do zip) e abrem `DedetizadoraDoAlem.exe`. O Windows pode mostrar "O Windows protegeu o computador" (o .exe não
tem assinatura digital): clicar em **Mais informações** e depois **Executar assim mesmo**.
Requisito: Windows 10/11 64 bits com placa de vídeo que rode DirectX 12 ou Vulkan (até vídeo integrado de notebook serve).

Como o jogo usa ENet direto (UDP, porta 7777), vocês precisam estar na "mesma rede". Como estão longe, use uma rede virtual grátis.

## Opção fácil: Radmin VPN (Windows) ou ZeroTier
1. Os dois instalam o mesmo programa (Radmin VPN: radmin-vpn.com; ou ZeroTier: zerotier.com).
2. Um cria uma rede/sala e passa o nome e a senha (Radmin) ou o ID da rede (ZeroTier) para o outro.
3. Cada um passa a ter um IP virtual (Radmin: começa com 26.x.x.x; ZeroTier: 10.x.x.x ou 192.168.x.x). Vejam no próprio programa.
4. **Quem cria a sala (host)** abre o jogo, clica em **JOGAR**, escolhe a dificuldade e clica em **COMEÇAR**. Quando o Windows perguntar do firewall, marcar **Permitir acesso** (redes privadas e públicas). Pede senha de administrador uma vez.
5. **O amigo** vai em **CONFIGURAÇÕES**, desce até **TESTE (sem Steam)**, digita o IP virtual do host em
   "Entrar numa sala" e clica em **ENTRAR POR IP**. Enquanto conecta, os botões ficam apagados; se der erro, a mensagem
   aparece embaixo da tela.
6. O nome de cada um vem do usuário do Windows (ou da Steam, no futuro).
7. Se não conectar: confirmar que os dois estão na mesma rede virtual, que o host já criou a sala, e que o firewall permitiu o jogo (UDP 7777).

## Cuidados
- Não instalar rede virtual em computador de trabalho/da empresa. Usar um PC pessoal.
- O host é quem manda em tudo (partida roda nele). Quem tem internet melhor deve ser o host.
- Anotar tudo que der errado (lag, objeto no lugar errado, jogador que não vê o padre, etc.) e mandar para o Claude.

## Mais pra frente (Steam)
Com o plugin GodotSteam, o jogo pode usar a rede da Steam (convite de amigo, sem IP). Isso fica para quando for publicar.

## Gerar o .exe de novo (com o ícone)
1. Baixar o `rcedit-x64.exe` (https://github.com/electron/rcedit/releases, v2.0.0) e deixar em `Documentos/jogo/ferramentas/`.
2. No Godot: Editor > Configurações do Editor > Exportar > Windows > Rcedit: apontar para esse arquivo
   (no PC do Mateus já está configurado).
3. Projeto > Exportar > Windows Desktop > Exportar Projeto (Release) para `build_teste/dedetizadora-teste/DedetizadoraDoAlem.exe`.
   O preset já usa `res://icone.ico` (olho vermelho) e preenche nome, empresa e versão do .exe.
4. Zipar a pasta `dedetizadora-teste` (com LEIA-ME.txt e LICENCA_GODOT.txt).
