# Sistema de score

Na cena [hud.tscn](../Projeto/Scenes/Menus/hud.tscn), selecione **ScoreSystem**:

- `Max Score`: teto padrão 99999. O total começa em zero e nunca ultrapassa esse teto. Reduzir o teto também limita o total atual.
- `Sources`: lista de recursos `ScoreSource`. Cada entrada possui `Id` único, `Enabled` e `Points`. Para criar outra fonte, adicione um recurso e preencha esses campos. Desmarcar `Enabled` ou remover a entrada impede novos ganhos dessa origem sem alterar seus emissores.
- A fonte `enemy_defeated` já recebe as mortes de `inimigo.gd`, uma vez por inimigo. Os 100 pontos iniciais são um ajuste provisório. As cenas que compartilham o HUD também exibem o painel.

## Integrar outro evento

Adicione, por exemplo, a fonte `meu_evento` no Inspector e chame uma vez quando o evento ocorrer:

```gdscript
var score := get_tree().get_first_node_in_group("score_system") as ScoreSystem
if score != null:
    var ganho_real := score.award(&"meu_evento")
```

`award(id, valor)` permite informar um valor calculado (por exemplo, pontos por tipo de alvo). A fonte ainda precisa existir e estar habilitada. A chamada retorna o ganho efetivo após aplicar o teto. Valores negativos, exceto o sentinela padrão `-1` que usa `Points`, não concedem pontos. Use IDs únicos: a primeira entrada correspondente é usada. A prevenção de eventos repetidos pertence ao emissor; o inimigo comum já faz essa proteção.

```gdscript
score.set_source_enabled(&"enemy_defeated", false)
score.set_source_enabled(&"enemy_defeated", true)
```

Essas alterações em execução não modificam os recursos compartilhados nem subtraem pontos anteriores.

O [Double Points](POWER_UPS.md) multiplica `enemy_defeated` e `obstacle_cleared` por 2 antes de aplicar o teto. O multiplicador também vale para valores informados em `award(id, valor)` e usa o tempo restante do efeito no instante do ganho. A derrota por contato durante a invencibilidade passa pelo mesmo caminho de pontuação. Fontes desativadas continuam sem conceder pontos.

### Esquivas na corrida

Adicione um filho `Node` com o script `ObstaclePass` ao obstáculo. Associe a `Danger Area` à sua `Area2D` com formas de dano e defina `Points` e `Score Enabled`. Preencha `Clearance Polygon` quando a plataforma inteira precisar ser ultrapassada, como em um veículo. Carros e ônibus já criam esse componente com os valores indicados na raiz de suas cenas. O buraco usa o componente no Inspector de [poste_caido.tscn](../Projeto/Scenes/Outros/poste_caido.tscn).

Cada instância nova começa com uma ocorrência própria. Em um loop que reutilize a mesma instância, chame `begin_occurrence()` após reposicionar o obstáculo para o início de uma nova passagem. As repetições visuais da estrada dispensam essa chamada. A origem `obstacle_cleared` controla todas as recompensas de corrida no mesmo painel de Score. [Relatório de integração](onibus/relatorio.md).

### Combo de esquivas

Em **HUD → ScoreSystem → Combo Configuration**, ajuste **Enabled**, os três limites e seus multiplicadores. Os padrões são 5 / 1,5×, 10 / 2× e 20 / 3×. Uma configuração inválida usa os padrões na tentativa e registra um aviso. Os limites e multiplicadores precisam ser crescentes. Desativar o combo mantém as recompensas de esquiva, inclusive Double Points.

A origem `obstacle_cleared` avança a sequência antes de calcular o ganho. O valor base é multiplicado pelo combo e por Double Points e só então arredondado e sujeito ao teto. Por exemplo, um buraco vale 23 no nível de 1,5× e 45 com Double Points simultâneo. A sequência avança enquanto houver esquivas com recompensa, inclusive acima do último nível de multiplicador. Ao atingir o teto do placar, o jogo encerra a concessão de pontos e o avanço da sequência. O ganho efetivo alimenta o texto flutuante existente.

[DodgeCombo](../Projeto/Scenes/Menus/dodge_combo_hud.tscn) acompanha o sinal `combo_changed`. A cena expõe cores e tempos de animação e pode ser posicionada no HUD pelos controles de layout. O indicador aparece para sequências ativas e permanece identificado como esquivas durante os semáforos. O sinal `damage_received` dos dois jogadores é emitido quando o dano é aceito e zera a sequência. A vitória captura o maior valor para a tela de resultados. O ranking persiste os mesmos campos de classificação.

Execute `Godot --headless --fixed-fps 60 --path Projeto --script res://Verification/dodge_combo_test.gd` para rodar o [teste de combo](../Projeto/Verification/dodge_combo_test.gd). Para capturas em uma execução renderizada, retire `--headless` e acrescente `-- --capture`.

## Consultar e exportar

```gdscript
var total: int = score.get_score()
var dados: Dictionary = score.export_score() # {"score": 0, "max_score": 99999}
var json: String = JSON.stringify(dados)
score.score_changed.connect(_on_score_changed) # total, maximum
score.points_awarded.connect(_on_points_awarded) # source_id, amount, total
score.reset()
```

O dicionário é uma cópia independente. Leia/exporte antes de trocar a cena, pois o estado é local à fase. Não há gravação automática em disco. `reset()` zera o total, a sequência e o maior combo, preservando as fontes e suas opções em execução. Recriar a cena restaura a configuração do Inspector.

O painel usa a fonte existente `PressStart2P-Regular.ttf`, atualiza por sinal e pisca brevemente ao ganhar pontos. O número de dígitos acompanha limites maiores (mínimo de cinco posições), reduzindo a fonte para caber.

## Perfect Run

A vitória sem perda efetiva de vida dobra o total da partida, incluindo os pontos já ganhos com Double Points, até o limite de `Max Score`. Os dois controladores registram dano aceito em `take_damage()` por toda a vida da cena. Recuperar corações mantém esse histórico. Dash e Invencibilidade bloqueiam o dano antes do registro.

No caminho de vitória, chame `score.finish_victory(player.took_damage)`. O resultado conserva `base_score`, `final_score`, `perfect_run` e `capped`, e reaparece em chamadas repetidas na mesma partida. Passe `final_score` ao `SaveManager` e use `Leaderboard.Run.from_victory()` nas fases com ranking. Em derrota, `score.finish()` congela o total normal.

Em [perfect_run_score.tscn](../Projeto/Scenes/Menus/perfect_run_score.tscn), o nó **ScoreReveal** expõe duração, escala do selo, cores, quantidade e dispersão das partículas, gravidade e intensidade do pulso. O nó **Reward** controla o volume do efeito sonoro.

## Arte

Sprite: [score_panel.png](../Projeto/Sprites/HUD/score_panel.png), gerado pela ferramenta integrada imagegen. Os números são desenhados pelo Godot, não fazem parte da imagem. Prompt utilizado:

> Use case: stylized-concept. Asset type: transparent game HUD sprite for Daydream Runner. Create a single horizontal 16-bit pixel-art score panel, aspect ratio 3:1, tightly framed with tiny transparent margin. Dark navy interior, crisp stepped pixel borders in warm cream and bright red, playful colorful arcade ninja aesthetic. Small pixel lettering "SCORE" centered in the upper quarter. Lower two thirds must be completely empty dark navy space for runtime digits overlaid by the game. No numbers, no icons, no characters, no additional words, no glow or blurred edges. Flat front view, true transparent background outside panel. Pixel-art limited palette.
