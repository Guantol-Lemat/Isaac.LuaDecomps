local EngineEnums = require("Engine.Enums")

---@class Enums
local Module = {}

---@enum eState
Module.eState = {
    STATE_NULL = 0,
    STATE_MENU = 1,
    STATE_GAME = 2,
    STATE_CUTSCENE = 3,
    STATE_NIGHTMARE = 5,
}

---@enum eMode
Module.eMode = {
    NORMAL = 0,
    GREED = 1,
}

---@enum eStageId
Module.eStageId = {
    SPECIAL_ROOMS = 0,
    BASEMENT = 1,
    CELLAR = 2,
    BURNING_BASEMENT = 3,
    CAVES = 4,
    CATACOMBS = 5,
    FLOODED_CAVES = 6,
    DEPTHS = 7,
    NECROPOLIS = 8,
    DANK_DEPTHS = 9,
    WOMB = 10,
    UTERO = 11,
    SCARRED_WOMB = 12,
    BLUE_WOMB = 13,
    SHEOL = 14,
    CATHEDRAL = 15,
    DARK_ROOM = 16,
    CHEST = 17,
    GREED_SPECIAL = 18,
    GREED_BASEMENT = 19,
    GREED_CAVES = 20,
    GREED_DEPTHS = 21,
    GREED_WOMB = 22,
    GREED_SHEOL = 23,
    THE_SHOP = 24,
    ULTRA_GREED = 25,
    THE_VOID = 26,
    VOID = 26,
    DOWNPOUR = 27,
    DROSS = 28,
    MINES = 29,
    ASHPIT = 30,
    MAUSOLEUM = 31,
    GEHENNA = 32,
    CORPSE = 33,
    MORTIS = 34,
    HOME = 35,
    ASCENT = 36,
}

---@enum eCompletionType
Module.eCompletionType = {
    MOMS_HEART = 0,
    ISAAC = 1,
    SATAN = 2,
    BOSS_RUSH = 3,
    BLUE_BABY = 4,
    LAMB = 5,
    MEGA_SATAN = 6,
    ULTRA_GREED = 7,
    GREED_DONATION_MACHINE = 8,
    HUSH = 9,
    HARD_MARKS = 10,
    ULTRA_GREEDIER = 11,
    DELIRIUM = 12,
    MOTHER = 13,
    BEAST = 14,
    TAINTED = 15,
    TAINTED_GROUP1 = 16,
    TAINTED_GROUP2 = 17,
}

Module.eKnifeEntityFlags = {
    FLAG_SWORD_BEAM = EntityFlag.FLAG_SPAWN_STICKY_SPIDERS
}

---@enum eEntityRefFlags
Module.eEntityRefFlags = {
    FLAG_CHARMED = 1 << 0,
    FLAG_FRIENDLY = 1 << 1,
    FLAG_WEAKNESS = 1 << 2,
}

---@enum ePickVelType
Module.ePickVelType = {
    DEFAULT = 0,
    SLOT = 1
}

---@enum ePurityState
Module.ePurityState = {
    DAMAGE = 0,
    TEARS = 1,
    SPEED = 2,
    RANGE = 3
}

---@enum eStatModifiers
Module.eStatModifiers = {
    DAMAGE = 1,
    TEARS = 2,
    RANGE = 3,
    SHOT_SPEED = 4,
    SPEED = 5,
    LUCK = 6,
}

---@enum eWeaponModifiers
Module.eWeaponModifiers = {
    CHOCOLATE_MILK = 1 << 0,
    CURSED_EYE = 1 << 1,
    BRIMSTONE = 1 << 2,
    MONSTROS_LUNG = 1 << 3,
    LUDOVICO_TECHNIQUE = 1 << 4,
    ANTI_GRAVITY = 1 << 5,
    TRACTOR_BEAM = 1 << 6,
    SOY_MILK = 1 << 7,
    NEPTUNUS = 1 << 8,
    AZAZELS_SNEEZE = 1 << 9,
    C_SECTION = 1 << 11,
}

