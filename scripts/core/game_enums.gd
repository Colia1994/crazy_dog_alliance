class_name GameEnums

enum GameState {
    MENU,
    CHARACTER_SELECT,
    WAVE_ACTIVE,
    WAVE_END,
    SHOP,
    LEVEL_UP,
    BOSS,
    RESULT
}

enum DangerLevel { D0, D1, D2, D3, D4, D5 }

# 属性名枚举，用于统一引用
enum Attribute {
    MAX_HP,
    HP_REGEN,
    LIFE_STEAL,
    DAMAGE,
    MELEE_DAMAGE,
    RANGED_DAMAGE,
    ELEMENTAL_DAMAGE,
    ATTACK_SPEED,
    CRIT_CHANCE,
    ENGINEERING,
    RANGE,
    ARMOR,
    DODGE,
    SPEED,
    LUCK,
    HARVESTING
}
