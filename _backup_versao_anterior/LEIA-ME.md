# _backup_versao_anterior — Estratégia de Segurança do Pivô

> Pivô: jogo de sobrevivência/mineração 2D → **"O Eco de Core-9"** (narrativa de 15h).
> Data: 2026-05-23.

## TL;DR — onde está o backup de verdade

**O backup completo e restaurável de TUDO é a tag git `pre-eco-core9`** (criada e enviada
para o GitHub antes de qualquer mudança do pivô). Para restaurar o estado anterior:

```
git checkout pre-eco-core9        # ver/usar o estado exato pré-pivô
# ou, para uma branch de trabalho a partir dele:
git switch -c restauro pre-eco-core9
```

A tag aponta para o commit `96d8bb5` (toda a base anterior, já testada e no GitHub).
Isso é mais seguro e mais completo do que mover arquivos: preserva histórico, é
reversível com um comando e não pode "quebrar por referência perdida".

## Por que esta pasta está (quase) vazia — e isso é proposital

A diretriz era mover para cá tudo que "não se encaixa" na nova história. Analisando a
base com a diretriz de **reaproveitamento máximo**, a conclusão honesta é:

**Nenhum script atual deve ser movido.** "O Eco de Core-9" é o MESMO motor de
mineração/sandbox 2D com uma camada de narrativa por cima e uma re-tematização de
conteúdo. Mover qualquer um destes arquivos quebraria autoloads e referências de cena
(`project.godot` registra autoloads por caminho; `Main.tscn`/código fazem `preload`/
`load`) — exatamente o oposto da prioridade #1 (segurança do código).

### O que foi reaproveitado como fundação de Core-9 (NÃO mover)
- **Movimento/colisão/mineração:** `Player.gd`, `World.gd`, `ChunkManager.gd`, `WorldGenerator.gd`
- **Inventário/itens/equipamento:** `Inventory.gd`, `Items.gd`, `Equipment.gd`, `InventoryUI.gd`, `Blocks.gd`
- **Combate/inimigos/chefes:** `Enemy.gd`, `EnemyManager.gd`, `Boss.gd`, `Projectile.gd`, `Buffs.gd`
- **Mundo/clima/luz/FX:** `Lighting.gd`, `Sky.gd`, `AmbientFX.gd`, `FX.gd`, `ScreenFX.gd`, `WorldEvents.gd`
- **NPC/UI/HUD/áudio/save:** `NPC.gd`, `NPCUI.gd`, `HUD.gd`, `Minimap.gd`, `AudioManager.gd`, `SaveSystem.gd`, etc.

### Conteúdo "legado" que será RE-TEMATIZADO no lugar (não movido)
Estes contêm a história antiga ("O Cataclismo de Silício"), mas o código é reutilizável;
serão ajustados in-place na fase de conteúdo, não removidos:
- **`QuestSystem.gd`** — a cadeia de missões antiga (cobre → Sentinela → Golem → Olho →
  Artefato). O **`StoryManager.gd`** novo assume a narrativa de Core-9; o XP/level-up do
  `QuestSystem` continua sendo reaproveitado. Transição detalhada no roteiro abaixo.
- **Nomes de chefes** (Sentinela Probe / Golem de Latão / Olho do Invocador) — os
  `boss_id`s (`probe`/`golem`/`eye`) e a lógica de `Boss.gd` são reaproveitados; as
  missões de Core-9 já disparam nesses `boss_id`s e exibem os nomes novos
  (Vigilante Enferrujado / Mãe-Placa / Diretor Infectado). Re-skin visual depois.

## Como usar esta pasta daqui pra frente

Conforme o pivô avança, se algum **asset** (sprite/áudio/cena) ficar genuinamente órfão
e sem referência, movemos para cá (preservando subpastas) em vez de deletar. Cada
movimentação será registrada abaixo.

### Registro de itens movidos
- _(nenhum até agora — ver justificativa acima)_
