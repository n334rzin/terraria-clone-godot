# O Eco de Core-9

> Um sandbox 2D de aventura e narrativa — minere, fabrique, ilumine a escuridão e
> desça até o Núcleo de um mundo partido. Feito em **Godot 4**.

*Nome de trabalho — o título pode mudar no futuro.*

---

## Sobre o projeto

Este é o **primeiro jogo** de **Vinicius Fonseca** — conhecido no mundo dos games
como **n334r**. De dia trabalho na **SUIV IT SERVICE**; nas horas livres, dedico
meu tempo a tirar este projeto do papel.

A meta é honesta e ambiciosa: um jogo **leve, mas muito bonito**, com a profundidade
de exploração de Terraria e a liberdade de Minecraft — só que com uma história
própria pra te puxar pra baixo, rumo ao Núcleo. É um trabalho em andamento, feito
com muita dedicação e melhorado a cada sessão.

---

## A premissa

O **Cataclismo de Silício** partiu o Núcleo de **Core-9** em três fragmentos, e cada
um despertou um guardião. Sua nave caiu na crosta de ferro do planeta. Um colono te
recebe na superfície — a partir daí, é descer: cavar, se equipar, acender o caminho
na escuridão, enfrentar os guardiões e decidir o destino do Núcleo. A vila não nasce
pronta: os próprios moradores chegam e **erguem suas casas** conforme você prospera.

---

## Como rodar

1. Baixe o **Godot 4** (versão *Standard*, não Mono/C#) em
   **https://godotengine.org/download** e extraia o executável.
2. Abra o Godot, clique em **Import**, aponte para o arquivo **`project.godot`** na
   raiz deste repositório e confirme em **Import & Edit**.
3. Pressione **F5** (ou o botão ▶) para jogar.

Sem dependências externas — toda a arte e o áudio são gerados em código/Godot.

### Controles

| Ação                      | Tecla / Mouse        |
|---------------------------|----------------------|
| Mover                     | A / D ou ← →         |
| Pular                     | Espaço / W / ↑       |
| Minerar / Atacar          | Clique esquerdo      |
| Colocar bloco             | Clique direito       |
| Selecionar slot           | 1 – 0 / scroll       |
| Inventário & Fabricação   | E                    |
| Usar item / invocar boss  | Q                    |
| Falar / comerciar (NPC)   | F                    |
| Montar / desmontar        | G                    |
| Minimapa                  | M                    |
| Pausar / Salvar           | ESC                  |

> A ferramenta na mão importa: **picareta** para pedra e minério, **machado** para
> madeira. Fabrique perto da estação certa (bancada / fornalha / bigorna / alquimia).

---

## Estado atual

**Jogável hoje:**
- Mundo procedural, mineração com tiers, fabricação por estações, ~60 itens.
- Ciclo dia/noite, inimigos noturnos, 3 bosses e uma condição de vitória.
- NPCs que chegam e **constroem casas temáticas** (com porta dos dois lados), comércio
  e reputação, balões de fala em quadrinho.
- Quests encadeadas com XP/níveis, montarias, save/load, minimapa.

**Em desenvolvimento ativo (roadmap):**
- 🌑 Escuridão real no subsolo, revelada com tochas.
- 🌍 Mundo aleatório e praticamente infinito.
- 💧 Física de fluidos e blocos que caem (água, lava, areia, neve).
- ⚡ Otimização para 60 FPS + níveis de qualidade gráfica (baixo → extremo).
- 🎒 Inventário interativo e fabricação mais clara.
- 🧍 Personagem customizável visível (sem armadura no início).
- ⛏️ Subsolo mais rico e recompensador.

---

## Tecnologia

- **Engine:** Godot 4.6 (GDScript).
- **Arquitetura:** autoloads como singletons + um barramento de eventos (`Events.gd`)
  que desacopla os sistemas; mundo em chunks; arte e SFX procedurais.

---

## Créditos

- **Criação, direção e game design:** Vinicius Fonseca (**n334r**) — SUIV IT SERVICE.
- **Desenvolvimento:** programação em par assistida por IA, sob direção do autor.

Feito no tempo livre, com dedicação. 🌗
