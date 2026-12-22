extends Node
# Static game data + economy config (edit res://economy.json to change prices/rewards).

const WEAPONS := [
    {"id": "pistol", "name": "Pistol", "slot": "pistol", "price": 0, "damage": 22, "pellets": 1, "rpm": 400, "mag": 12, "reserve": 48, "spread": 1.2, "recoil": 1.0, "reload": 1.3, "range": 120.0, "length": 0.45, "zoom": 0.0, "auto": false, "flip": false, "sound": "shot", "coin": 0},
    {"id": "deagle", "name": "Desert Eagle", "slot": "pistol", "price": 500, "damage": 55, "pellets": 1, "rpm": 220, "mag": 7, "reserve": 28, "spread": 0.8, "recoil": 3.0, "reload": 1.5, "range": 120.0, "length": 0.5, "zoom": 0.0, "auto": false, "flip": false, "sound": "shot", "coin": 300},
    {"id": "m590", "name": "M590", "slot": "primary", "price": 800, "damage": 14, "pellets": 9, "rpm": 70, "mag": 8, "reserve": 32, "spread": 4.0, "recoil": 4.0, "reload": 2.4, "range": 40.0, "length": 0.95, "zoom": 0.0, "auto": false, "flip": false, "sound": "shotgun", "coin": 400},
    {"id": "model12", "name": "Model 12", "slot": "primary", "price": 900, "damage": 13, "pellets": 9, "rpm": 60, "mag": 6, "reserve": 24, "spread": 4.5, "recoil": 4.5, "reload": 2.6, "range": 40.0, "length": 1.0, "zoom": 0.0, "auto": false, "flip": false, "sound": "shotgun", "coin": 500},
    {"id": "p90", "name": "P90", "slot": "primary", "price": 1200, "damage": 18, "pellets": 1, "rpm": 850, "mag": 50, "reserve": 150, "spread": 2.5, "recoil": 0.8, "reload": 2.0, "range": 90.0, "length": 0.6, "zoom": 0.0, "auto": true, "flip": false, "sound": "shot", "coin": 600},
    {"id": "woodpecker", "name": "Woodpecker", "slot": "primary", "price": 1500, "damage": 60, "pellets": 1, "rpm": 280, "mag": 10, "reserve": 40, "spread": 0.5, "recoil": 3.0, "reload": 2.2, "range": 150.0, "length": 1.1, "zoom": 2.2, "auto": false, "flip": false, "sound": "heavy", "coin": 700},
    {"id": "m4a1", "name": "M4A1", "slot": "primary", "price": 2000, "damage": 28, "pellets": 1, "rpm": 700, "mag": 30, "reserve": 120, "spread": 1.5, "recoil": 1.5, "reload": 2.0, "range": 120.0, "length": 0.95, "zoom": 0.0, "auto": true, "flip": false, "sound": "shot", "coin": 900},
    {"id": "awm", "name": "AWM", "slot": "primary", "price": 2500, "damage": 130, "pellets": 1, "rpm": 45, "mag": 5, "reserve": 20, "spread": 0.1, "recoil": 7.0, "reload": 3.0, "range": 250.0, "length": 1.4, "zoom": 3.5, "auto": false, "flip": false, "sound": "heavy", "coin": 1000},
]
const CH = preload("res://scripts/chars.gd")
# older static models that are still shipped as plain .glb files
const LEGACY_IDS := ["dasha", "kelly", "indian", "hiphop", "k", "wukong"]
const LEGACY_NAMES := ["Dasha", "Elite Kelly", "Indian Look", "Hip Hop", "K", "Wukong"]
var char_ids: Array = []
const SKIN_IDS := ["default", "midnight", "crimson", "gold", "jungle"]
const SKIN_NAMES := ["Default", "Midnight", "Crimson", "Gold", "Jungle"]
const SKIN_COST := [0, 250, 300, 500, 300]
const SKIN_COLORS := [Color.WHITE, Color(0.45, 0.5, 0.75), Color(0.95, 0.3, 0.3), Color(1, 0.82, 0.3), Color(0.5, 0.8, 0.45)]
const MAP_NAMES := ["Desert Military Base", "Industrial Warehouse", "Modern Training Arena"]
const DIFF_NAMES := ["EASY", "NORMAL", "HARD", "EXPERT"]

var eco := {
    "start_money": 3000, "round_win": 2000, "round_loss": 1000, "kill": 200, "max_money": 16000,
    "armor_price": 650, "grenade_price": 300, "ammo_price": 200, "rounds_to_win": 5, "bot_kills_to_win": 30,
    "buy_time": 20.0, "round_time": 100.0, "respawn_time": 4.0, "coins_win": 300, "coins_loss": 100,
    "coins_per_kill": 10, "xp_win": 150, "xp_loss": 60, "prices": {}
}
# session selections (set by the menu)
var mode := "CS"          # CS, BOTS, PRACTICE
var map_index := 0
var difficulty := 1
var selftest := false      # set by CI: --selftest mode=BOTS map=1

func _ready() -> void:
    char_ids = CH.ids().duplicate()
    for lid in LEGACY_IDS:
        if not char_ids.has(lid): char_ids.append(lid)
    for a in OS.get_cmdline_user_args():
        if a == "--selftest": selftest = true
        elif a.begins_with("mode="): mode = a.substr(5)
        elif a.begins_with("map="): map_index = int(a.substr(4))
    var f := FileAccess.open("res://economy.json", FileAccess.READ)
    if f:
        var d = JSON.parse_string(f.get_as_text())
        if d is Dictionary:
            for k in d: eco[k] = d[k]

func weapon(id: String) -> Dictionary:
    for w in WEAPONS:
        if w.id == id: return w
    return WEAPONS[0]

func price(w: Dictionary) -> int:
    var p: Dictionary = eco.prices
    return int(p.get(w.id, w.price))

func char_name(id: String) -> String:
    var n: String = CH.display_name(id)
    if n != "": return n
    var i := LEGACY_IDS.find(id)
    return LEGACY_NAMES[i] if i >= 0 else id

func stats(w: Dictionary) -> String:
    return "%s\nDamage %d%s   Rate %d rpm\nMagazine %d / %d   Recoil %.1f\n%s%s" % [w.name, w.damage, (" x%d" % w.pellets) if w.pellets > 1 else "", w.rpm, w.mag, w.reserve, w.recoil, "Full-auto" if w.auto else "Semi-auto", ("   Scope x%.1f" % w.zoom) if w.zoom > 0 else ""]
