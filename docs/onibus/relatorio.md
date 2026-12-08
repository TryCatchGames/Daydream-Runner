# Ônibus da UFPel e pontuação de corrida

Implementação de 08/12/2026. O placar recebe **15 pontos pelo buraco**, **50 pelo carro** e **100 pelo ônibus** depois de uma esquiva completa. Com Double Points ativo nesse instante, os ganhos passam a **30**, **100** e **200**. A fonte de combate continua usando seus valores anteriores. O total segue pelo fluxo de resultados e ranking, inclusive pelo Perfect Run quando aplicável.

**Revisão após playtest.** O sprite passou de 462 × 158 px para 577,5 × 197,5 px, com o mesmo apoio das rodas. A frente sólida vertical impede que o pulo simples seja empurrado para o teto. O novo teto fica a 186 px da pista e pode ser usado como plataforma para completar a travessia. As medidas e imagens abaixo registram a primeira entrega.

## Sprite e animação

O ônibus foi desenhado em uma grade nativa com primitivas rasterizadas pixel a pixel. A foto orientou a silhueta rodoviária, a dianteira inclinada, o retrovisor em arco e a curva da faixa azul sobre a carroceria branca. As referências da frota orientaram os contornos azul-escuros, as três faixas de luz e sombra na lataria, os reflexos diagonais, os aros e os faróis âmbar. As cortinas azuis aparecem em grupos de pixels no vidro. A inscrição **UFPEL** foi desenhada da esquerda para a direita e o brasão foi simplificado.

Na revisão lado a lado, aumentei a altura das janelas e dos painéis inferiores para distinguir o ônibus dos carros grandes mantendo a mesma escala de pixel. O ônibus segue os sedãs, que animam as rodas em dois quadros a 12 fps. O jipe verde tem quatro quadros e o Shiny reaproveita quadros dos sedãs. A dianteira, o para-brisa e os faróis aparecem à esquerda no jogo. A traseira e as lanternas ficam à direita. As capturas das fases 2 e 4 foram feitas no renderizador Forward+.

| Arte | Medida ou configuração |
| --- | --- |
| Cada PNG | 232 × 79 px, com transparência binária |
| Área desenhada no jogo | 462 × 158 px, escala 2× e filtro Nearest |
| Animação | Dois quadros, loop a 12 quadros/s, 83 ms por quadro |
| Diferença entre os PNGs | 20 pixels, todos nos cubos das rodas. O canal alfa e a carroceria são idênticos |

**Arte.** [Fotografia](ufpel.png) · [Prancha comparativa](comparativo.png) · [Quadro 1](../../Projeto/Sprites/frames/OnibusUFPel/OnibusUFPel_1.png) · [Quadro 2](../../Projeto/Sprites/frames/OnibusUFPel/OnibusUFPel_2.png)

**Capturas.** [Fase 2](fase_2_pulo.png) · [Fase 4](fase_4_pulo.png) · [Esquiva de +200](fase_4_double_points.png)

## Colisão e janela de pulo

A cena usa o mesmo corpo móvel dos carros. O polígono sólido permite pousar no teto. A região de dano acompanha a dianteira inclinada e o contato usa o dano padrão de 1 HP. Os dois polígonos são fixos durante a animação.

| Geometria ou medição | Resultado |
| --- | --- |
| Polígono sólido | 454 × 140 px na caixa delimitadora |
| Área perigosa frontal | 82 × 124 px na caixa delimitadora |
| Extensão monitorada para concluir a passagem | 459 px em X |
| Altura do teto, a partir da pista | Até 150 px |
| Cápsula do jogador na escala de jogo | 43,2 × 96 px |
| Pulo simples, medido pelos pés da cápsula | 107,1 px. Ápice em 0,37 s e pouso em 0,85 s |
| Pulo duplo, segundo toque no quadro 23 | 214,1 px. Segunda subida de 0,37 s. Ápice em 0,75 s e pouso em 1,43 s desde o primeiro salto |

O teto fica 43 px acima do alcance do pulo simples e cerca de 64 px abaixo do ápice medido com o segundo salto. Ao avançar, o jogador tem cerca de **0,56 s de sobreposição horizontal na fase 2** e **0,60 s na fase 4**, incluindo sua própria cápsula. Os veículos usam 700 e 740 px/s, respectivamente. A esteira usa 520 e 600 px/s.

