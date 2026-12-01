# Loop visual dos cenários

A [Level_1](../Projeto/Scenes/Fases/Level_1.tscn) usa camadas com limites calculados a partir da composição editada na Godot. Adicionar, remover ou reposicionar sprites antes de executar a fase atualiza o período de repetição, sem informar um comprimento total em pixels.

## Do sistema antigo à composição por camadas

Antes, [esteira.gd](../Projeto/Scripts/esteira.gd) movia o nó `Esteira` inteiro a 400 px/s e somava `8865` à sua posição quando ultrapassava esse limite. Esse valor correspondia à largura de uma textura de estrada, mas não acompanhava a extensão real da fase editada. Prédios, cruzamento, fundo e até o corpo físico do chão recebiam o mesmo reposicionamento.

A raiz permanece fixa e coordena as faixas. Cada [SceneryLoopLayer](../Projeto/Scripts/scenery_loop_layer.gd) mede os elementos editados. As faixas livres, como o céu, usam [Parallax2D](https://docs.godotengine.org/en/stable/classes/class_parallax2d.html) para repetir o desenho. Nas fases com cruzamentos, a [composição das esquinas](../Projeto/Scripts/scenery_corner_composition.gd) usa as medidas da estrada e dos prédios para encaixá-los entre cruzamentos. Cada faixa conserva a própria largura de repetição.

| Nó em `Esteira` | Responsabilidade |
| --- | --- |
| `Ceu` | Repete a composição de fundo existente em `Painel`, incluindo as duas `TextureRect`. |
| `Predios` ou `Quadras` | Repete grupos inteiros de fachadas nos intervalos livres entre esquinas. |
| `Estrada` | Repete os sprites da estrada e cede a pista nos intervalos de cada esquina. |
| `Chao` | Mantém o `StaticBody2D` fixo. A superfície horizontal de `WorldBoundaryShape2D` acompanha toda a estrada na altura do topo do colisor original, inclusive quando o jogador solta D e é levado para a esquerda. |
| `Percurso` | Posiciona uma esquina completa no fim de cada período da estrada e controla a passagem pelas esquinas adicionais. |
| `EventosVisuais` | Desloca eventos avulsos, como a chegada em casa. |

Carros, jogador, HUD e power-ups continuam fora das faixas repetíveis. Os carros mantêm seu movimento próprio de 700 px/s e seus corpos e áreas de dano existentes. A refatoração não acrescenta spawners nem altera pulo, dash, dano ou combate.

## Como os limites são obtidos

Cada filho direto da camada é um trecho: um `Sprite2D` ou um grupo `Node2D` contendo visuais estáticos. O sistema percorre seus descendentes e transforma os retângulos desenhados para o espaço local da camada.

- Para `Sprite2D`, usa `get_rect()`, incluindo centralização, offset, região e dimensões do frame.
- Aplica as transformações dos grupos e sprites, incluindo escala, espelhamento, rotação e posição.
- Para `TextureRect`, mede o retângulo do controle transformado. São aceitos os modos `Scale` e `Tile`; coloque o controle dentro de um grupo `Node2D`.
- Visuais ocultos ou sem textura não ampliam os limites.
- A largura entre a menor borda esquerda e a maior borda direita determina o período. Não há soma manual nem constante de comprimento.

Ao iniciar, o conteúdo é normalizado em X dentro do repetidor. A altura, escala, `z_index` e ordem de desenho dos elementos são mantidos. O deslocamento fica limitado ao período por uma operação modular, inclusive quando um passo atravessa várias voltas. A fase usa um `float` de 64 bits separado do `Vector2` de renderização para evitar acumular arredondamentos a cada passo. A quantidade de repetições visuais é ajustada à janela e à transformação da camada, permitindo faixas menores que a tela.

Os limites são calculados ao iniciar a fase. Este fluxo cobre a edição no editor seguida de uma nova execução; não fornece reconstrução automática para adicionar, remover ou redimensionar trechos durante a partida.

## Editar a fase na Godot

1. Abra `Projeto/project.godot` e a cena `Level_1.tscn`.
2. Adicione, duplique ou instancie um sprite em `Esteira/Estrada` ou `Esteira/Predios`. Para um trecho com várias peças decorativas, agrupe-as em um `Node2D` filho da camada.
3. Posicione os trechos visualmente. A ordem espacial em X define a sequência; a ordem dos nós na árvore continua definindo a ordem de desenho.
4. Confira os contornos e os avisos da camada. Se desejar uma faixa sem espaços entre os retângulos dos trechos, selecione a camada e use **Encaixar trechos no eixo X** no Inspetor.
5. Salve e execute a fase. Os limites são reconhecidos automaticamente.

Remover um trecho só exige removê-lo da cena. Se a remoção deixar um espaço entre os restantes, reposicione-os ou use o botão de encaixe. Para reorganizar, mova os trechos no eixo X e, se necessário, encaixe novamente.

O botão ordena os trechos pela borda esquerda atual e aproxima cada um do anterior, preservando o início da faixa. Altera somente a posição X dos filhos diretos; mantém Y, escalas, espelhamento e a ordem da árvore. No editor, a operação participa do histórico de desfazer/refazer. Ele não é executado automaticamente durante a partida e não corrige o desenho da arte.

Na migração da `Level_1`, os prédios e os cinco sprites de estrada foram encaixados horizontalmente, preservando os sprites adicionados na composição existente. As pequenas diferenças de posição e escala vertical entre os sprites de estrada foram uniformizadas pelo primeiro sprite para corrigir as emendas; as alturas dos prédios, do cruzamento e do semáforo foram preservadas.

### Avisos e opções do Inspetor

| Opção da camada | Uso |
| --- | --- |
| `Speed Multiplier` | Multiplica o deslocamento recebido da esteira; começa em 1 em todas as camadas. |
| `Warn Overlaps` | Avisa sobre sobreposições entre os retângulos dos trechos. Desative somente quando elas fizerem parte da composição desejada. |
| `Warn Vertical Seams` | Compara as bordas superior e inferior de trechos vizinhos; está ligado na estrada. |
| `Seam Tolerance` | Tolerância dos avisos geométricos, inicialmente 0,25 px. Não altera o comprimento nem move os sprites. |
| `Show Editor Bounds` | Exibe contornos dos trechos e da faixa; espaços horizontais aparecem em vermelho. |

Os avisos indicam o nome do trecho e o tamanho da lacuna ou sobreposição, incluindo lacunas horizontais entre os retângulos de sprites dentro de um grupo. Rotação, inclinação e textura ausente também geram avisos. O sistema mantém a posição editada e informa o problema; não preenche espaços silenciosamente.

Os retângulos incluem as margens transparentes das texturas. Além disso, um grupo com várias peças pode ter espaços internos, e o retângulo de um sprite rotacionado pode conter áreas sem desenho. Por isso, limites corretos não comprovam que as cores, silhuetas ou marcações de duas artes encaixam. Confira visualmente as emendas, inclusive a passagem do último trecho para o primeiro. Para encaixes horizontais de estrada, prefira peças sem rotação e com bordas compatíveis.

## Cruzamentos, parada e retomada

Selecione **Esteira → Percurso → Ciclos** no Inspetor. O valor inclui o primeiro ciclo. Em **Modelos**, escolha as cenas de esquina na ordem desejada. Se houver mais ciclos que modelos, a sequência de modelos recomeça. As fases atuais usam [a esquina da ida](../Projeto/Scenes/Outros/esquina_ida.tscn) e [a esquina da volta](../Projeto/Scenes/Outros/esquina_volta.tscn), com duas variantes de fachada. Cada ocorrência é uma instância completa e tem estado próprio.

A faixa `Estrada` com multiplicador de velocidade 1 determina o comprimento do ciclo. O sprite filho `Esquina` delimita onde a pista convencional dá lugar à arte do cruzamento. Nas esquinas automáticas, sua borda direita coincide com o fim do período. A origem do modelo continua sendo a referência de parada. O percurso emite `esquina_alcancada(esquina, automatica)` uma vez quando a origem chega à linha configurada.

Em **Esteira → Fachadas**, associe a faixa que acompanha a rua. Cada cruzamento reserva a largura da travessa e o espaço das fachadas do modelo. A esteira encaixa prédios inteiros nos intervalos restantes e instancia apenas as peças visíveis. Use um `Node2D` filho da faixa para agrupar peças que precisem manter o espaçamento ou uma sobreposição intencional. Junto às esquinas, as fachadas acompanham a velocidade da pista. O multiplicador da faixa influencia o deslocamento no interior das quadras. O céu continua independente.

As fachadas convencionais são comparadas pela textura, inclusive nas emendas do loop e junto às fachadas da esquina. Quando necessário, a composição troca um sprite individual por outro da própria faixa que caiba no mesmo espaço. O novo sprite mantém a proporção e fica apoiado na mesma altura. Grupos decorativos permanecem inteiros. Quando o encaixe impede uma troca, a Godot avisa durante a execução.

### Montar um modelo de esquina

1. Use um `Node2D` com um `Sprite2D` filho direto chamado `Esquina`. Mantenha o sprite sem rotação, com escala positiva e a textura completa. O espaço transparente logo acima da calçada frontal permite medir a largura da travessa.
2. Nomeie os sprites de fachada com o prefixo `Fachada`. Posicione-os nas laterais da abertura. A composição mede esses sprites junto com a abertura da rua.
3. Use sprites de estrada sem rotação ou espelhamento, encaixados em X e com a mesma altura de calçada e asfalto. As cenas atuais usam `estrada.png` e `esquina.png`. São usadas as linhas efetivamente desenhadas na arte para alinhar o topo da calçada, o início do asfalto e a faixa horizontal. A marcação convencional continua nas laterais da travessa.
4. Para uma arte com outra geometria, atribua ao sprite `Esquina` um `ShaderMaterial` com [esquina_encaixe.gdshader](../Projeto/Shaders/esquina_encaixe.gdshader). Em `Linhas Esquina`, informe as quatro alturas normalizadas da nova arte medida a partir do topo. Em ordem, elas são o topo da calçada frontal, o início do asfalto e o início e fim da faixa horizontal. Em `Linhas Estrada`, informe os três últimos pontos na textura reta. Os modelos atuais usam os valores medidos nas artes originais.
5. Abra o modelo de esquina, selecione o `Sprite2D` **Profundidade** e arraste o PNG transparente para **Texture** no Inspetor. Em `esquina_avenida.tscn` e `esquina_bairro.tscn`, o sprite é herdado e a textura pode ser definida em cada variante. Mantenha-o antes da pista e das fachadas na ordem de desenho.
6. Com escala 1, use como ponto de partida uma tela de **448 × 224 px** para os modelos da volta, com ponto de fuga em **(224, 136)** na imagem. Para `esquina_ida.tscn`, use **704 × 224 px**, com ponto de fuga em **(352, 136)**. O sprite tem `Offset Y = -24` para colocar esse ponto na origem do nó. Deixe o corredor da rua e o céu transparentes. Se usar outro tamanho de tela, ajuste o **Offset** para alinhar o ponto de fuga ao da estrada.

Para inserir uma esquina adicional, arraste uma cena de esquina para **Esteira → Percurso → Adicionais** e mova a instância no viewport 2D até o X desejado no percurso. Preserve a altura do modelo correspondente à fase. Uma adicional sobreposta à pista de outra esquina gera um aviso e é descartada nessa execução. Na fase 4, cada adicional aciona sua própria parada. A corrida retoma em direção à próxima esquina estrutural.

A `Level_1` usa um ciclo e para ao final do percurso. Na `Level_4`, os três ciclos de 20.800 px levam 40 s cada a 520 px/s. Após o último combate há uma reta de 15 s até a casa. Ao reduzir a contagem, a reta final segue o último encontro configurado. Ciclos além do terceiro usam o perfil de maior dificuldade. Carros e coletas conservam suas cenas e seus controladores.

A raiz conserva o grupo `esteira`, a propriedade `CAR_SPEED` e `get_scroll_speed()`, usados pelos sistemas existentes. Um controlador pode parar e retomar as camadas e os visuais de eventos por esta API:

```gdscript
$Esteira.set_scrolling_enabled(false)
# Ao retomar a corrida:
$Esteira.set_scrolling_enabled(true)
```

Zerar `CAR_SPEED` ou desativar o processamento de física da esteira também impede seu deslocamento. `get_scroll_speed()` retorna zero quando a esteira está parada, preservando a consulta dos power-ups. A retomada continua da posição atual; nenhuma faixa é reiniciada. Essa API controla o cenário e não substitui o controle próprio de carros, inimigos ou outros sistemas de uma batalha.

**Lacuna preexistente, verificada em 13/11/2026:** a cena `Level_1` não possui controlador de batalha, temporizador de parada ou spawner conectado. `Esquina` e `Semáforo` são sprites sem gatilhos. O script `level_1.gd` permanece desconectado e referencia recursos ausentes. A regra de 20 segundos de corrida seguidos de 60 segundos de combate continua confirmada no [GDD](GDD.md), mas não é um fluxo implementado ou validado por esta refatoração.

Eventos futuros de gameplay devem ficar fora das faixas repetíveis e conservar seu próprio estado. Não vincule a progressão da fase à posição modular de uma camada visual.

## Conteúdo permitido e reutilização

Dentro de uma camada, use somente `Node2D`, `Sprite2D` e `TextureRect` estáticos, sem scripts próprios. Corpos físicos, `Area2D`, temporizadores e outros tipos são identificados como incompatíveis: a camada avisa e não ativa a repetição. A opção `Top Level` também é recusada, pois ignora a transformação do grupo.

Para outra fase de corrida:

1. Crie uma raiz `Esteira` com `esteira.gd`.
2. Adicione filhos `Node2D` com `scenery_loop_layer.gd` para cada faixa visual independente e construa seus trechos no editor.
3. Mantenha a colisão do chão fixa e os objetos de gameplay fora das camadas. Se houver visuais que devam passar uma vez, coloque-os no filho `EventosVisuais`.
4. Preserve `Speed Multiplier = 1` para acompanhar a velocidade principal, ou configure outra relação somente quando o design da fase exigir.
5. Para configurar cruzamentos, copie o nó `Percurso` e seu filho `Adicionais` de uma das fases. Mantenha o percurso como irmão de `Estrada` e as escalas horizontais do percurso e do grupo de adicionais em 1. Use o multiplicador 1 na estrada, associe **Fachadas** no Inspetor da esteira e configure os modelos, o número de ciclos e a linha de parada.
6. Conecte `esquina_alcancada` ao controlador de batalha da fase, se aplicável. A opção `Parar no Fim` interrompe a esteira ao passar a última borda de pista pela linha configurada. Desative-a se houver uma reta final controlada pela fase, como na volta para casa.

O controlador reconhece as camadas filhas pelo tipo `SceneryLoopLayer`. Na `Level_1`, [tutorial.gd](../Projeto/Scripts/tutorial.gd) mantém a esteira parada até o primeiro comando de movimento. Quando o primeiro carro entra na tela, a instrução de salto pausa a esteira novamente. O comando de salto retoma a corrida do mesmo ponto. Para ajustar a velocidade da corrida no Inspetor, selecione `Esteira` e altere `CAR_SPEED`. O jogador e os carros do tutorial consultam `get_scroll_speed()`. A cena avulsa `Tutorial.tscn` conserva seu deslocamento de faixa única.

## Arquivos da refatoração

| Arquivo | Alteração |
| --- | --- |
| [scenery_loop_layer.gd](../Projeto/Scripts/scenery_loop_layer.gd) | Medição automática, repetição nativa, diagnósticos e encaixe no editor. |
| [esteira.gd](../Projeto/Scripts/esteira.gd) | Coordenação do deslocamento e API de parada, sem comprimento fixo nem movimento da raiz. |
| [Level_1.tscn](../Projeto/Scenes/Fases/Level_1.tscn) | Camadas visuais, composição encaixada e separação entre estrada, piso físico e cruzamento. |
| [level_1_loop_test.gd](../Projeto/Verification/level_1_loop_test.gd) | Regressão do loop na fase com o tutorial integrado. |
| [GDD.md](GDD.md) | Registro do escopo técnico autorizado e da diferença entre regra de batalha e implementação atual. |

## Validação

O roteiro versionável está em `Projeto/Verification`, pois a pasta `Projeto/Tests` já é ignorada pelo repositório. Execute a partir da raiz:

```text
Godot --headless --fixed-fps 60 --path Projeto --script res://Verification/level_1_loop_test.gd
Godot --headless --fixed-fps 60 --path Projeto --script res://Verification/percurso_esquinas_test.gd
Godot --headless --fixed-fps 60 --path Projeto --script res://Verification/level_4_test.gd
```

O teste percorre as instruções de movimento e salto, atravessa três emendas de cada camada e recarrega a fase. Ele verifica as velocidades, a retomada dos eventos e dos power-ups, a transformação do chão e a identidade dos nós. Em modo headless, o teste emite o sinal de entrada na tela do carro. Remova `--headless` para testar também a detecção de visibilidade pelo renderizador.

A suíte de geometria da implementação original está no commit `8d21d90`, no caminho `Projeto/Verification/scenery_loop_test.gd`. O resultado abaixo pertence àquela versão.

**Resultado da execução em 13/11/2026:** 72 verificações aprovadas no Godot 4.7.1 em modo headless, incluindo 18.000 passos numa faixa de 44.325 px, com erro de fase inferior a 0,02 px, e parada/retomada do power-up real da cena preservando sua velocidade própria. A cobertura automatizada verifica geometria e estado dos nós, sem comprovar aparência nem uma sessão prática de colisões. A `Level_1` também carregou e executou por 180 passos em modo headless.

O motor registrou um erro preexistente ao ler os certificados do Windows. Os testes de conteúdo inválido produziram os avisos esperados. Na execução direta da cena, o áudio MP3 ativo também deixou um aviso de recurso em uso ao sair; a bateria desliga o autoplay antes de instanciar a fase e encerra sem esse aviso.

A regressão pelo roteiro local antigo `Projeto/Tests/power_ups_test.gd` foi tentada, mas interrompida: ele referencia `res://Scenes/Personagens/inimigo.tscn`, ausente no checkout atual. Esse impedimento é anterior à refatoração e não permite afirmar aprovação daquela bateria completa.

Permanecem para teste manual:

- Rodar por várias voltas de cada camada e inspecionar emendas, transparências, lacunas, sobreposições, tremores e marcações da estrada.
- Adicionar e remover artes reais de larguras diferentes no editor, reorganizar, usar encaixe e desfazer/refazer, salvar e executar novamente.
- Parar e retomar a esteira antes, durante e depois da passagem do cruzamento; conferir todas as alturas e a ordem visual.
- Jogar as interações com veículos: subir, andar, saltar, sair, colidir lateralmente e usar dash, verificando também dano e coleta de power-ups.
- Quando houver controlador de batalha conectado, testar a transição completa de corrida para combate e retorno, com seus gatilhos e spawns. Esse fluxo não existe na cena atual e não é comprovado pelo teste de pausa do cenário.
