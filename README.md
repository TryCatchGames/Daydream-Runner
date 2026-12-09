<h1 align="center">
  <img src="previews/logotipo.png" width="440" alt="Daydream Runner">
</h1>

<p align="center"><em>That Guy Who Runs Next to the Car</em></p>

<p align="center">
  <img src="https://img.shields.io/badge/vers%C3%A3o-v1.0.0-F3AB70?style=flat-square" alt="Versão 1.0.0">
  <img src="https://img.shields.io/badge/Godot-4.7.1-478CBF?style=flat-square&amp;logo=godotengine&amp;logoColor=white" alt="Godot 4.7.1">
  <img src="https://img.shields.io/badge/runner-2D-D75C75?style=flat-square" alt="Runner 2D">
  <img src="https://img.shields.io/badge/projeto-acad%C3%AAmico-377E72?style=flat-square" alt="Projeto acadêmico">
</p>

## Baixar e jogar

<p align="center">
  <a href="https://github.com/TryCatchGames/Daydream-Runner/releases/download/v1.0.0/Daydream-Runner-v1.0.0-Windows-x86_64.zip"><img src="https://img.shields.io/badge/BAIXAR-Windows%20x86--64-315D9C?style=for-the-badge" alt="Baixar para Windows x86-64"></a>
  <a href="https://github.com/TryCatchGames/Daydream-Runner/releases/download/v1.0.0/Daydream-Runner-v1.0.0-Linux-x86_64.zip"><img src="https://img.shields.io/badge/BAIXAR-Linux%20x86--64-985332?style=for-the-badge" alt="Baixar para Linux x86-64"></a>
  <a href="https://github.com/TryCatchGames/Daydream-Runner/releases/latest"><img src="https://img.shields.io/badge/GitHub-%C3%BAltima%20vers%C3%A3o-383044?style=for-the-badge&amp;logo=github" alt="Página da versão mais recente no GitHub Releases"></a>
</p>

Extraia o ZIP inteiro e mantenha o executável e o arquivo .pck na mesma pasta. O ZIP já inclui tudo o que você precisa para jogar.

- **Windows** — abra **Daydream Runner.exe**.
- **Linux** — abra um terminal na pasta extraída e execute os comandos abaixo.

~~~bash
chmod +x "./Daydream Runner.x86_64"
"./Daydream Runner.x86_64"
~~~

## Pela janela do carro

No banco de trás, uma criança olha pela janela e imagina um ninja correndo ao lado do carro. Você controla o **Sr. Ninjinha**, que salta sobre o tráfego e enfrenta monstros em uma **Pelotas (RS)** reinventada em pixel art. Quando o carro para no semáforo, começa a luta.

## O jogo em movimento

| Ida à escola | A volta para casa |
| :---: | :---: |
| <img src="previews/ida-a-escola.gif" width="448" alt="Sr. Ninjinha salta e usa o dash entre os carros na ida à escola"> | <img src="previews/volta-para-casa.gif" width="448" alt="Corrida ao entardecer com carros e fachadas de Pelotas"> |

| Dash na cidade | Janela da escola |
| :---: | :---: |
| <a href="previews/ida-a-escola.png"><img src="previews/ida-a-escola.png" width="448" alt="Captura do Sr. Ninjinha em pleno dash na rua"></a> | <a href="previews/janela-da-escola.png"><img src="previews/janela-da-escola.png" width="448" alt="Captura da arena com o Portador da Morte e a Katana Escarlate"></a> |

## Mecânicas

- **Corrida e plataforma** — desvie do tráfego ou use o teto dos carros para se reposicionar. Combine pulo duplo, dash e queda rápida.
- **Combate** — enfrente criaturas nas paradas e aprenda os ataques dos chefes. Comece com a kunai, apanhe a Katana Escarlate e conquiste a shuriken.
- **Pontuação arcade** — encadeie esquivas, pontue no combate e busque o bônus **Perfect Run** ao concluir uma fase sem sofrer dano.
- **Progressão local** — use **Carregar jogo** para iniciar ou retomar a campanha em um dos três espaços de save. **Jogar** inicia uma campanha temporária. O ranking guarda um Top 5 por fase no próprio computador, com identificação opcional de três caracteres.

## Cinco fases, da ida à volta

| Fase | O que você encontra |
| --- | --- |
| **1 · Tutorial** | Pratique os saltos e o dash no bairro e aprenda a lutar com a kunai na primeira parada. |
| **2 · Ida à escola** | Atravesse o eixo comercial, desvie do tráfego e sobreviva a dois semáforos. |
| **3 · Janela da escola** | Recolha a Katana Escarlate, encare o **Portador da Morte** e resgate a shuriken após a vitória. |
| **4 · A volta para casa** | Corra por uma nova rota ao entardecer e use a katana e as shurikens em três paradas. |
| **5 · Janela de casa** | Enfrente **O Derradeiro**, que muda de padrão durante a batalha final. |

## Power-ups