---@enum eItemAnimation
Module.eItemAnimation = {
    CHARGE = 0,
    CHARGE_FULL = 1,
    SHOOT = 2,
    SHOOT_ALT = 3,
}

---@enum eGetCollectibleFlag
Module.eGetCollectibleFlag = {
    NO_DECREASE = 1 << 0,
    NO_ACTIVE = 1 << 1,
    IGNORE_MODIFIERS = 1 << 2,
    NO_PASSIVE = 1 << 3,
}

---@enum eItemIsAvailableFlag
Module.eItemIsAvailableFlag = {
    MODE_BLACKLIST = 1 << 0,
    CHECK_ACHIEVEMENT = 1 << 1,
    CHECK_MODIFIERS = 1 << 2,
    ITEM_FILTER = 1 << 3,
    ALL = 0xff,
}

---@enum eCardSubType
Module.eCardSubType = {
    TAROT_CARD = 1,
    SUIT_CARD = 2,
    RUNE_1 = 3,
    RUNE_2 = 4,
    EMERGENCY_CONTACT = 5,
    DICE_SHARD = 6,
    BLACK_RUNE = 7,
    MAGIC_CARD = 8,
    CARDS_AGAINST_HUMANITY = 9,
    CREDIT_CARD = 10,
    HOLY_CARD = 11,
    CHANCE_CARD = 12, --Get Out Of Jail Free Card
    RUNE_SHARD = 13,
    REVERSE_TAROT_CARD = 14,
    CRACKED_KEY = 15,
    TREASURE_CARD = 16, -- Cantripped
    UNUS_CARD = 17, --Wild Card
    SOUL_OF_ISAAC = 18,
    SOUL_OF_MAGDALENE = 19,
    SOUL_OF_CAIN = 20,
    SOUL_OF_JUDAS = 21,
    SOUL_OF_BLUEBABY = 22,
    SOUL_OF_EVE = 23,
    SOUL_OF_SAMSON = 24,
    SOUL_OF_AZAZEL = 25,
    SOUL_OF_LAZARUS = 26,
    SOUL_OF_EDEN = 27,
    SOUL_OF_THE_LOST = 28,
    SOUL_OF_LILITH = 29,
    SOUL_OF_THE_KEEPER = 30,
    SOUL_OF_APOLLYON = 31,
    SOUL_OF_THE_FORGOTTEN = 32,
    SOUL_OF_BETHANY = 33,
    SOUL_OF_JACOB_AND_ESAU = 34,
}

---@enum eShopItemType
Module.eShopItemType = {
    HEART_FULL = 0,
    BOMB_SINGLE = 1,
    PILL = 2,
    KEY_SINGLE = 3,
    SOUL_HEART = 4,
    LIL_BATTERY = 5,
    CARD = 6,
    GRAB_BAG = 7,
    COLLECTIBLE = 8,
    COLLECTIBLE_BOSS = 9,
    COLLECTIBLE_TREASURE = 10,
    TRINKET = 11,
    COLLECTIBLE_DEVIL = 12,
    COLLECTIBLE_ANGEL = 13,
    COLLECTIBLE_SECRET = 14,
    HEART_SPECIAL = 15, -- Black, Eternal, Bone or Rotten
    RUNE = 16,
    COLLECTIBLE_SHOP = 17,
    COLLECTIBLE_BABY_SHOP = 18,
    HEART_ETERNAL = 19,
    HOLY_CARD = 20
}

---@enum eShopItemPrice
Module.eShopItemPrice = {
    HEART_1 = -1,
    HEART_2 = -2,
    SOUL_3 = -3,
    SOUL_2_HEART_1 = -4,
    SPIKES = -5,
    YOUR_SOUL = -6,
    SOUL_1 = -7,
    SOUL_2 = -8,
    SOUL_1_HEART_1 = -9,
    STORE_CREDIT = -1000,
}

