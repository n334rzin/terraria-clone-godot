# TerraVoxel — Godot 4 Edition

Versão em Godot 4 do sandbox 2D TerraVoxel — com paridade completa de funcionalidades
em relação à versão original em HTML5: mineração com tiers, fabricação, iluminação
dia/noite, biomas, inimigos, bosses, quests, NPCs, montarias, save/load e mais.

---

## Como abrir e jogar

### 1. Baixe o Godot 4

Acesse **https://godotengine.org/download** e baixe a versão **Godot 4.x — Standard** (não Mono/C#) para Windows.  
Extraia o `.zip` e execute `Godot_v4.x_stable_win64.exe`.

### 2. Importe o projeto

1. Na tela inicial do Godot clique em **"Import"** (ou **"Importar"**).
2. Navegue até a pasta:  
   `C:\Users\Computador\CascadeProjects\terraria-clone-godot\`
3. Selecione o arquivo `project.godot` e clique em **"Import & Edit"**.

### 3. Execute

Pressione **F5** (ou clique no botão ▶ no canto superior direito).  
A janela do jogo abrirá diretamente com o menu principal.

---

## Controles

| Ação                     | Tecla / Mouse          |
|--------------------------|------------------------|
| Mover                    | A / D  ou  ← →         |
| Pular                    | Espaço / W / ↑         |
| Minerar bloco            | Clique esquerdo        |
| Atacar (com arma na mão) | Clique esquerdo        |
| Colocar bloco            | Clique direito         |
| Selecionar slot          | Teclas 1 – 0 / scroll  |
| Inventário & Fabricação  | E                      |
| Usar item / invocar boss | Q                      |
| Falar / comerciar (NPC)  | F                      |
| Montar / desmontar       | G                      |
| Minimapa                 | M                      |
| Pausar / Salvar          | ESC                    |

> Dica: minerar com **picareta** (minérios) e **machado** (madeira). Minérios mais
> profundos exigem picaretas melhores (cobre → ferro → ouro). Fabrique perto da
> estação certa (bancada/fornalha/bigorna).

---

## Estrutura do projeto

```
terraria-clone-godot/
├── project.godot          — configuração do projeto (autoloads, janela, inputs)
├── icon.svg               — ícone do jogo
├── scenes/
│   └── Main.tscn          — única cena raiz (todos os outros nós criados em código)
├── autoloads/
│   ├── Blocks.gd          — registro central de blocos (IDs, cores, propriedades)
│   ├── Events.gd          — barramento de eventos (sinais globais)
│   └── Progression.gd     — estado da partida (tempo, mortes, bosses, etc.)
└── scripts/
    ├── Main.gd            — orquestra Menu → Mundo → Game Over
    ├── MainMenu.gd        — tela de menu com input de seed
    ├── World.gd           — nó de gameplay (instancia chunks, player, câmera)
    ├── WorldGenerator.gd  — geração procedural com FastNoiseLite
    ├── ChunkManager.gd    — carregamento/descarregamento de chunks no TileMap
    ├── Player.gd          — CharacterBody2D (movimento, pulo, mineração, HP)
    ├── HUD.gd             — barra de HP, hotbar, profundidade, FPS
    └── GameOverUI.gd      — tela de game over com stats e botões
```

---

## Arquitectura rápida

- **Autoloads** são singletons globais acessíveis de qualquer script.
- **Events.gd** desacopla os sistemas: o `Player` emite `player_hp_changed`; o `HUD` escuta e atualiza — nenhum dos dois precisa referenciar o outro diretamente.
- **ChunkManager** gera e pinta chunks 16×16 num único `TileMap`; chunks além de 4 chunks do jogador são despintados (dados mantidos em cache).
- **WorldGenerator** usa `FastNoiseLite` (incluído no Godot 4) — sem dependências externas.
- O `Player` se desenha proceduralmente com `_draw()` — nenhum spritesheet necessário.

---

## Implementado

- [x] **Fundação**: geração procedural, chunks, jogador, câmera, menu, game over
- [x] **Itens & Inventário**: ~60 itens, hotbar + mochila, ícones procedurais
- [x] **Mineração com tiers**: picareta/machado, gating por tier, drops físicos com ímã
- [x] **Fabricação**: receitas por estação (mãos/bancada/fornalha/bigorna/alquimia)
- [x] **Texturas de bloco** procedurais (veios de minério, grama, madeira, brilho)
- [x] **Iluminação dinâmica**: ciclo dia/noite + escuridão por profundidade, tochas (Light2D)
- [x] **Biomas**: planície, deserto (areia), floresta (densidade de árvores)
- [x] **Inimigos & combate**: slimes (noite) + morcegos (cavernas), ataque corpo-a-corpo, knockback, loot

## Implementado (Sprints 4–5)

- [x] **Equipamento & Stats**: armaduras/acessórios → defesa, +HP, velocidade, mineração
- [x] **Buffs/debuffs**: regen, queimadura, lentidão, elixires (com ícones no HUD)
- [x] **Quests encadeadas + XP/níveis** com rastreador no HUD
- [x] **NPCs**: Guia, Engenheira, Mercador — diálogo, reputação e comércio
- [x] **Save / Load** completo (semente, jogador, inventário, equipamento, blocos, progresso)
- [x] **Pause menu** (ESC) + **Minimapa** (M)
- [x] **8 inimigos** (superfície/caverna/submundo) com efeitos de contato
- [x] **3 Bosses** (Probe / Golem / Olho com 2 fases) + invocação + **condição de vitória**
- [x] **Eventos do mundo**: horda noturna + queda de meteoro
- [x] **Montarias** com níveis (carrinho/slime/morcego/golem)
- [x] **Partículas GPU** (debris, faíscas) + **SFX procedurais**

## Loop de progressão (como vencer)

1. Minere cobre/ferro/ouro e fabrique picaretas melhores (bancada → fornalha → bigorna).
2. Fabrique a **Bateria Velha** → invoque e derrote a **Sentinela Probe**.
3. Fabrique o **Coração Mecânico** → derrote o **Golem de Latão**.
4. Desça ao submundo, fabrique o **Invocador Profundo** → derrote o **Olho**.
5. Pegue o **Artefato de Luz** e volte à superfície para **vencer**.

## Possíveis melhorias futuras

- [ ] Minigame de temperatura na alquimia (hoje as poções são feitas na mesa de alquimia)
- [ ] Shaders de água/lava e céu com parallax
- [ ] Fog of war persistente no minimapa
