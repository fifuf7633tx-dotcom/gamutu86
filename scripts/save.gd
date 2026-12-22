extends Node
# Local JSON save (user://lilelti.json). Nothing is sent anywhere - fully offline.

const PATH := "user://lilelti.json"
var D := {}

func _defaults() -> Dictionary:
    return {
        "character": "dasha", "char_skin": "default", "weapon_skin": "default", "start_weapon": "pistol",
        "chars": ["dasha", "kelly"], "weapons": ["pistol"], "skins": ["default"], "gear": [], "flips": {},
        "coins": 500, "xp": 0, "matches": 0, "wins": 0, "kills": 0, "deaths": 0, "headshots": 0, "shots": 0, "hits": 0,
        "quality": 2, "fps": 60, "layout": 1, "language": 0, "sfx": 0.8, "music": 0.5, "sens": 1.0, "cam_sens": 1.0, "aim_sens": 0.6,
        "left_fire": false, "first_person": true,
    }

func _ready() -> void:
    D = _defaults()
    if FileAccess.file_exists(PATH):
        var f := FileAccess.open(PATH, FileAccess.READ)
        var d = JSON.parse_string(f.get_as_text())
        if d is Dictionary:
            for k in d: D[k] = d[k]
    if DB.char_ids.size() > 0 and not DB.char_ids.has(str(D.character)): D.character = DB.char_ids[0]
    apply_settings()

func save() -> void:
    var f := FileAccess.open(PATH, FileAccess.WRITE)
    if f: f.store_string(JSON.stringify(D))

func level() -> int:
    return 1 + int(D.xp) / 500

func flipped(w: Dictionary) -> bool:
    return bool(D.flips.get(w.id, w.flip))

func apply_settings() -> void:
    Engine.max_fps = int(D.fps)
    var q := clampi(int(D.quality), 0, 3)
    var vp := get_tree().root
    vp.scaling_3d_scale = [0.6, 0.75, 0.9, 1.0][q]
    vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
    if Sfx: Sfx.update_volumes()