Na matriz de pulo, os segundos toques nos quadros **18**, **22** e **26** permitiram travessias completas com os primeiros saltos iniciados, respectivamente, **20–26**, **23–29** e **26–32 quadros** antes da chegada. A amostragem foi de três em três quadros a 60 Hz, em três posições horizontais e com avanço de 100 px/s sem dash. A validação de campanha também executou a travessia com o jogador e o spawner reais de cada fase, incluindo o avanço de 200 px/s da fase 2. Ficar em ponto neutro aumenta o tempo de sobreposição, já que a esteira carrega o jogador para a esquerda. A rota de esquiva testada avança em direção ao veículo.

## Spawn e configuração

Na cena das fases 2 e 4, selecione **CarSpawnManager → Ônibus**. `Bus Enabled` controla a presença, `Bus Scene` define a cena e `Bus Spawn Chance Percent` começa em **10% por escolha elegível de abertura de sequência**. Cada ônibus ocupa uma sequência própria, com **pelo menos três carros entre ônibus**. `Bus Safety Spacing` começa em **780 px**. `Bus Score Override` permite mudar o valor por fase e usa o valor da cena quando está em −1.

O gerenciador compara os tempos de chegada e liberação das bordas dos obstáculos nas duas extremidades da faixa jogável. Com 780 px, a folga equivale a 1,11 s na fase 2 e 1,05 s na fase 4 para uma posição fixa. O espaçamento também reserva a aterrissagem em relação aos buracos, cujo spawn pode ser adiado. Quando o ônibus não cabe antes do próximo semáforo ou do final, a escolha continua com a frota regular. A frente aparece à direita e o marcador discreto na borda ajuda quem está adiantado no percurso, onde a carroceria levaria mais tempo para entrar no enquadramento.

Na raiz de [onibus_ufpel.tscn](../../Projeto/Scenes/Carros/onibus_ufpel.tscn), ajuste `Score Points`, `Score Enabled` e `DAMAGE`. Os carros usam as mesmas opções no script compartilhado. No buraco, selecione **ObstaclePass → Points** em [poste_caido.tscn](../../Projeto/Scenes/Outros/poste_caido.tscn). A fase 1 pontua o tráfego e os buracos dos trechos de corrida depois do exercício guiado. O carro demonstrativo do tutorial mantém o fluxo da lição. O ônibus foi habilitado somente nas fases 2 e 4.

## Detecção e feedback

