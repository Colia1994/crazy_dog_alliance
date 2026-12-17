# Crazy Dog Alliance (暴走汪星人) - Dog Roguelike Survivor

## Project Overview

Godot 4.6 roguelike survivor game with dog-themed characters. Pure GDScript, no external assets — all pixel art generated procedurally at runtime via `SpriteGenerator`. All game data hardcoded in GDScript (no `.tres` files). GL Compatibility renderer, 1280x720 viewport.

## Quick Reference

- **Engine**: Godot 4.6, GDScript only
- **Viewport**: 1280x720, nearest-neighbor filtering
- **Arena**: Fixed 1200x700 px rectangle, center at origin `(0,0)`, camera fixed
- **Controls**: WASD movement, weapons auto-aim closest enemy
- **Collision layers**: 1=player, 2=enemies, 4=weapons

## Architecture

### Autoloads (load order matters)
1. `SpriteGenerator` (`scripts/utils/sprite_generator.gd`) — procedural pixel art, must load first
2. `GameManager` (`scripts/core/game_manager.gd`) — thin cross-scene state holder, scene transitions

### Scene Flow
```
main_menu.tscn → character_select.tscn → game.tscn → (loop or back to main_menu)
```

### Game Scene Node Tree (`game.tscn`)
```
GameScene (game_scene.gd)
├── Arena/
│   ├── Player (PlayerController)
│   ├── EnemySpawner
│   └── Drops
├── Systems/
│   ├── WaveManager
│   ├── EconomyManager
│   ├── ShopManager
│   ├── LevelUpManager
│   ├── ItemDatabase
│   └── CharacterSystem
├── HUD (CanvasLayer)
├── Modals/
│   ├── ShopUI
│   ├── LevelUpUI
│   └── GameOverUI
└── Camera2D
```

### Game State Machine
`GameEnums.GameState`: MENU → CHARACTER_SELECT → WAVE_ACTIVE → WAVE_END → SHOP → LEVEL_UP → BOSS → RESULT

Modals (Shop, LevelUp) pause the scene tree. Wave flow: `WAVE_ACTIVE` → enemies cleared → `WAVE_END` → drops collected → `SHOP` → next wave.

## Directory Structure

```
scripts/
├── core/           # Game loop, player, enemies, spawner, waves, weapons, attributes, characters
├── combat/         # Projectile, MeleeAttack, DamageCalculator, HitResult
├── data/           # Resource classes: WeaponData, ItemData, CharacterData, EnemyData, WaveData, UpgradeData
├── economy/        # EconomyManager, ShopManager, LevelUpManager, ItemDatabase
├── ui/             # HUD, ShopUI, LevelUpUI, MainMenuUI, CharacterSelectUI, GameOverUI
└── utils/          # SpriteGenerator
scenes/
├── main/           # main_menu, character_select, game
├── characters/     # player.tscn
├── enemies/        # enemy_base.tscn
├── weapons/        # projectile.tscn, melee_attack.tscn
└── items/          # drop_item.tscn
```

## Key Systems

### Attribute System (`attribute_system.gd`)
16 attributes (MAX_HP, HP_REGEN, LIFE_STEAL, DAMAGE, MELEE_DAMAGE, RANGED_DAMAGE, ELEMENTAL_DAMAGE, ATTACK_SPEED, CRIT_CHANCE, ENGINEERING, RANGE, ARMOR, DODGE, SPEED, LUCK, HARVESTING). Source-tagged modifiers stacked additively. Caps: CRIT_CHANCE=100, DODGE=60.

### Weapon System (`weapon_manager.gd`)
- Max 6 weapon slots, inner class `WeaponSlot` (data, tier, cooldown_remaining)
- Tier 0-3 (displayed as T1-T4), merge same id + same tier → tier+1
- Auto-aim closest enemy, effective cooldown = `base_cd / (1 + ATK_SPEED%/100)`
- Weapon orbit display: icons circle player at 22px radius, dim during cooldown

### Weapon Types (`weapon_data.gd`)
- `WeaponType`: MELEE, RANGED, SPECIAL
- `AttackPattern`: THRUST, SWEEP, PROJECTILE, AREA, SPAWN
- `DamageScaling`: MELEE_DMG, RANGED_DMG, ELEMENTAL_DMG, ENGINEERING

### Combat (`damage_calculator.gd`)
Static utility. Pipeline: base_damage[tier] → attribute scaling → crit roll → dodge roll → armor reduction → life steal. Min 1 damage after armor.

### Enemy Spawner (`enemy_spawner.gd`)
Spawns at arena edges (50-100px outside border). Rate interpolates from `spawn_rate_start` to `spawn_rate_end` over wave duration. Dual limits: `max_enemies_alive` + `total_enemies`.

### Wave Manager (`wave_manager.gd`)
20 waves total (wave 20 = boss). Duration/rate formulas coded per wave bracket. Collects remaining drops on wave end.

### Economy
- `EconomyManager`: simple material wallet
- `ShopManager`: 4 slots, tier rolling with luck, reroll with escalating cost, lock/purchase/sell
- `LevelUpManager`: XP formula `5 + level*3`, 4 upgrade options per level-up

### Characters (`character_system.gd`)
11 hardcoded dog-themed characters with attribute bonuses and passive abilities. Dynamic passives (Tank no-weapon bonus, Doudou unique-weapon bonus, Chaichai level-up bonus) handled in `game_scene.gd`.

### Drop System (`drop_item.gd`)
Material/XP drops. Bounce on spawn, magnetic attraction within pickup radius, force-collect on wave end.

## Conventions

- All UI is built programmatically in `_build_ui()` methods (no scene-file UI layout)
- Dark purple/gold color palette used consistently across all UI
- `class_name` declarations on all reusable classes; UI scripts use bare `extends Control`/`extends CanvasLayer`
- Player group: `"player"`, Enemy group: `"enemies"`, Drop group: `"drops"`
- Default starting weapon: `"fist"` (defined in `game_scene.gd`)
- `SpriteGenerator.get_sprite(key)` for all textures — never reference external image files

## Running

Open `project.godot` in Godot 4.6 editor and run. Main scene is `scenes/main/main_menu.tscn`.