---@enum eRoomConfigFlag
Module.eRoomConfigFlag = {
    MINESHAFT_CHASE = 1 << 1,
}

---@enum eSpecialDailyRuns
Module.eSpecialDailyRuns = {
    HALLOWEEN = 13,
    SATORU_IWATA_S_BIRTHDAY = 18,
    CHRISTMAS = 19,
    I_FORGOT_DAY = 38,
    TELL_A_JOKE_DAY = 42,
    G_FUEL_ISAAC_FLAVOURS_LAUNCH = 53,
}

---@enum eDoorFlags
Module.eDoorFlags = {
    DOOR_LEFT0 = 1 << DoorSlot.LEFT0,
    DOOR_RIGHT0 = 1 << DoorSlot.RIGHT0,
    DOOR_UP0 = 1 << DoorSlot.UP0,
    DOOR_DOWN0 = 1 << DoorSlot.DOWN0,
    DOOR_LEFT1 = 1 << DoorSlot.LEFT1,
    DOOR_RIGHT1 = 1 << DoorSlot.RIGHT1,
    DOOR_UP1 = 1 << DoorSlot.UP1,
    DOOR_DOWN1 = 1 << DoorSlot.DOWN1,
}

---@enum eRoomFlags
Module.eRoomFlags = {
    FLAG_CLEAR = RoomDescriptor.FLAG_CLEAR,
    FLAG_PRESSURE_PLATES_TRIGGERED = RoomDescriptor.FLAG_PRESSURE_PLATES_TRIGGERED,
    FLAG_SACRIFICE_DONE = RoomDescriptor.FLAG_SACRIFICE_DONE,
    FLAG_CHALLENGE_DONE = RoomDescriptor.FLAG_CHALLENGE_DONE,
    FLAG_SURPRISE_MINIBOSS = RoomDescriptor.FLAG_SURPRISE_MINIBOSS,
    FLAG_HAS_WATER = RoomDescriptor.FLAG_HAS_WATER,
    FLAG_ALT_BOSS_MUSIC = RoomDescriptor.FLAG_ALT_BOSS_MUSIC,
    FLAG_NO_REWARD = RoomDescriptor.FLAG_NO_REWARD,
    FLAG_FLOODED = RoomDescriptor.FLAG_FLOODED,
    FLAG_PITCH_BLACK = RoomDescriptor.FLAG_PITCH_BLACK,
    FLAG_RED_ROOM = RoomDescriptor.FLAG_RED_ROOM,
    FLAG_DEVIL_TREASURE = RoomDescriptor.FLAG_DEVIL_TREASURE,
    FLAG_USE_ALTERNATE_BACKDROP = RoomDescriptor.FLAG_USE_ALTERNATE_BACKDROP,
    FLAG_CURSED_MIST = RoomDescriptor.FLAG_CURSED_MIST,
    FLAG_MAMA_MEGA = RoomDescriptor.FLAG_MAMA_MEGA,
    FLAG_NO_WALLS = RoomDescriptor.FLAG_NO_WALLS,
    FLAG_ROTGUT_CLEARED = RoomDescriptor.FLAG_ROTGUT_CLEARED,
    FLAG_PORTAL_LINKED = RoomDescriptor.FLAG_PORTAL_LINKED,
    FLAG_BLUE_REDIRECT = RoomDescriptor.FLAG_BLUE_REDIRECT,
}

---@enum eDisplayFlags
Module.eDisplayFlags = {
    DISPLAY_NONE = 0,
    DISPLAY_ROOM = 1 << 0,
    DISPLAY_LOCK = 1 << 1,
    DISPLAY_ICON =  1 << 2,
}

