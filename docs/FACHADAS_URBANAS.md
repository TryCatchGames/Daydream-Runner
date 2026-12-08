# Fachadas urbanas do Daydream Runner

Expansão solicitada em 08/12/2026. O acervo ganhou **12 fachadas originais, zero variantes e uma mureta de jardim**. A [prancha reúne os originais e os novos sprites](fachadas-urbanas/prancha.png), com as bases alinhadas para comparar silhueta, enquadramento e densidade de detalhes. O [comparativo das fases](fachadas-urbanas/comparativo.jpg) mostra as aberturas anterior e atual, trechos da corrida e a passagem pelos cruzamentos. [Cotada, Tributo e chegada em casa](fachadas-urbanas/marcos-fase-4.jpg) estão em uma prancha à parte.

## Acervo

| Uso | Arquivo | Traço arquitetônico |
| --- | --- | --- |
| Residencial | `Predio_Sobrado_Varanda.png` | Reboco verde, varandas recuadas, venezianas e azulejos. |
| Residencial | `Predio_Residencial_Tijolos.png` | Alvenaria aparente, sacadas diferentes e entrada gradeada. |
| Comércio de bairro | `Predio_Padaria.png` | Toldo listrado, vitrine de pães, porta de madeira e platibanda ornamentada. |
| Comércio de bairro | `Predio_Mercado.png` | Telha cerâmica, azulejo azul e caixas de frutas na entrada. |
| Comércio urbano | `Predio_Farmacia.png` | Vitrine envidraçada, prateleiras e brises acima da loja. |
| Comércio urbano | `Predio_Livraria.png` | Sobrado estreito com livros à vista, grades e janelas assimétricas. |
| Edifício urbano | `Predio_Comercial_Vidro.png` | Faixas de vidro azul, concreto e circulação vertical aparente. |
| Institucional | `Predio_Instituto.png` | Fachada baixa e ampla, pastilhas e janelas corridas. |
| Histórico | `Predio_Casarao_Historico.png` | Platibanda eclética, porta em arco, pilastras e venezianas. |
| Histórico | `Predio_Sobrado_Ecletico.png` | Portas altas, reboco rosado e sacada de ferro. |
| Comércio histórico | `Predio_Galeria_Comercial.png` | Passagem central em arco, vitrines de madeira e cornija. |
| Comércio histórico | `Predio_Atelie_Art_Deco.png` | Volumes escalonados, frisos verticais e peças de cerâmica na vitrine. |
| Jardim | `Jardim_Mureta.png` | Mureta contínua, grade, portão e vegetação baixa. |

Os PNGs e seus metadados de importação ficam em [Fachadas](../Projeto/Sprites/cenario/Fachadas/). As novas texturas somam 6,49 MB no disco e cerca de 9,54 MiB em RGBA8 se carregadas simultaneamente sem mipmaps. A maior tem 682 px de altura.

## Curadoria

| Fase | Sequência da camada de fachadas |
| --- | --- |
| Tutorial | Sobrado com varanda → Padaria → Prédio 2 → Mercado → Residencial de tijolos → Prédio 3 → Restaurante → Prédio 5 → Prédio 67 → Prédio 1. |
| Ida à escola | Farmácia → Edifício de vidro → Prédio 67 → Livraria → Instituto → Prédio 4 → Mercado → Prédio 1. |
| Volta para casa | Casarão → Jardim → Prédio 3 → Galeria comercial → Cotada → Ateliê → Tributo → Sobrado eclético → Restaurante → Prédio 5 → Sobrado com varanda. |

No **Tutorial**, a alternância entre lojas baixas e residências deixa o horizonte visível. As duas ocorrências de `Predios_Sequencia.png` deram lugar a fachadas individuais. O degradê matinal da ida à escola cobre o céu que as fachadas mais baixas deixaram exposto, atrás do horizonte existente.

Na **ida à escola**, vitrines e prédios mais altos marcam a abertura do eixo comercial. O Instituto cria uma pausa baixa entre volumes verticais. O Mercado mantém uma referência reconhecível do bairro. A volta usa uma seleção diferente nas quadras, com continuidade nos modelos de esquina existentes.

Na **volta para casa**, casarão, galeria e ateliê introduzem a arquitetura histórica. A Tributo e a Cotada conservam os nós `Predio_Tributo4` e `Predio_COTADA2`, suas texturas e proporções. Os dois marcos aparecem no percurso executado. Na revisão da chegada, a Galeria coincidia com a residência. A quadra foi reencaixada para que a mureta baixa ocupe esse trecho de fundo e a casa mantenha seu contorno visível durante a aproximação e o fim da corrida.

Na **janela da escola**, a vegetação, a estrada ao fundo e a janela preservam o espaço aberto atrás dos personagens. A **janela de casa** mantém o contraste entre a montanha distante, o pôr do sol e o primeiro plano da arena.

## Produção e integração

