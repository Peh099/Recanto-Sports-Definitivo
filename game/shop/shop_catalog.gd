extends RefCounted

# Only items in this list appear in the storefront. Original IDs remain unchanged
# so existing saves, purchases and locker equipment continue to work.
const ITEMS := {
    "headband": {"name": "Court Headband", "group": "court", "tag": "TENNIS", "description": "Keep sweat out of your eyes in a long rally.", "order": 0},
    "visor": {"name": "Rally Visor", "group": "court", "tag": "TENNIS", "description": "A classic visor for a sunny match point.", "order": 1},
    "bandana": {"name": "Street Court Bandana", "group": "court", "tag": "BASKET", "description": "Bold color for outdoor hoops.", "order": 2},
    "sleekvisor": {"name": "Neon Serve Visor", "group": "court", "tag": "TENNIS", "description": "Ready for the fastest serves.", "order": 3},
    "beanie": {"name": "Courtside Beanie", "group": "court", "tag": "FANS", "description": "Stay warm cheering from the stands.", "order": 4},
    "headphones": {"name": "Warm-up Headphones", "group": "court", "tag": "TRAINING", "description": "Find your rhythm before the whistle.", "order": 5},
    "jump_cap": {"name": "Jump Cap", "group": "arcade", "tag": "RETRO", "description": "A red cap with a golden court badge. Ready for the next jump.", "order": -1},
    "sprout": {"name": "Lucky Sprout", "group": "arcade", "tag": "RETRO", "description": "A tiny green boost for extra confidence.", "order": 7},
    "spinny_hat": {"name": "Spin Serve Hat", "group": "court", "tag": "TENNIS", "description": "A playful spinner for spectacular serves.", "order": 8},
    "crown": {"name": "Finals Crown", "group": "court", "tag": "CHAMPION", "description": "Celebrate your biggest finals victory.", "order": 9},
    "halo": {"name": "MVP Halo", "group": "court", "tag": "CHAMPION", "description": "A shining prize for a perfect performance.", "order": 10},
    "witch_hat": {"name": "Midnight Playmaker", "group": "arcade", "tag": "RETRO", "description": "A nod to late-night magic adventures.", "order": 11},
    "facemask": {"name": "Training Mask", "group": "court", "tag": "TRAINING", "description": "Street-court style.", "order": 12},
    "roundglasses": {"name": "Retro Fan Glasses", "group": "court", "tag": "FANS", "description": "Old-school style from the front row.", "order": 13},
    "square_glasses": {"name": "Coach Glasses", "group": "court", "tag": "TRAINING", "description": "Study the next play.", "order": 14},
    "punk_glasses": {"name": "Arcade Shades", "group": "court", "tag": "FANS", "description": "Colorful shades for match-day supporters.", "order": 15},
    "eyepatch": {"name": "Rival Eyepatch", "group": "arcade", "tag": "RETRO", "description": "A challenger has entered the court.", "order": 16},
    "swirlglasses": {"name": "Spin Vision", "group": "arcade", "tag": "FUN", "description": "See every impossible curve ball.", "order": 17},
    "nose_bandage": {"name": "Game Day Bandage", "group": "court", "tag": "BASKET", "description": "A detail for the last quarter.", "order": 18},
    "scarf": {"name": "Supporter Scarf", "group": "court", "tag": "FANS", "description": "Wear your team spirit.", "order": 19},
    "adventurebackpack": {"name": "Away Game Backpack", "group": "court", "tag": "TRAVEL", "description": "Pack for the next big match.", "order": 20},
    "cape": {"name": "Champion Cape", "group": "court", "tag": "CHAMPION", "description": "For a dramatic championship celebration.", "order": 21},
    "key": {"name": "Secret Arena Key", "group": "arcade", "tag": "RETRO", "description": "A souvenir from a hidden level.", "order": 22},
    "wings": {"name": "Victory Wings", "group": "court", "tag": "CHAMPION", "description": "Victory wings made for the podium.", "order": 23},
    "batwings": {"name": "Night League Wings", "group": "arcade", "tag": "RETRO", "description": "For moonlit arena matches.", "order": 24},
}

static func listed(id: String) -> bool:
    return ITEMS.has(id)

static func meta(id: String) -> Dictionary:
    return ITEMS.get(id, {})

static func name_for(item: AccessoryItem) -> String:
    return str(meta(item.id).get("name", item.name_or_id()))

static func keywords(id: String) -> String:
    var info: Dictionary = meta(id)
    return "%s %s %s %s" % [id, info.get("tag", ""), info.get("group", ""), info.get("description", "")]

static func order_of(id: String) -> int:
    return int(meta(id).get("order", 9999))

static func matches(id: String, collection: String) -> bool:
    return collection == "all" or str(meta(id).get("group", "")) == collection

static func accent(id: String) -> Color:
    var info: Dictionary = meta(id)
    if str(info.get("tag", "")) == "BASKET":
        return Color("#FF806D")
    if str(info.get("tag", "")) == "CHAMPION":
        return Color("#FFD45D")
    if str(info.get("group", "")) == "arcade":
        return Color("#B7A2FF")
    return Color("#60E3BB")