---@enum eShaders
Module.eShaders = {
    COLOR_OFFSET = 0,
    PIXELATION = 1,
    BLOOM = 2,
    COLOR_CORRECTION = 3,
    HQ4X = 4,
    SHOCKWAVE = 5,
    OLD_TV = 6,
    WATER = 7,
    HALLUCINATION = 8,
    COLOR_MOD = 9,
    COLOR_OFFSET_CHAMPION = 10,
    WATER_V2 = 11,
    BACKGROUND = 12,
    WATER_OVERLAY = 13,
    COLOR_OFFSET_DOGMA = 15,
    COLOR_OFFSET_GOLD = 16,
    DIZZY = 17,
    HEAT_WAVE = 18,
    MIRROR = 19,
}

local vertexFmt = EngineEnums.eVertexAttributeFormat

---@type Engine.VertexFormat
local VertexAttributes_ColorOffset = {
    {"Position", vertexFmt.POSITION},
    {"Color", vertexFmt.COLOR},
    {"TexCoord", vertexFmt.TEX_COORD},
    {"ColorizeIn", vertexFmt.VEC_4},
    {"ColorOffsetIn", vertexFmt.VEC_3},
    {"TextureSize", vertexFmt.VEC_2},
    {"PixelationAmount", vertexFmt.FLOAT},
    {"ClipPlane", vertexFmt.VEC_3},
}

---@enum eShaderVertexAttributes
Module.eVertexAttributes = {
    COLOR_OFFSET = VertexAttributes_ColorOffset
}

---@enum eAnimationFlags
Module.eAnimationFlags = {
    IGNORE_COLOR_MODIFIERS = 1 << 0,
    GLITCH = 1 << 1,
    IS_LIGHT = 1 << 2,
    APPLY_LAYER_SCALE_TO_SPRITE = 1 << 3,
    CHAMPION = 1 << 4,
    STATIC = 1 << 5,
    IGNORE_GAME_TIME = 1 << 6,
    GOLDEN = 1 << 7,
    USE_SIMPLE_COLOR_OFFSET = 1 << 8, -- unused
    PROCEDURAL = 1 << 9,
    HAS_LAYER_LIGHTING = 1 << 10,
    HAS_NULL_LAYER_LIGHTING = 1 << 11,
    GLOW_UNK = 1 << 12,
    UNK_3 = 1 << 13,
}

---@enum eItemOverlayState
Module.eItemOverlayState = {
    INACTIVE = 0,
    WAITING = 1,
    ACTIVE = 2,
}

---@enum eFireTearFlags
Module.eFireTearFlags = {
    CANNOT_BE_EYE = 1 << 0,
    NO_TRACTOR_BEAM = 1 << 1,
    CANNOT_TRIGGER_STREAK_END = 1 << 2,
}

---@enum eTearDeathFlags
Module.eTearDeathFlags = {
    FLAG_0 = 1 << 0,
    FLAG_1 = 1 << 1,
    FLAG_2 = 1 << 2,
    FLAG_5 = 1 << 5,
    FLAG_6 = 1 << 6,
}

---@enum eCoopStat
Module.eCoopStat = {
    STAT_STAGE_TRANSITION = 0,
    STAT_GREEDY = 1,
    STAT_PRIDEFUL = 2,
    STAT_LUSTFUL = 3,
    STAT_ENVIOUS = 4,
    STAT_MYSTIC = 5,
    STAT_PILL_POPPER = 6,
    STAT_HEARTLESS = 7,
    STAT_EXPRESSIVE = 8,
    STAT_ESCAPE_ARTIST = 9,
    STAT_DRESSED_UP = 10,
    STAT_GAMBLER = 11,
    STAT_SAVIOUR = 12,
    STAT_BIG_SPENDER = 13,
    STAT_JANITOR = 14,
    STAT_WRATHFUL = 15,
    STAT_RECKLESS = 16,
    STAT_SLOTHFUL = 17,
    STAT_GLUTTONOUS = 18,
    STAT_EXPLORER = 19,
    STAT_BIG_BOSS = 20,
    STAT_ETERNAL = 21,
    NUM_COOP_STATS = 22,
}

return Module