O ImageGen integrado usou a prancha dos sprites existentes como referência de estilo. Os primeiros protótipos foram a padaria, o sobrado e o casarão. Os prompts pediram elevações frontais à altura da rua, base reta, transparência, luz de dia, contornos em clusters de pixels e reentrâncias escuras. As direções individuais da tabela guiaram silhueta, materiais e distribuição de portas e janelas. Os letreiros foram especificados como `PADARIA`, `MERCADO`, `FARMÁCIA`, `LIVROS`, `GALERIA` e `ATELIÊ`.

Os protótipos foram comparados com os originais antes da produção das demais peças. As artes aprovadas foram reduzidas à resolução de uso, com limpeza dos pixels isolados do recorte, bordas de alfa nítidas e PNG ajustado aos limites da construção. No jogo, os sprites usam o filtro de vizinho mais próximo do projeto. A escala de cada fachada foi ajustada em relação ao meio-fio e às dimensões das portas. As três miniaturas da seleção de fases foram recortadas das novas aberturas em 198 × 126 px.

Os arquivos editados no jogo são [Level_1.tscn](../Projeto/Scenes/Fases/Level_1.tscn), [Level_2.tscn](../Projeto/Scenes/Fases/Level_2.tscn), [Level_4.tscn](../Projeto/Scenes/Fases/Level_4.tscn) e as três [miniaturas da seleção](../Projeto/Sprites/HUD/Arcade/). O arranjo segue o sistema existente de limites medidos, repetição e encaixe junto às esquinas.

## Verificação

| Fase | Velocidade da esteira | Percurso observado |
| --- | --- | --- |
| 1 | 360 px/s na ida ao semáforo, 400 px/s na reta final | Uma esquina adicional, aos 7.200 px. A aproximação leva 20 s de esteira ativa. A batalha tem base de 35 s e a reta final mantém o acréscimo configurado de 5 s após a esquina. |
| 2 | 520 px/s | Dois ciclos de 20.800 px, com duas sessões de semáforo de 30 s. |
| 4 | 600 px/s antes da desaceleração final | Quatro ciclos de 20.800 px, com sessões de 30, 40, 45 e 45 s. Após a última sessão, a corrida dura 15 s até a linha de chegada, com o centro da casa em X = 93.000 no espaço do percurso. |

A vistoria em Godot 4.7.1 amostrou as quadras ao longo das rotas, incluindo aberturas, emendas e esquinas. As três camadas de fachadas ficaram sem avisos de encaixe. A pista, os semáforos, as marcações e a colisão do chão conservaram a configuração anterior. A comparação foi feita a 1280 × 720 com Forward+.

- O tutorial assistido percorreu os nove estados das instruções, fez a parada única e concluiu a corrida final. A suíte `level_2_progression_test.tscn` retornou zero falhas.
- A volta assistida completou os quatro semáforos, encontrou as duas fachadas obrigatórias na composição em movimento, chegou à casa e abriu os resultados após a saída do jogador. A posição e a vida do jogador receberam assistência nos testes prolongados.
- Na exportação Windows Desktop, as 13 texturas e as três fases de corrida foram carregadas diretamente do PCK, com zero falhas nessa verificação. O erro da Fase 3 também apareceu no log da exportação e bloqueia a validação da campanha completa.
- Em uma amostra de 600 quadros por fase, a memória total de texturas indicada pelo renderizador passou de 324 para 302 MiB na Fase 1, de 314 para 313 MiB na Fase 2 e de 311 para 300 MiB na Fase 4. A composição manteve até cinco fachadas simultâneas na faixa visível.
- As suítes antigas de loop do Tutorial e de esquinas já encontravam erros com `SaveManager` no checkout anterior à expansão. A suíte de integração da Fase 4 também depende da `Level_3.tscn`, que contém marcadores de conflito no checkout. A vista da arena escolar foi conferida em uma cópia temporária de diagnóstico com os marcadores resolvidos localmente. A cena da campanha permanece fora desta alteração.
- A inspeção visual usou amostras do renderizador e sessões assistidas. A partida manual completa e o desempenho em outras máquinas seguem a validar.

## Adicionar uma fachada no editor

1. Abra a fase e selecione `Esteira/Predios` no Tutorial ou `Esteira/Quadras` nas fases 2 e 4.
2. Adicione um `Sprite2D` com o PNG transparente e use escala uniforme. Ajuste Y pela base arquitetônica e confira o meio-fio na execução.
3. Ordene as fachadas em X e use **Encaixar trechos no eixo X** no Inspetor quando o trecho for contínuo. Salve e reinicie a cena para recalcular os limites.
4. Confira a passagem pela esquina e a repetição seguinte. Na Fase 4, confira também a aproximação da casa após mudar o comprimento ou a ordem da quadra, pois a mureta é alinhada pelo período da composição. [Guia do loop visual](SCENERY_LOOP.md)