O [ObstaclePass](../../Projeto/Scripts/obstacle_pass.gd) registra se a ocorrência começou à frente do jogador. A cada passo de física, compara os deslocamentos da cápsula e das formas de dano com uma varredura relativa. Usa também o contato relatado pela própria área. A passagem só é encerrada com ganho quando a borda traseira do obstáculo fica atrás de toda a cápsula. Contato, retirada do obstáculo e encerramento da corrida consomem ou cancelam a ocorrência. Voltar e cruzar de novo o mesmo objeto não reabre a ocorrência. A colisão observada permanece válida durante o dash, a Invencibilidade e os i-frames, independentemente do dano aplicado. [API Shape2D da Godot](https://docs.godotengine.org/en/stable/classes/class_shape2d.html#class-shape2d-method-collide-with-motion).

As fases atuais instanciam cada veículo e buraco na corrida. Para outro obstáculo, associe um `ObstaclePass` à `Danger Area`, preencha `Points` e, se houver uma plataforma, informe seu `Clearance Polygon`. Se um futuro loop reaproveitar um obstáculo, chame `begin_occurrence()` após o reposicionamento para uma nova volta. [Sistema de score](../SCORE.md).

O [HUD](../../Projeto/Scripts/score_hud.gd) usa a fonte e a cor de ganho do painel para escrever o valor efetivo próximo ao Ninjinha. A etiqueta sobe 32 px e desaparece em 0,58 s, com fonte ligeiramente maior nos ganhos a partir de 100. O efeito é visual e o pulso existente do placar acompanha a atualização. A versão atual da frota já tinha o pulso do placar para os inimigos, enquanto a etiqueta flutuante foi implementada para as esquivas.

## Impacto estimado e testes

Cinco simulações com sementes distintas em cada fase usaram os spawners e os percursos de campanha. O jogador ficou dentro da tela com proteção para completar o percurso e contar as gerações. A coluna de corrida aplica os valores de base a todos os objetos gerados. É um teto aproximado, pois alguns objetos ainda podem estar na pista quando a fase muda de estado.

| Fase | Tempo de corrida | Buracos / carros / ônibus por partida | Pontos potenciais da corrida | Estimativa de combate |
| --- | ---: | ---: | ---: | ---: |
| 2 | 80 s | 7,8 / 31,4 / 1,0 | 1.787 | Até cerca de 2.900 em dois semáforos de 30 s, antes dos itens de tempo |
| 4 | 154 s | 15,8 / 85,4 / 4,2 | 4.927 | Até cerca de 7.200 pelas janelas de reposição dos quatro semáforos |

Os ônibus representaram **3,1%** e **4,7%** dos veículos nas duas amostras. Houve partidas sem ônibus na fase 2, e a menor distância observada entre ocorrências foi de três carros. Os tetos de combate supõem que o jogador libere vagas rapidamente. Double Points dobra somente os ganhos concluídos enquanto estiver ativo e o Perfect Run dobra o resultado da vitória sem dano. Os recordes de partidas antigas e novas passam a coexistir com oportunidades de pontuação diferentes.

Foram exercitados os valores simples e dobrados, a expiração de Double Points, contato com e sem proteção, dash limpo, impacto real da dianteira, passagem em um único passo, reinício, reentrada, objetos atrás do jogador, reutilização e cancelamento na parada. A validação física inclui carro seguido de ônibus, ônibus seguido de carro e buraco antes e depois do ônibus. Os dois quadros em loop também foram verificados com o jogo pausado. A gravação e a leitura real do ranking em processos separados preservaram o registro anterior em cada fase.

| Verificação | Resultado |
| --- | --- |
| `obstacle_pass_test.gd`, Godot 4.7.1 a 60 Hz | 86 verificações aprovadas |
| Resultado e ranking em armazenamento isolado | 17 verificações na gravação e 2 na reabertura |
| Capturas nas cenas de campanha, Forward+ | 12 verificações aprovadas |
| Subida do pulo e dash defensivo | 16 e 78 verificações aprovadas |
| Jump Buffering, Fast Fall, spawner antigo e loop da fase 1 | Os mesmos problemas se repetiram em uma cópia de `HEAD` |
| Testes locais antigos de score e power-ups | Em ambas as versões, a referência ausente a `inimigo.tscn` interrompeu os testes e o roteiro de power-ups também acusou falhas de vida extra. A regressão nova exercita o inimigo voador da campanha e a coleta real de Double Points |
| Pacote Windows Desktop | Cena e dois sprites importados presentes. As 86 verificações passaram novamente a partir do pacote |

Para reproduzir o teste de física, execute `Godot --headless --fixed-fps 60 --path Projeto --script res://Verification/obstacle_pass_test.gd`. As capturas vieram de entradas automatizadas na execução renderizada. A avaliação de dificuldade com jogadores reais continua em aberto. A Godot registrou avisos ambientais de certificado e gravação das preferências do editor durante a importação e a exportação.

### Arquivos da entrega

- **Cenas e arte.** `onibus_ufpel.tscn`, `OnibusUFPel_1.png`, `OnibusUFPel_2.png` e seus metadados de importação. Integração em `CarSpawnManager.tscn`, `Level_2.tscn`, `Level_4.tscn`, `poste_caido.tscn` e `hud.tscn`.
- **Lógica.** `obstacle_pass.gd` e `bus_approach_hint.gd`, com seus arquivos `.uid`. Ajustes em `carro_1.gd`, `car_spawn_manager.gd`, `level_2.gd`, `level_4.gd`, `score_system.gd` e `score_hud.gd`.
- **Verificação e documentação.** `obstacle_pass_test.gd`, atualizações de `GDD.md`, `SCORE.md` e `POWER_UPS.md`, a prancha comparativa, as capturas e este relatório.
