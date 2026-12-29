# Rodada 16 — Vigília, fase 1 (visual)

Antes: `git pull origin claude/jogo-completo`, apague `.godot`, rode `godot --headless --import`.
Leia: docs/NOVO_JOGO_VIGILIA.md e docs/PLANO_VIGILIA.md (principalmente seções 9, 10, 11, 18, 19, 20). O jogo vai virar "Vigília": uma noite em uma casa de velório, chamados do sino, um monstro que encara (Observador) e o padre que caça. Visual: REALISTA SUJO, escuro, quase só a luz da lanterna e de poucas velas.
NÃO mexa em scripts/historia.gd, ghost.gd, player.gd nem na rede. Eu (outro Claude) faço a lógica. Um commit por item. Push no final.

## Metas (em ordem)
1. Casa de velório: crie scenes/casa_velorio.tscn (pode ser por código, como já fez com o mapa). Térreo (entrada, capela com caixão, sala, cozinha), andar de cima (2 quartos, corredor), porão (cripta pequena, caldeira), quintal pequeno com poço. Poucos cômodos, MUITO detalhe: móveis, teias, flores secas, retratos, cortinas, sujeira, velas. Portas que abrem. Nada de espaço grande vazio.
2. Marcadores (contrato, seção 20): Marker3D nos grupos spawn_jogador (4), chamado_velas, chamado_sino, chamado_espelhos, chamado_fusiveis, chamado_radio, chamado_altar, chamado_pocos, ponto_observador (pelo menos 12, em lugares com boa linha de visão: fim de corredor, janela, atrás de portas), esconderijo (8+), ponto_item (15+), rota_cacador (20+ pontos ligados por NavigationMesh), luz_piscar (as luzes principais de cada cômodo, em grupo).
3. Iluminação: quase tudo escuro. Luzes pequenas e quentes (vela, abajur) com sombra só nas que importam. Se der, LightmapGI assado nos cômodos para ficar bonito e leve. Neblina baixa barata (sem volumétrica pesada no preset Médio/Baixo).
4. Pós-processamento: granulado de filme, vinheta, leve desfoque nas bordas. Tudo em UM script/shader final que dá para ligar e desligar por configuração (assim depois testamos um estilo PS1 trocando só isso). Opção "Qualidade" desliga o que for pesado.
5. Materiais: PBR de ambientCG ou Poly Haven (CC0) nas paredes, piso e madeira, com sujeira. Registre tudo em assets/LICENCAS.md.
6. Áudio de ambiente (em camadas, posicionado em 3D): vento, madeira rangendo, goteira no porão, relógio distante. Poucas músicas; silêncios longos. Sino das horas (6 badaladas diferentes ou o mesmo som com reverb).
7. Observador (só o visual): eu já criei scenes/observador.tscn + scripts/observador.gd com um corpo de teste (cápsula pálida). TROQUE o corpo por um humanoide pálido (pode ser o Père Matthieu com roupa/pele de defunto, ou outro, o mais simples que fique bom na luz fraca), mas MANTENHA no scripts/observador.gd: `signal sumiu`, `func desvanecer(duracao)` (some devagar: transparência/escuro, vários materiais se precisar) e `func encarar(pos_alvo)`. A cabeça deve virar devagar até o jogador (LookAtModifier3D no osso da cabeça, corpo girando bem mais devagar). Ele não anda. Quem decide quando aparece/some é o servidor (scripts/noite.gd); não mexa nisso.
8. Teste de FPS e capturas de tela da casa em Baixo/Médio/Alto (1280x720). Meta: Médio >= 50 FPS no seu notebook.

## Entrega
Ao terminar: docs/RELATORIO_RODADA_16.md com capturas, FPS, licenças usadas e o que ficou de fora. Diga qualquer limite do que você não conseguiu fazer em vez de entregar algo feio escondido.
