# Daydream Runner — Game Design Document

**Subtítulo:** That Guy Who Runs Next to the Car  
**Equipe:** Try Catch Games  
**Consolidação:** 10/11/2026

## 1. Fontes e estado das decisões

Este GDD organiza o resumo fornecido pela equipe e a consulta às dez páginas do [Ten-Pager no Figma](https://www.figma.com/design/spt98GfmGCnoWJVtwND3mM/GDD?node-id=0-1), realizada em 10/11/2026.

Os estados usados neste documento são:

- **Confirmado:** decisão de design expressa no resumo fornecido ou em uma revisão posterior da equipe, identificada neste documento. Não significa que a funcionalidade já esteja implementada ou validada no jogo.
- **Em discussão:** possibilidade mencionada pela equipe, ainda sem definição final.
- **A validar:** informação adicional do rascunho no Figma ou detalhe não especificado no resumo. Sua ausência no resumo não significa rejeição, mas também não permite tratá-la como decisão confirmada nesta consolidação.

O resumo orienta as regras confirmadas. Complementos e diferenças do Figma estão separados na seção 8, com indicação da página de origem. Novas decisões da equipe devem atualizar o conteúdo e seu estado explicitamente.

**Revisão da equipe em 10/11/2026:** o pedido de implementação inicial de score e quatro power-ups, com os esclarecimentos posteriores sobre as cenas, a renovação dos efeitos e o semáforo na `Level_1`, confirma as regras e o escopo inicial registrados na seção 3. Os parâmetros de balanceamento ainda não aprovados continuam em aberto.

## 2. Visão geral — confirmado

Daydream Runner é um runner 2D no qual o jogador controla o **Sr. Ninjinha**, amigo imaginário de um garoto. Enquanto a criança observa pela janela, o ninja corre ao lado do carro pelas ruas de Pelotas, enfrenta inimigos imaginários e amplia seu arsenal ao longo da viagem.

A campanha tem **cinco fases**, acompanhando o tutorial, a ida à escola, um confronto visto pela janela da escola, a volta para casa e o confronto final visto pela janela de casa. Não há uma história anterior elaborada: a premissa e os acontecimentos dessas fases sustentam a aventura.

### Experiência desejada

- **Felicidade da infância:** transmitir a alegria de transformar situações cotidianas em aventuras imaginárias.
- **Liberdade de movimento:** permitir saltos, pulo duplo, dash, Fast Fall e deslocamento para frente e para trás durante a corrida.
- **Ação rápida e lúdica:** combinar desvio de obstáculos, combate e progressão de armas.
- **Mundo vivo e colorido:** representar a imaginação infantil e dar identidade local ao cenário.

### Mundo e personagens

| Elemento | Definição confirmada |
| --- | --- |
| Pelotas | Interpretação da cidade, com prédios que fazem referência a construções locais. As ruas não precisam reproduzir fielmente o mapa real. |
| Sr. Ninjinha | Protagonista jogável, ágil e calado, com a personalidade de um ninja durão. É o amigo imaginário da criança. |
| A criança | Garoto que imagina o ninja e seus adversários enquanto olha pela janela. “A Criança” é uma identificação provisória; dar-lhe um nome continua em discussão. |
| Pai | Conduz o carro e, na volta para casa, segue uma rota diferente da ida. |
| Adversários | Monstros imaginados pela criança, incluindo pequenos demônios voadores e chefes. |

## 3. Regras de jogo confirmadas

### Movimentação e obstáculos

- O jogador pode se deslocar para frente e para trás, pular, executar pulo duplo e usar dash.
- Pulo duplo e dash estão disponíveis desde o início; o tutorial ensina essas ações.
- **Jump Buffering, revisão confirmada em 02/12/2026 a pedido da equipe.** Faz parte da movimentação básica desde o início, incluindo o tutorial, as corridas e as batalhas contra chefes. Um toque em pular feito enquanto o salto está indisponível fica guardado por até 0,15 segundo e é usado uma única vez assim que for possível saltar. O grupo **Jump Buffering** do Inspector permite ajustar a janela e desabilitar a mecânica.
- **Fast Fall, revisão confirmada em 02/12/2026.** A queda acelerada faz parte da movimentação básica desde o início, em todas as fases e nas batalhas contra chefes. No ar, S ou ↓ interrompe a subida e acelera a queda. Soltar a tecla restaura a gravidade normal e preserva a velocidade adquirida. O dash e os pulos têm prioridade. Após pular, é preciso pressionar a ação novamente. A mecânica funciona fora da tela, respeita os bloqueios de movimentação do tutorial e não causa dano, consumo de recursos ou recarga.
- **Balanceamento do Fast Fall a validar.** Os valores iniciais são gravidade de 2,5×, impulso descendente de 250 px/s e limite de 1200 px/s durante a aceleração. O grupo **Fast Fall** do Inspector permite ajustar esses valores e desabilitar a mecânica por instância.
- As velocidades do dash para a direita e para a esquerda devem ser ajustáveis individualmente no início dos scripts do player, como as velocidades de corrida (pedido da equipe em **16/11/2026**). Os valores de balanceamento continuam a validar.
- O dash deve ter recarga para impedir usos consecutivos que permitam planar pela fase (pedido da equipe em **16/11/2026**). **Ajuste provisório de implementação, a validar:** espera de 0,5 segundo após o fim do dash, configurável por `DASH_COOLDOWN` nos scripts do player e do tutorial; um dash em andamento não pode ser reiniciado.
- Nas fases de corrida, os carros são obstáculos a superar com saltos para evitar dano.
- **Ônibus da UFPel, revisão confirmada em 08/12/2026.** A ida à escola e a volta para casa incluem um ônibus rodoviário raro, virado para a esquerda como os carros. A altura exige o pulo duplo na travessia aérea convencional. A frota do tutorial e as arenas das fases 3 e 5 ficam fora dessa distribuição. Raridade, espaçamento e dimensões iniciais são ajustes de implementação a validar em playtest. [Relatório e arte](onibus/relatorio.md).
- **Revisão de geometria após playtest.** A passagem por cima do ônibus a partir da pista deve exigir o pulo duplo pela colisão sólida, inclusive com o dano desativado. O sprite cresce em torno da linha de apoio das rodas e o teto continua disponível como plataforma.
- **Dash defensivo, revisão confirmada em 04/12/2026 a pedido da equipe.** Em toda a campanha, o Sr. Ninjinha atravessa inimigos e chefes e fica imune a dano convencional e ao impacto de ataques durante o dash. Carros e cenário continuam sólidos e os itens continuam coletáveis. A proteção do dash termina com a manobra. Cada corpo inimigo ainda sobreposto volta a colidir quando houver separação. O dash padrão não causa dano nem pontua. A Invencibilidade mantém seus efeitos próprios e o prazo de sobrevivência fora da tela continua fatal.
- **Subida do pulo, revisão confirmada em 07/12/2026 no pedido de responsividade do jogador.** Os dois impulsos chegam mais rápido à altura anterior, com a gravidade normal na descida. O Fast Fall ainda pode interromper a subida. O fator inicial de **1,25** pode ser ajustado para playtests no grupo **Subida do pulo** do Inspector.
- O movimento deve transmitir agilidade e liberdade, mesmo acompanhando um carro em alta velocidade.

A referência a **80 km/h** no resumo descreve a fantasia de velocidade. Ela não estabelece um parâmetro técnico de movimento, uma conversão para pixels por segundo ou uma regra de balanceamento.

### Corrida e combate

- **Revisão confirmada em 02/12/2026 a pedido da equipe.** A animação de corrida usa a cadência definida no recurso SpriteFrames, independentemente da direção do jogador e da velocidade da esteira.
- Os trechos de corrida alternam com combates nas paradas em semáforos.
- **Dash Cancel, revisão confirmada em 07/12/2026 no pedido de responsividade do jogador.** Quando disponível, o dash pode interromper qualquer golpe corpo a corpo em qualquer quadro, no chão ou no ar. O cancelamento encerra a hitbox e a sequência do combo. O disparo de shuriken segue até o fim de sua animação.
- **Proteção após dano, revisão confirmada em 07/12/2026 no pedido de responsividade do jogador.** Um golpe que reduz a vida abre **0,8 s** de proteção contra outros golpes convencionais em toda a campanha. Esse valor substitui os 0,75 s previstos para o jogador na regra anterior da Fase 5. O sprite pisca após o flash branco, e a pausa congela a janela. A duração é ajustável no grupo **Dano** do Inspector. Dash, Invencibilidade e mortes diretas mantêm suas regras próprias.
- Pequenos demônios voadores aparecem para atacar o ninja durante esses encontros.
- **Revisão confirmada em 04/12/2026, a pedido da equipe.** Inimigos terrestres causam um ponto de dano ao entrar em contato com o Sr. Ninjinha. A Invencibilidade derrota o inimigo ao toque e protege o jogador. Na correção de 08/12/2026, o contato com a área ativa do golpe de um inimigo terrestre corpo a corpo passou a contar para esse efeito.
- **Revisão da equipe em 28/11/2026:** o diabo voador se aproxima e mantém distância do ninja, dispara uma bola de fogo a cada **7 segundos**, e cada bola causa **1 ponto de dano**. A bola tem hitbox própria e não pode ser destruída por ataques do jogador.
- Derrotar inimigos gera pontuação. No semáforo da fase 2, o objetivo é derrotar o maior número possível em **60 segundos**.
- A fase 3 interrompe a corrida para uma batalha contra chefe com ataques predefinidos, executados independentemente das ações do jogador.
- A fase 5 contém o chefe final e encerra o jogo. **Revisão confirmada pela equipe em 05/12/2026:** o chefe tem duas fases de combate, com reservas independentes de 30 e 40 HP. A segunda fase usa seu conjunto de animações próprio e inclui uma investida periódica a cada 15 segundos, cujo deslocamento começa no quadro 9. Ao entrar no alcance, o chefe inicia os ataques normais sem espera inicial longa e mantém intervalos curtos entre ações. O contato corporal causa 1 HP sem colisão física entre os personagens; cada golpe válido do jogador causa 1 HP, com proteção do chefe após dois golpes. Os parâmetros de ataques, hitboxes e transição estão na cena e nos scripts do chefe final.

Além do encontro descrito na fase 2 da campanha, a equipe confirmou em **10/11/2026** uma parada de **60 segundos dentro da cena `Level_1`**, após **20 segundos de corrida**, retomando a corrida na mesma cena ao terminar. O tempo de corrida até a parada e a duração da parada devem ser configuráveis. Essa decisão se refere à cena atual; a duração dos semáforos do tutorial e da volta para casa na campanha ainda precisa ser validada. O Figma apresenta uma regra mais abrangente, registrada na seção 8.

### Sobrevivência fora da tela

**Revisão confirmada pela equipe em 02/12/2026.** O indicador da volta para casa é o padrão do jogo. As cenas `Level_1`, `Level_2` e `Level_4` compartilham a cabeça do Ninjinha, a seta e a barra de tempo. Na `Level_1` e na `Level_2`, continuam valendo os cinco segundos a partir da saída completa do quadro do sprite pela esquerda do viewport, com recuo livre. A `Level_4` mantém a detecção pela janela do carro e o limite de recuo.

### Pausa

**Confirmado em 02/12/2026, a pedido da equipe.** Todas as fases podem ser pausadas durante a partida. A tela de pausa permite continuar do ponto em que o jogo parou ou encerrar a partida atual e voltar ao menu principal. Esc, Start/Menu e Options abrem e fecham a tela. B/Círculo também retoma a partida quando a pausa está aberta.

### Controles

**Revisão confirmada em 02/12/2026, a pedido da equipe.** A campanha e suas interfaces podem ser usadas com controle ou com teclado e mouse. No controle, o analógico esquerdo e o direcional movem o Ninjinha, e pressionar para baixo ativa o Fast Fall. A/Cruz salta, X/Quadrado ataca, RB/R1 executa o dash e RT/R2 lança a shuriken. O analógico direito aponta a shuriken em qualquer direção. Na posição neutra, o projétil segue na horizontal para o lado em que o Ninjinha está olhando. Com teclado e mouse, a mira segue o cursor.

Nas interfaces, o analógico esquerdo e o direcional movem o foco, A/Cruz confirma e B/Círculo volta. No campo de nickname do ranking, esquerda e direita selecionam uma posição, e cima e baixo escolhem letras de A a Z e dígitos de 0 a 9. A/Cruz avança após a escolha de um caractere e confirma o nickname completo na última posição. B/Círculo recua ou sai do campo. A digitação pelo teclado continua disponível.

### Transições entre fases

Ao concluir uma fase que tenha uma próxima fase, exibir uma cena de transição com o mapa e o Ninjinha correndo do ponto da fase concluída até o ponto da próxima. Ao terminar a animação, iniciar a fase seguinte. A quinta fase continua encerrando o jogo.

**Revisão confirmada no pedido da equipe em 08/12/2026.** Ao avançar no leaderboard da Fase 5, o jogo exibe os créditos. Sair desses créditos leva ao menu principal. Os créditos abertos pelo menu Extras retornam a Extras.

**Detalhes provisórios da implementação:** os quatro trajetos entre fases são curvas `Path2D` editáveis no viewport 2D da cena `transicao_fase.tscn`; os pontos iniciais são apenas uma prévia visual e precisam ser revisados pela equipe. A duração da corrida permanece ajustável no Inspetor.

### Power-ups

Power-ups aparecem **aleatoriamente durante as fases de corrida** e concedem benefícios variados. Os quatro efeitos abaixo foram confirmados para a implementação inicial pelo pedido e pelos esclarecimentos da equipe em **10/11/2026**.

| Item | Regra confirmada |
| --- | --- |
| **+1 coração** | Recuperar um coração cheio, equivalente a **2 pontos de vida** na representação existente, sem ultrapassar a capacidade atual. Se a vida estiver cheia, conceder um coração extra temporário, consumido pelo dano, sem duração por tempo nem alteração da vida máxima padrão. Permitir até **3 corações extras** inicialmente, com limite configurável no Inspetor (revisão da equipe em **12/11/2026**). |
| **Invencibilidade** | Impedir dano por **10 segundos**, com duração configurável no Inspetor (revisão de **12/11/2026**). Tocar em inimigos comuns durante o efeito os derrota e concede pontuação normalmente, incluindo Double Points quando ativo. Exibir uma leve aura vermelha, diferenciada do feedback de dano, e restaurar o comportamento e o visual normais ao terminar. |
| **Double Points** | Dobrar os pontos de combate e de esquivas concluídas por **10 segundos**, com duração configurável no Inspetor (revisão de **12/11/2026**, estendida à corrida em **08/12/2026**). O ganho usa o multiplicador vigente ao ser concedido. Mostrar no HUD o efeito ativo e o tempo restante. Ao expirar, retomar o ganho normal. |
| **+10 segundos** | Acrescentar **10 segundos** ao tempo restante da parada no semáforo, uma única vez por coleta, atualizando imediatamente o HUD do tempo. A coleta ou ativação desse item fica restrita à parada ativa. |
| **Dash Ofensivo** | Revisão confirmada pela equipe em **08/12/2026**. Por **10 segundos**, o dash padrão causa **1 ponto de dano por inimigo por manobra** ao atravessá-lo, com pontuação de combate normal e suporte a Double Points. O efeito renova ao recoletar e pode continuar na corrida até expirar. O item entra exclusivamente nos sorteios dos semáforos das fases 2 e 4, com **1,25×** o maior peso normal elegível, e usa as oportunidades de coleta existentes. Dano, duração e peso são ajustáveis no Inspetor. [Ten-Pager, página 7](https://www.figma.com/design/spt98GfmGCnoWJVtwND3mM/GDD?node-id=141-149). |

Recoletar **Invencibilidade** ou **Double Points** enquanto o respectivo efeito está ativo **renova sua duração, sem somar tempo**. Os dois efeitos podem atuar simultaneamente. As durações iniciais de 10 segundos foram aprovadas em **12/11/2026** e permanecem configuráveis. Outros ajustes de balanceamento continuam em aberto.

A equivalência de 2 pontos por coração já é usada por [vida.gd](../Projeto/Scripts/vida.gd). A implementação existente em [player.gd](../Projeto/Scripts/player.gd) parte de 6 pontos de vida; preservar esse limite por padrão não estabelece o balanceamento definitivo da campanha. Os corações extras usam um limite separado, inicialmente 3; a capacidade exibida diminui quando eles são consumidos. Um extra pela metade permanece no HUD até perder o ponto restante.

**Revisão de 12/11/2026 — cenas reutilizáveis (pedido da equipe):** Double Points, +1 Vida e Invencibilidade compartilham uma cena-base com coleta única, sprites existentes e flutuação vertical contínua (amplitude e velocidade ajustáveis). Na corrida, deslocam-se para a esquerda com velocidade configurável; na batalha, mantêm a posição horizontal. Os efeitos são independentes e devem ser encerrados na morte, no reinício e no fim da fase. A vida extra usa os mesmos estados cheio, pela metade e vazio do HUD. Consulte [Power-ups](POWER_UPS.md) para cenas, parâmetros e integração.

### Pontuação durante a partida — escopo inicial confirmado

Decisão da equipe em **10/11/2026**:

- Cada inimigo derrotado concede pontos **uma única vez**, mesmo com múltiplos sinais, colisões ou eventos de animação. O valor base deve ser configurável por tipo de inimigo ou em uma configuração central.
- Mostrar o score atual no HUD com boa legibilidade e uma animação curta ao aumentar.
- Exibir perto do inimigo derrotado um pop-up animado que surge, sobe ou flutua e desaparece suavemente. O texto deve mostrar o **valor efetivamente concedido**, já incluindo Double Points quando ativo.
- Manter o score somente durante a partida atual. Esta entrega não inclui persistência, recordes, leaderboard, entrada de identificação nem tela de resultados ou fim de fase.

**Revisão confirmada em 08/12/2026 — pontuação de corrida.** Ultrapassar completamente um obstáculo sem tocar na sua área de dano concede pontos uma vez por ocorrência, com valores iniciais de **15 para buraco, 50 para carro e 100 para ônibus**. Um contato protegido ainda invalida a esquiva. Os pontos usam o placar da fase, entram nos resultados e no ranking e aparecem em um indicador animado perto do jogador. Os valores são ajustáveis para playtest. [Sistema de score](SCORE.md).

**Combo de esquivas, revisão confirmada em 08/12/2026 a pedido da equipe.** Cada esquiva válida soma uma unidade à sequência. A própria esquiva que alcança **5, 10 ou 20** já recebe **1,5×, 2× ou 3×**, respectivamente. A contagem continua acima de 20. O multiplicador vale apenas para obstáculos, é acumulado com Double Points e o ganho é arredondado ao final. A sequência permanece durante pausas, semáforos e esperas, sem expiração. Dano efetivo e morte encerram a sequência, com os pontos e o recorde da tentativa preservados. O HUD acompanha a progressão e os resultados mostram o maior combo positivo da fase. A estatística pertence à tentativa e o ranking continua ordenado pela pontuação. Limites, multiplicadores e opção de desligar a mecânica ficam no Inspector. [Sistema de score](SCORE.md).

### Cenas da implementação inicial — confirmado

**Revisão de 11/11/2026 — HUD e API de score (pedido da equipe):** mostrar o score no canto superior direito do HUD, com sprite de inspiração 16 bits, início em zero e teto padrão de **99999**, modificável. Permitir adicionar e desativar fontes de pontos de forma centralizada e disponibilizar o total para outros sistemas. A apresentação inicial usa `00000`.

**Ajuste provisório de implementação, a validar:** a fonte `enemy_defeated` começa com 100 pontos por inimigo comum, editáveis no Inspector. Esse valor não define o balanceamento final. O estado pertence ao HUD da fase e reinicia ao recriar a cena; `reset()` permite reinício explícito. A API e as instruções estão em [Sistema de score](SCORE.md). A entrega de 11/11 forneceu o painel e a API. Em **12/11/2026**, Double Points passou a integrar esta API; pop-ups de derrota continuam fora desta implementação.

Esclarecimento da equipe em **10/11/2026**: a única cena de fase atualmente destinada ao produto final é [Level_1.tscn](../Projeto/Scenes/Fases/Level_1.tscn). A integração inicial de score, power-ups e semáforo deve ocorrer nela. [FaseBatalha.tscn](../Projeto/Scenes/Fases/FaseBatalha.tscn) é exclusivamente uma cena de teste de combate para os chefes das fases 3 e 5; não integra o produto final nem funciona como a parada da corrida. Essa delimitação das cenas atuais preserva o planejamento de cinco fases da seção 4.

**Revisão técnica em 01/12/2026:** a pedido da equipe, [Level_2.tscn](../Projeto/Scenes/Fases/Level_2.tscn) passa a ser a cena jogável da ida à escola. [FaseBatalha.tscn](../Projeto/Scenes/Fases/FaseBatalha.tscn) continua sendo apenas uma cena de teste.

**Revisão de progressão em 02/12/2026:** ao terminar as etapas do tutorial e chegar ao fim do percurso, a Fase 1 registra sua pontuação no `SaveManager` e segue para a Fase 2. A conclusão da Fase 2 registra sua pontuação e segue para [Level_3.tscn](../Projeto/Scenes/Fases/Level_3.tscn); a vitória da Fase 3 já registra seu resultado e segue para a Fase 4. Naquela revisão, a Fase 4 voltava ao menu até que existisse uma cena própria para a Fase 5.

**Revisão da equipe em 02/12/2026 — arsenal:** a shuriken é obtida ao vencer o chefe da Fase 3 e fica disponível a partir da Fase 4. Seu uso durante a batalha da Fase 3 fica bloqueado.

**Indicador de shurikens, revisão confirmada no pedido de polimento de 08/12/2026.** As cargas disponíveis ficam agrupadas à esquerda. Cada disparo esvazia o último ícone cheio. Só o primeiro ícone vazio mostra o progresso da recarga em andamento, inclusive ao mudar de posição após um disparo.

**Revisão confirmada pela equipe em 08/12/2026 — Portador da Morte:** o chefe da Fase 3 fica imune a dano por 0,5 segundo após receber dois ataques. Golpes durante a janela de imunidade são ignorados.

**Revisão confirmada no pedido de polimento de 08/12/2026.** [Jogar](../Projeto/Scripts/menu_principal.gd) abre diretamente o Tutorial e inicia uma campanha temporária. A progressão e os pontos da campanha ficam em memória até o retorno ao menu. Pontuações de vitórias ainda podem ser registradas explicitamente no ranking conforme as regras de resultados. [Carregar](../Projeto/Scripts/selecionar_save.gd) abre os três slots. Um slot vazio inicia o Tutorial e um slot ocupado abre sua fase atual.

**HUD e derrota, revisão confirmada no pedido de polimento de 08/12/2026.** O HUD usa o combo de esquivas como referência visual. Vida, shurikens e efeitos ficam à esquerda, avisos e nome da fase ao centro, e placar e combo à direita. Apenas os corações disponíveis flutuam. A tela de derrota mantém o cenário visível e apresenta o total da tentativa e, nas fases de corrida com combo, a melhor sequência de esquivas. A partir dela é possível tentar novamente ou voltar ao menu. O ranking continua reservado aos fluxos de vitória.

**Escopo técnico confirmado pelo pedido da equipe em 13/11/2026:** substituir o comprimento fixo do looping da `Level_1` por camadas visuais reutilizáveis com limites automáticos, incluindo estrada, prédios e fundo, preservando a relação de velocidades existente. A repetição visual deve permanecer independente de cruzamentos e eventos de progressão, com objetos de gameplay fora das faixas repetíveis. A organização e o fluxo de edição estão em [Loop visual dos cenários](SCENERY_LOOP.md).

**Diferença de implementação, verificada em 13/11/2026:** `Level_1` contém os sprites de cruzamento e semáforo, mas não possui controlador de batalha ou gatilho de parada conectado. A refatoração fornece parada e retomada do cenário sem implementar esse fluxo ausente. A regra confirmada de 20 segundos de corrida e 60 segundos de combate permanece como requisito, sem ser apresentada como comportamento já validado.

**Revisão confirmada pela equipe em 30/11/2026.** Cada ciclo completo do percurso inclui uma esquina estrutural no final, contando a primeira passagem. A equipe pode posicionar outras esquinas independentes no editor. Carros e power-ups mantêm seu próprio controle. Esta decisão revisa o tratamento dos cruzamentos definido em 13/11.

### Pontuação e ranking — planejamento da campanha

- Ao final de **cada fase**, exibir a pontuação obtida e um ranking dos maiores resultados daquela fase específica.
- Oferecer o registro com nickname aos jogadores que se classificarem no Top 5.
- Os valores finais por inimigo e outras fontes de pontuação ainda precisam de definição. As regras iniciais de ganho por derrota e Double Points estão descritas acima.

**Revisão confirmada pela equipe em 30/11/2026 para a exposição.** O Top 5 é local, offline e independente por fase, seguindo a proposta de ranking no próprio computador da página 9 do Ten-Pager. Empates favorecem o registro anterior. O ranking começa vazio e permite repetir nicknames.

**Revisão confirmada em 07/12/2026 no pedido de correção do leaderboard.** O ranking só salva a pontuação após a confirmação de um nickname com exatamente três caracteres de A a Z ou de 0 a 9. A digitação converte letras minúsculas em maiúsculas e preserva zeros à esquerda. O jogador pode sair da tela de resultados sem registrar a pontuação. O progresso da campanha é salvo na conclusão da fase.

A [tela de resultados](../Projeto/Scenes/Menus/leaderboard_results.tscn) é compartilhada pelas cinco fases. Na [fase 4](../Projeto/Scenes/Fases/Level_4.tscn), a pontuação é congelada no início da corrida final e a tela abre após o ninja sair do enquadramento. Na fase 3, a sequência de vitória com a obtenção da shuriken precede a tela de resultados, que oferece a transição para a fase 4.

**Perfect Run confirmado pela equipe em 05/12/2026.** Em cada uma das cinco fases, incluindo as batalhas contra chefes, vencer sem perder vida em nenhum momento da partida dobra a pontuação acumulada, incluindo os ganhos de Double Points e respeitando o teto. Perder meio coração já encerra a elegibilidade, mesmo que seja recuperado depois. Golpes bloqueados pelo dash ou pela Invencibilidade, coletas de vida e remoções de capacidade extra preservam a elegibilidade. A recompensa só é concedida ao vencer. A celebração exibe o ×2 dourado, confetes e a contagem até o total final, independentemente de posição no Top 5.

**Integração nas cinco fases.** As fases 1, 2, 4 e 5 exibem a celebração na tela compartilhada de resultados. A fase 3 usa a mesma animação na sequência de vitória da janela da escola. Os detalhes de integração e a prévia estão em [Sistema de score](SCORE.md).

## 4. Estrutura das cinco fases

| Fase | Contexto | Conteúdo confirmado | Limites da definição |
| --- | --- | --- | --- |
| **1 — Tutorial** | Introdução às ações do ninja. | Ensinar deslocamento para frente e para trás, salto sobre carros, pulo duplo e dash. Introduzir o combate contra poucos inimigos em um único semáforo. | Duração, número de inimigos e sequência detalhada das instruções não especificados. |
| **2 — Ida à escola** | Viagem de casa até a escola. | Começar com um trecho de corrida em que o desafio é saltar sobre carros e postes caídos para evitar dano. Depois, parar em um semáforo e enfrentar demônios voadores por 60 segundos, buscando o máximo de eliminações para pontuar. | “Primeiros minutos” não determina duração exata. Quantidade total de encontros e duração total da fase não especificadas. |
| **3 — Janela da escola** | A criança observa pela janela da escola. | Batalha sem corrida contra o Portador da Morte, com ataques predefinidos, na linha das referências Hollow Knight e The Messenger. O chefe fica imune por 0,5 segundo após dois ataques. O jogador começa com kunais e encontra a katana vermelha atrás do chefe; ao derrotá-lo, obtém a shuriken que ele deixa. | Aparência, ataques concretos, vida e balanceamento do chefe não especificados. |
| **4 — Volta para casa** | O pai escolhe uma rota diferente da ida. | Fase mais difícil e mais rápida, com mais semáforos no percurso e mais inimigos por semáforo do que na ida. A shuriken já integra o arsenal. | Velocidade, quantidade e duração dos encontros, composição de inimigos e balanceamento não especificados. |
| **5 — Janela de casa** | A criança imagina um adversário muito poderoso pela janela de casa. | Confronto com o último chefe e encerramento do jogo. | Conceito da fase, visual, ataques e comportamento do chefe continuam em discussão. Não aplicar automaticamente o padrão do chefe da fase 3. |

**Revisão audiovisual solicitada pela equipe em 02/12/2026 — período do dia:** as fases 1, 2 e 3 usam iluminação de manhã; as fases 4 e 5 usam iluminação de fim da tarde. Esta revisão registra períodos que não estavam especificados no GDD consolidado para as fases 1, 2, 3 e 5.

**Revisão confirmada pela equipe em 07/12/2026 — Fase 1:** o tutorial tem apenas um semáforo. Depois do encontro, a fase segue para a corrida final.

**Revisão confirmada pela equipe em 07/12/2026 — encerramento da Fase 1:** antes da tela de resultados, exibir um popup explicando que cada fase tem seu próprio Top 5 e que concluir sem sofrer dano dobra a pontuação.

**Fase 5 provisória, autorizada pela equipe em 05/12/2026.** A rota 4 → 5 passa a abrir [Level_5.tscn](../Projeto/Scenes/Fases/Level_5.tscn). O encontro usa o demônio voador e os seus disparos em uma arena na janela de casa, ao pôr do sol. A instância provisória usa 14 pontos de vida, 25 pontos por acerto e os 100 pontos da fonte de derrota existente. Ao vencer, o jogo registra a fase, apresenta os resultados e permite repetir o encontro ou voltar ao menu. O conceito e o balanceamento definitivos do chefe seguem em discussão. `FaseBatalha.tscn` permanece uma arena de teste.

### Ida à escola

**Revisão confirmada pela equipe em 08/12/2026 — reta final:** após o segundo semáforo, a corrida e seus spawns são retomados por uma distância equivalente a 15 segundos na velocidade da fase. A duração é ajustável no Inspector. Durante o trecho, o jogador pode pontuar, coletar power-ups e sofrer dano. Ao chegar à escola, o jogo calcula o Perfect Run, desacelera a esteira e aguarda o Ninjinha sair pela direita para exibir o ranking e oferecer a transição para a Fase 3.

**Implementação da fase 2 em 01/12/2026.** A cena [Level_2](../Projeto/Scenes/Fases/Level_2.tscn) contém uma corrida com carros e postes caídos, uma parada de 60 segundos com `inimigoVoador.tscn`, coletas de power-ups e resultados com ranking local por fase. O spawn de veículos usa a cena independente [CarSpawnManager](../Projeto/Scenes/Spawners/CarSpawnManager.tscn): o primeiro carro da Fase 2 surge após 2 segundos; os veículos seguintes são selecionados por sequência, com chance inicial de 25% para um adicional, chance reduzida pela metade em cada tentativa seguinte, 10 px entre as bordas das colisões e 5% de chance do Shiny por escolha. O intervalo entre sequências é sorteado entre 2,6 e 4 segundos. A lista legada de obstáculos mantém três postes caídos distribuídos no ciclo de nove posições; ela não gera mais carros. Esses valores são parâmetros provisórios do protótipo e ajustáveis, pois o GDD não define frequências nem quantidade total de veículos ou obstáculos. A duração da corrida também não está definida; o protótipo usa a distância até o cruzamento existente e uma parada. A velocidade de 520 px/s, o limite simultâneo de três inimigos, a reposição a cada 2,5 segundos, a vida de dois pontos herdada da cena do inimigo, os intervalos aleatórios de coletas entre 8 e 14 segundos e a oferta de +10 segundos após 20 segundos de combate são parâmetros provisórios e ajustáveis, não decisões de balanceamento. A cena de campanha da Fase 3 é [Level_3.tscn](../Projeto/Scenes/Fases/Level_3.tscn); `FaseBatalha.tscn` continua sendo somente uma cena de teste.

**Revisão solicitada pela equipe em 07/12/2026 — extensão do percurso:** `Level_2` mantém somente as antigas segunda e terceira esquinas, com duas sessões de semáforo. A primeira sessão remanescente começa com um voador e um esqueleto e sorteia reposições entre esses dois tipos; a segunda começa com esqueleto, voador e diabo e sorteia reposições dentro dessa composição. Todos entram pela esquerda ou direita fora da área visível. A duração permanece configurável no Inspector (30 segundos na cena atual). Durante as sessões, carros ativos continuam atravessando as paradas e só são removidos pelo limite normal de limpeza; o gerenciador pausa novos spawns durante o combate. O percurso usa uma tela fixa e move a esteira; as paradas são determinadas pelos marcadores das esquinas, sem uma `Camera2D` específica nesta fase.

### Volta para casa

**Revisão da fase 4 pela equipe em 28/11/2026.** A volta para casa ocorre à tarde. O percurso alterna quatro corridas e três combates em cruzamentos, com a katana e as shurikens disponíveis desde a saída da escola. A chegada em casa leva ao mapa da fase 5. A distribuição dos inimigos e o ritmo devem intensificar o desafio sem aumentar a vida ou o dano dos adversários.

**Seleção de spawns confirmada pela equipe em 04/12/2026.** Cada spawn que usa uma lista de inimigos ou power-ups sorteia uma entrada válida da lista configurada no Inspetor para o trecho ou a corrida. Os sorteios são independentes e podem repetir a mesma cena. Cada entrada válida tem peso unitário, inclusive as duplicadas. Entradas nulas são ignoradas e listas sem opções válidas não geram itens ou inimigos. A revisão de **08/12/2026** acrescenta o peso relativo do Dash Ofensivo às ofertas de semáforo das fases 2 e 4.

**Encerramento confirmado pela equipe.** Na chegada em casa, a esteira desacelera e o Sr. Ninjinha corre para a direita até sair totalmente do enquadramento. A pontuação e a transição para o mapa vêm depois da saída.

**Revisão confirmada pela equipe em 01/12/2026.** Na `Level_4`, o Sr. Ninjinha tem cinco segundos para voltar ao campo visível pela esquerda da janela. Durante a corrida e os combates, ele mantém os controles e recebe dano normalmente. A cabeça no HUD acompanha sua altura e a barra mostra o tempo restante, que congela nas pausas e reinicia ao voltar à janela. Esgotar o tempo causa derrota mesmo com corações ou invencibilidade. A corrida de encerramento desativa a mecânica antes da saída pela direita.

**Balanceamento a validar em jogo.** A primeira montagem da [volta para casa](../Projeto/Scenes/Fases/Level_4.tscn) usava corridas de 45, 45, 30 e 15 segundos. A adaptação de 30/11 usa três ciclos de 40 segundos e conserva a reta final de 15 segundos. Cada semáforo dura 60 segundos, com limites sucessivos de 3, 5 e 7 inimigos. O cenário avança a 520 px/s. Coração, Invencibilidade e Double Points integram o percurso, e o Dash Ofensivo participa das ofertas de semáforo. O relógio segue previsto no escopo de power-ups.

**Implementação provisória de carros em 01/12/2026.** Os trechos de corrida reutilizam o mesmo `CarSpawnManager` da Fase 2, com as mesmas chances, intervalos e seleção de veículos. Cada corrida inicia o gerenciador após 1,4 segundo; ele pausa nos semáforos e é retomado no trecho seguinte. O spawn usa a posição da rua `(1480, 497)`. As listas e os intervalos do sistema de obstáculos existente mantêm seus slots; carros foram retirados desses slots para evitar spawns duplicados, enquanto os postes continuam no ritmo original. Esses parâmetros documentam o protótipo e permanecem ajustáveis, sem confirmar um balanceamento final.

**Demônio do machado, implementação a validar em 04/12/2026.** A [cena do inimigo](../Projeto/Scenes/Personagens/inimigo_demonio_machado.tscn) integra as listas dos três semáforos da Fase 4. O demônio alterna dois golpes com dano no quadro de impacto. Três pontos de vida e um ponto de dano por golpe são ajustes de implementação.

## 5. Progressão e arsenal — confirmado

| Momento | Arma ou habilidade | Papel definido |
| --- | --- | --- |
| Início do jogo | Kunai | Arma inicial de combate. |
| Início do jogo | Pulo duplo, dash e Fast Fall | Recursos de movimentação disponíveis desde o começo. |
| Início da batalha da fase 3 | Katana vermelha | Nova arma recebida como auxílio imaginado pela criança. |
| Vitória sobre o chefe da fase 3 | Shuriken | Recompensa deixada pelo chefe; torna-se arma secundária de disparo, utilizável a partir da fase 4. |

A intenção é que o ninja descubra poderes e fique mais forte ao longo da aventura. Além dos marcos acima, não há uma lista confirmada de habilidades por fase. Dano, alcance, cadência, munição e regras de troca de armas ainda precisam de definição.

## 6. Direção visual e sonora — confirmado

**Entrada do Sr. Ninjinha, revisão confirmada no pedido de polimento de 08/12/2026.** Nas cinco fases, o jogador começa invisível e se materializa antes de receber controle. Nas corridas, o percurso e os spawns aguardam a entrada e as condições da fase. O Tutorial conserva a instrução de movimento e a Fase 4 também aguarda o fechamento do aviso de shurikens.

O jogo deve ser colorido e vivo, com ação rápida e lúdica que reflita a imaginação de uma criança. A felicidade da infância é a emoção central da experiência.

**Direção de arte urbana confirmada no pedido da equipe em 08/12/2026.** O Tutorial apresenta um bairro residencial com comércio de vizinhança. A ida à escola atravessa um eixo de comércio, serviços e edifícios institucionais. A volta para casa passa pelo centro histórico sob a luz do fim da tarde, com a Tributo e a Cotada como marcos do percurso. As fachadas usam vista frontal à altura da rua e tomam Pelotas como referência arquitetônica. A janela da escola conserva seu ambiente aberto e a janela de casa conserva a paisagem de montanhas. O [registro da expansão urbana](FACHADAS_URBANAS.md) reúne a curadoria, as imagens e a validação.

A direção musical busca uma atmosfera de **16 bits**. O resumo relata a seleção de músicas gratuitas encontradas no YouTube ou no itch.io por combinarem com essa proposta; não apresenta uma lista de faixas ou suas licenças. A descrição mais específica de pixel art aparece no rascunho do Figma, registrada na seção 8.

**Revisão confirmada pela equipe em 02/12/2026.** O menu principal tem um alto-falante branco no canto inferior direito que silencia ou reativa sua trilha. O menu de pausa oferece volume de 0% a 100% e restaura o último volume audível das trilhas das fases. Os dois ajustes são independentes e salvos localmente entre sessões. Os efeitos sonoros têm volume independente.

**Revisão confirmada no pedido de trilhas de 07/12/2026.** Cada fase da campanha usa a faixa `Fase-N_OST.mp3` de seu número em `Projeto/Sound Effects/`, em repetição contínua até a tela de resultados ou a saída da fase. O alto-falante do menu agora silencia também as trilhas das fases. O volume das fases continua salvo separadamente e os efeitos sonoros continuam independentes.

**Trilha do menu principal confirmada em 08/12/2026.** O menu principal usa `Menu_OST.mp3` de `Projeto/Sound Effects/` em repetição contínua.

**Opção de CRT confirmada pela equipe em 08/12/2026.** O menu principal permite ligar e desligar o efeito CRT pelo botão de TV ao lado do controle de música. O efeito começa ativado na primeira execução e a preferência é mantida entre cenas e sessões.

## 7. Ideias em discussão

Os itens abaixo são possibilidades, não requisitos aprovados nem funcionalidades garantidas para a entrega.

| Tema | Ideia ou decisão pendente |
| --- | --- |
| Nome da criança | Escolher um nome ou manter a identificação “A Criança”. |
| Cutscenes | Incluir uma apresentação para contextualizar a aventura. É desejável, mas depende do tempo disponível; narrativa e cutscenes não são o núcleo do jogo. |
| Fase final | Desenvolver o conceito e a cena da última fase. A posição do confronto e as regras de combate do chefe final estão confirmadas na seção 3; o restante da fase segue em discussão. |

Os quatro efeitos da entrega inicial e a renovação de Invencibilidade e Double Points foram confirmados e estão na seção 3. Permanecem em discussão outros power-ups e os valores finais de chances de aparição, durações dos efeitos, capacidade de vida e balanceamento.

## 8. Complementos do Figma a validar

O Ten-Pager foi acessado e lido. Os pontos abaixo aparecem nele, mas não estão confirmados pelo resumo ou ampliam seu escopo. Permanecem como referências para decisão da equipe, sem substituir as regras das seções anteriores.

| Tema | Informação do rascunho | Origem no Ten-Pager e tratamento |
| --- | --- | --- |
| Plataforma e público | PC, engine Godot, pixel art de inspiração 16 bits e público de todas as idades. | Página 1. Validar plataforma de entrega, público e especificação visual; a presença do projeto Godot no repositório é um fato técnico, não confirmação dos demais itens. |
| Personagens | Ninja em vermelho e preto; criança explicitamente não jogável. | Página 3. Complementos de caracterização a validar. |
| Duração dos semáforos | Encontros de 60 segundos como regra geral. | Página 4. O resumo confirma esse tempo para o encontro da fase 2; a revisão da equipe de 10/11/2026 também confirma 60 segundos para a parada da cena atual `Level_1`. A generalização para as demais fases da campanha continua a validar. |
| População de inimigos | Máximo de cinco inimigos simultâneos; reposição pode ocorrer fora da tela após uma eliminação. | Páginas 4 e 8. Quantidades e lógica de aparecimento a validar. |
| Fim do semáforo | Inimigos sobreviventes perseguem o ninja quando a corrida recomeça. | Página 4. Comportamento ausente do resumo, a validar. |
| Padrões dos chefes | Ataques predefinidos para chefes. | Página 4. A equipe confirmou em 05/12/2026 as regras próprias do chefe final, registradas na seção 3; a proposta do rascunho não altera os chefes existentes. |
| Moedas | Recolher moedas também gera pontuação. | Página 7. Sistema adicional ausente do resumo, a validar. |
| Variedade de inimigos | Novos tipos de inimigos nas fases posteriores. | Página 8. Validar escopo e comportamentos antes de considerar novos tipos obrigatórios. |
| Distribuição e apresentação | Projeto acadêmico para exposição nos computadores da turma, sem comercialização, microtransações ou conteúdos pagos previstos. Distribuição pública posterior a decidir. | Páginas 9 e 10. Contexto e escopo de distribuição a validar. |
| Prazos | Entrega do GDD em **18/11/2026** e do jogo em **09/12/2026**, sem equivaler a uma data de lançamento público. | Página 10. Datas do rascunho a confirmar com a equipe. |

As referências a HUD, recuperação de vida e power-ups das páginas 6 e 7 deixaram de ser tratadas aqui como propostas pendentes para a entrega inicial. As regras aprovadas posteriormente pela equipe em **10/11/2026** estão na seção 3; essa aprovação não estende automaticamente o escopo a todos os detalhes do rascunho.

## 9. Detalhes ainda não especificados

Estas lacunas indicam decisões necessárias para detalhar a implementação, sem sugerir soluções obrigatórias:

- **Movimento:** funcionamento da corrida, velocidades, altura dos saltos, duração e recarga do dash.
- **Vida e falha:** balanceamento definitivo da vida inicial e máxima da campanha, dano dos carros e inimigos, efeitos do dano, condições de derrota, reinício e continuidade entre fases. A representação e a regra do coração da entrega inicial estão na seção 3.
- **Combate:** valores e limites das armas, comportamento de outros chefes, intervalos e quantidades de aparecimento. As regras do chefe final estão confirmadas na seção 3.
- **Fases:** duração total dos percursos, posicionamento de obstáculos, critérios precisos de conclusão e posições definitivas no mapa de transição. Para a cena atual `Level_1`, já estão confirmados 20 segundos de corrida até a parada e 60 segundos de parada, ambos configuráveis. A exibição da transição após uma fase concluída foi confirmada em 17/11/2026.
- **Pontuação e ranking:** valores finais por fonte e eventual pontuação de moedas. As regras do Top 5 para a exposição estão na seção 3.
- **Progressão:** outros poderes além dos descritos, regras de troca de armas e eventual salvamento do progresso.
- **Áudio:** fontes e créditos correspondentes às faixas aprovadas.

## 10. Documentos relacionados

- [README do projeto](../README.md): apresentação, equipe e materiais visuais.
- [Loop visual dos cenários](SCENERY_LOOP.md): camadas, limites automáticos, edição na Godot, reutilização e validação técnica.
- [GDD no Figma — Ten-Pager](https://www.figma.com/design/spt98GfmGCnoWJVtwND3mM/GDD?node-id=0-1): rascunho consultado como referência complementar.
- [One-Sheet local](../GDD/One-Sheet_%20Daydream%20Runner%20-%20V2.3.png) e [pitch local](../GDD/DayDream%20Runner%20Pitch.pdf): materiais de apresentação existentes. Não foram usados para estabelecer novas regras nesta consolidação.