| Sprite | Item | Efeito |
| :---: | --- | --- |
| <img src="Projeto/Sprites/PowerUps/heart.png" width="36" alt=""> | **+1 coração** | Recupera um coração. Com a vida cheia, pode conceder um coração extra. |
| <img src="Projeto/Sprites/PowerUps/invincibility.png" width="36" alt=""> | **Invencibilidade** | Bloqueia dano temporariamente e derrota inimigos comuns por contato. |
| <img src="Projeto/Sprites/PowerUps/double_points.png" width="36" alt=""> | **Double Points** | Dobra temporariamente os pontos de esquivas e combate. |
| <img src="Projeto/Sprites/PowerUps/extra_time.png" width="36" alt=""> | **+10 segundos** | Acrescenta 10 segundos ao cronômetro do semáforo ativo. |
| <img src="Projeto/Sprites/PowerUps/offensive_dash.png" width="36" alt=""> | **Dash Ofensivo** | Faz o dash causar dano aos inimigos que ele atravessa enquanto o efeito estiver ativo. |

## Controles

Os botões do controle seguem a nomenclatura Xbox. Use o teclado nas instruções iniciais do tutorial.

| Ação | Teclado e mouse | Controle |
| --- | --- | --- |
| Mover à esquerda / direita | <kbd>A</kbd> / <kbd>D</kbd> ou <kbd>←</kbd> / <kbd>→</kbd> | Analógico esquerdo ou direcional |
| Pular / pulo duplo | <kbd>W</kbd> ou <kbd>↑</kbd> · pressione de novo no ar | <kbd>A</kbd> · pressione de novo no ar |
| Queda rápida | <kbd>S</kbd> ou <kbd>↓</kbd> no ar | Analógico esquerdo para baixo ou <kbd>↓</kbd> no direcional |
| Atacar com a arma equipada | <kbd>J</kbd>, <kbd>Z</kbd> ou botão esquerdo do mouse | <kbd>X</kbd> |
| Dash | <kbd>Shift</kbd> | <kbd>RB</kbd> |
| Mirar a shuriken | Cursor do mouse | Analógico direito · em repouso, mira para onde o ninja está virado |
| Lançar shuriken após desbloqueá-la | Botão direito do mouse | <kbd>RT</kbd> |
| Pausar / retomar | <kbd>Esc</kbd> | <kbd>Start</kbd> · <kbd>B</kbd> também fecha a pausa |
| Navegar nos menus | Mouse, setas, <kbd>Tab</kbd> / <kbd>Shift</kbd> + <kbd>Tab</kbd> | Direcional ou analógico esquerdo |
| Confirmar nos menus | Clique, <kbd>Enter</kbd> ou <kbd>Espaço</kbd> | <kbd>A</kbd> |
| Voltar nos menus | <kbd>Esc</kbd> ou botão **Voltar** | <kbd>B</kbd> |
| Digitar a identificação no ranking | Letras e números · confirme em **Salvar recorde** | <kbd>↑</kbd>/<kbd>↓</kbd> escolhem o caractere, <kbd>←</kbd>/<kbd>→</kbd> mudam a posição e <kbd>A</kbd> confirma |

Os atalhos <kbd>Espaço</kbd> para pular e <kbd>Q</kbd> para lançar shuriken estão vinculados a um dispositivo de teclado específico na configuração atual.

## Abrir o projeto-fonte

1. Baixe ou clone este repositório e instale a edição **Standard** da [Godot 4.7.1](https://godotengine.org/download/archive/4.7.1-stable/).
2. No gerenciador de projetos, clique em **Importar** e selecione [Projeto/project.godot](Projeto/project.godot).
3. Aguarde a importação dos recursos e pressione <kbd>F5</kbd> para abrir o menu principal.

O jogo usa **GDScript**, cenas 2D com rolagem em camadas e o renderizador **Forward+**. A moldura da janela faz parte do HUD, o efeito CRT pode ser desligado no menu e os saves e recordes são gravados localmente em JSON. Os presets desktop estão em [Projeto/export_presets.cfg](Projeto/export_presets.cfg).

## Documentação de design e produção

- [GDD · Ten-Pager (PDF)](GDD/GDD.pdf)
- [One-Sheet](GDD/One-Sheet_%20Daydream%20Runner%20-%20V2.3.png) · [Pitch (PDF)](GDD/DayDream%20Runner%20Pitch.pdf)
- [Roadmap de desenvolvimento (PDF)](GDD/TDD.pdf)

## Try Catch Games

**Try Catch Games** é o estúdio fictício criado pelos três amigos que desenvolveram Daydream Runner. O jogo nasceu na disciplina de **Jogos Digitais** do curso de **Ciência da Computação** da **Universidade Federal de Pelotas (UFPel)**, como projeto acadêmico sem finalidade comercial.

- Gerson Farias Clara
- Gustavo Domenech De Souza
- Carlos Henrique Goebel Teixeira Furtado
