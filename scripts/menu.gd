extends Node
# Main menu: 3D character showcase with an animated camera, plus START / CHARACTER / INVENTORY / WEAPONS / SETTINGS / EXIT.
const U = preload("res://scripts/util.gd")
const CHARS = preload("res://scripts/chars.gd")

var cam: Camera3D
var stage: Node3D
var show_model: Node3D
var ui: CanvasLayer
var panel: ColorRect
var top_info: Label
var coin_l: Label
var toast_l: Label
var toast_until := 0.0
var section := "main"
var look_target := Vector3(-1.1, 1.0, 0.0)
var dist := 4.6
var orbit := 0.0
var preview_char := ""
var preview_weapon := "pistol"
var skin_target := 0
const ROW_H := 76.0
const MAP_DESC := [
    "Open desert base: central bunker, containers, sandbags and two watch towers.",
    "Tight indoor warehouse: pillars, stacked containers, shelves and ramps.",
    "Training arena: crossing walls, low cover and raised platforms."]

# Small top-down schematic of the selected map.
class MapPreview extends Control:
    var idx := 0
    func _draw() -> void:
        var s := size
        var grounds := [Color(0.76, 0.66, 0.45), Color(0.42, 0.42, 0.44), Color(0.7, 0.72, 0.75)]
        var wall := Color(0.38, 0.3, 0.2) if idx == 0 else (Color(0.22, 0.24, 0.28) if idx == 1 else Color(0.45, 0.52, 0.6))
        draw_rect(Rect2(Vector2.ZERO, s), grounds[idx])
        draw_rect(Rect2(s.x * 0.3, s.y * 0.88, s.x * 0.4, s.y * 0.08), Color(0.2, 0.5, 1.0, 0.85))
        draw_rect(Rect2(s.x * 0.3, s.y * 0.04, s.x * 0.4, s.y * 0.08), Color(1.0, 0.3, 0.2, 0.85))
        if idx == 0:
            draw_rect(Rect2(s.x * 0.47, 0, s.x * 0.06, s.y), Color(0.25, 0.25, 0.27))
            draw_rect(Rect2(s.x * 0.36, s.y * 0.4, s.x * 0.28, s.y * 0.2), wall, false, 5.0)
            draw_rect(Rect2(s.x * 0.08, s.y * 0.55, s.x * 0.16, s.y * 0.15), wall, false, 4.0)
            draw_rect(Rect2(s.x * 0.76, s.y * 0.3, s.x * 0.16, s.y * 0.15), wall, false, 4.0)
            for r in [Rect2(0.15, 0.2, 0.12, 0.05), Rect2(0.7, 0.7, 0.12, 0.05), Rect2(0.25, 0.75, 0.12, 0.05), Rect2(0.62, 0.2, 0.12, 0.05)]:
                draw_rect(Rect2(s.x * r.position.x, s.y * r.position.y, s.x * r.size.x, s.y * r.size.y), Color(0.2, 0.35, 0.55))
        elif idx == 1:
            for gx in 4:
                for gy in 3:
                    draw_circle(Vector2(s.x * (0.15 + gx * 0.23), s.y * (0.3 + gy * 0.2)), 6.0, Color(0.55, 0.55, 0.58))
            for r in [Rect2(0.2, 0.2, 0.14, 0.05), Rect2(0.62, 0.25, 0.14, 0.05), Rect2(0.3, 0.55, 0.14, 0.05), Rect2(0.58, 0.7, 0.14, 0.05), Rect2(0.1, 0.45, 0.14, 0.05)]:
                draw_rect(Rect2(s.x * r.position.x, s.y * r.position.y, s.x * r.size.x, s.y * r.size.y), Color(0.8, 0.45, 0.1))
            draw_rect(Rect2(0, s.y * 0.495, s.x, s.y * 0.01), Color(0.85, 0.55, 0.1))
        else:
            draw_rect(Rect2(s.x * 0.485, s.y * 0.2, s.x * 0.03, s.y * 0.6), wall)
            draw_rect(Rect2(s.x * 0.2, s.y * 0.485, s.x * 0.6, s.y * 0.03), wall)
            for px in [0.12, 0.76]:
                for py in [0.3, 0.62]:
                    draw_rect(Rect2(s.x * px, s.y * py, s.x * 0.12, s.y * 0.04), Color(0.2, 0.55, 0.9))
        draw_rect(Rect2(Vector2.ZERO, s), Color(0.08, 0.1, 0.08), false, 5.0)
        draw_string(ThemeDB.fallback_font, Vector2(0, s.y * 0.95), "YOU", HORIZONTAL_ALIGNMENT_CENTER, s.x, 18, Color.WHITE)
        draw_string(ThemeDB.fallback_font, Vector2(0, s.y * 0.11), "ENEMY", HORIZONTAL_ALIGNMENT_CENTER, s.x, 18, Color.WHITE)

func _ready() -> void:
    get_tree().paused = false
    TC.reset()
    preview_char = str(Save.D.character)
    Sfx.play_music()
    _build_world()
    _build_ui()
    _show_char(preview_char)

func _process(delta: float) -> void:
    orbit += delta * 0.35
    var target := 4.6
    var lt := Vector3(-1.1, 1.0, 0)
    if section == "weapons":
        target = 2.4
        lt = Vector3(-0.7, 1.1, 0)
    elif section != "main" and section != "start":
        target = 3.4
        lt = Vector3(-0.9, 1.0, 0)
    dist = lerpf(dist, target, minf(1.0, delta * 2.5))
    look_target = look_target.lerp(lt, minf(1.0, delta * 2.5))
    var ang := sin(orbit) * deg_to_rad(16.0)
    cam.position = look_target + Basis(Vector3.UP, ang) * Vector3(0, 0.5, dist)
    cam.look_at(look_target)
    if show_model and section != "weapons":
        show_model.scale = Vector3.ONE * (1.0 + sin(Time.get_ticks_msec() * 0.0016) * 0.008)
    if section == "weapons": stage.rotate_y(delta * 0.2)
    var tl := toast_until - Time.get_ticks_msec() / 1000.0
    toast_l.modulate.a = clampf(tl, 0.0, 1.0)
    top_info.text = "LV %d" % Save.level()
    coin_l.text = str(int(Save.D.coins))

# ---------------- 3D world ----------------
func _build_world() -> void:
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.05, 0.07, 0.05)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.45, 0.48, 0.42)
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation = Vector3(deg_to_rad(-35), deg_to_rad(-30), 0)
    sun.light_energy = 1.1
    add_child(sun)
    var rim := OmniLight3D.new()
    rim.light_color = Color(1, 0.62, 0.12)
    rim.light_energy = 3.0
    rim.omni_range = 9.0
    rim.position = Vector3(1.5, 2.2, -2.5)
    add_child(rim)
    cam = Camera3D.new()
    cam.fov = 40.0
    add_child(cam)
    cam.make_current()
    var cyl := CylinderMesh.new()
    cyl.top_radius = 1.7
    cyl.bottom_radius = 1.7
    cyl.height = 0.05
    U.shape(self, cyl, Vector3(0, -0.04, 0), Color(0.12, 0.14, 0.1))
    var ring := CylinderMesh.new()
    ring.top_radius = 1.75
    ring.bottom_radius = 1.75
    ring.height = 0.02
    U.shape(self, ring, Vector3(0, -0.02, 0), Color(1, 0.62, 0.12), true)
    for i in 9:
        var a := deg_to_rad(i * 40.0)
        var pil := U.box(self, Vector3(sin(a) * 9.0, 2.5, -7.0 - cos(a) * 3.0), Vector3(1.2, 5.0 + (i % 3) * 2.0, 1.0), Color(0.1 + (i % 2) * 0.03, 0.13, 0.1), 0.0, false)
        pil.rotation.y = i * 0.3
    U.box(self, Vector3(0, 3, -10), Vector3(30, 8, 0.5), Color(0.08, 0.1, 0.08), 0.0, false)
    U.box(self, Vector3(0, -0.06, -4), Vector3(30, 0.02, 18), Color(0.07, 0.09, 0.07), 0.0, false)
    stage = Node3D.new()
    add_child(stage)

func _clear_model() -> void:
    if show_model:
        show_model.queue_free()
        show_model = null

func _show_char(id: String) -> void:
    preview_char = id
    _clear_model()
    show_model = U.model("char_" + id, 1.8, false, false, str(Save.D.char_skin))
    stage.add_child(show_model)
    stage.rotation = Vector3(0, PI, 0)   # characters face -Z in game; turn them toward the menu camera

func _show_weapon(id: String) -> void:
    preview_weapon = id
    _clear_model()
    var d := DB.weapon(id)
    show_model = U.model("wpn_" + id, 1.6, true, Save.flipped(d), str(Save.D.weapon_skin))
    show_model.position = Vector3(0, 1.1, 0)
    stage.add_child(show_model)
    stage.rotation = Vector3(0, PI / 2.0, 0)

# ---------------- UI ----------------
class DragArea extends Control:
    var target: Node3D
    func _ready() -> void:
        mouse_filter = Control.MOUSE_FILTER_STOP
    func _gui_input(e: InputEvent) -> void:
        if e is InputEventScreenDrag and target: target.rotate_y(e.relative.x * 0.01)

func _build_ui() -> void:
    ui = CanvasLayer.new()
    add_child(ui)
    var drag := DragArea.new()
    drag.target = stage
    ui.add_child(drag)
    U.place(drag, Vector2(1, 0), Vector2(0, 100), Vector2(700, 880))
    var t := U.lbl(ui, "LILELTI", 110, Color(1, 0.62, 0.12))
    U.place(t, Vector2(0, 0), Vector2(60, 30), Vector2(800, 140))
    var s := U.lbl(ui, "OFFLINE TACTICAL SHOOTER", 28, Color(0.8, 0.85, 0.7))
    U.place(s, Vector2(0, 0), Vector2(66, 165), Vector2(800, 40))
    top_info = U.lbl(ui, "", 34, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
    U.place(top_info, Vector2(1, 0), Vector2(380, 20), Vector2(200, 60))
    var st_i := U.icon_rect(ui, "star", Color(1, 0.62, 0.12))
    U.place(st_i, Vector2(1, 0), Vector2(590, 26), Vector2(46, 46))
    coin_l = U.lbl(ui, "", 34, Color(0.4, 0.85, 0.4), HORIZONTAL_ALIGNMENT_RIGHT)
    U.place(coin_l, Vector2(1, 0), Vector2(110, 20), Vector2(240, 60))
    var co_i := U.icon_rect(ui, "coin", Color(0.4, 0.85, 0.4))
    U.place(co_i, Vector2(1, 0), Vector2(50, 26), Vector2(48, 48))
    var names := ["START GAME", "CHARACTER", "INVENTORY", "WEAPON COLLECTION", "SETTINGS", "EXIT GAME"]
    var acts := [_show_start, _show_character, func(): _show_inventory(0), _show_weapons, _show_settings, _quit]
    for i in 6:
        var b := U.btn(ui, names[i], acts[i], 34, Color(0.32, 0.4, 0.2) if i == 0 else Color(0.15, 0.2, 0.13, 0.95), HORIZONTAL_ALIGNMENT_CENTER, ["play", "person", "bag", "gun", "gear", "exit"][i])
        U.place(b, Vector2(0, 0), Vector2(60, 240 + i * 120), Vector2(440, 100))
    panel = ColorRect.new()
    panel.color = Color(0.06, 0.08, 0.06, 0.9)
    ui.add_child(panel)
    U.place(panel, Vector2(0, 0), Vector2(560, 100), Vector2(1000, 940))
    panel.visible = false
    toast_l = U.lbl(ui, "", 40, Color(1, 0.62, 0.12), HORIZONTAL_ALIGNMENT_CENTER)
    U.place(toast_l, Vector2(0.5, 1), Vector2(0, 20), Vector2(1200, 70))

func _toast(s: String) -> void:
    toast_l.text = s
    toast_until = Time.get_ticks_msec() / 1000.0 + 2.2

func _open(sec: String, title: String) -> void:
    Save.save()
    section = sec
    panel.visible = true
    U.clear(panel)
    var t := U.lbl(panel, title, 44, Color(1, 0.62, 0.12), HORIZONTAL_ALIGNMENT_CENTER)
    U.place(t, Vector2(0, 0), Vector2(0, 10), Vector2(1000, 70))
    panel.modulate.a = 0.0
    create_tween().tween_property(panel, "modulate:a", 1.0, 0.2)

func _quit() -> void:
    Save.save()
    get_tree().quit()

func _row_y(i: int) -> float:
    return 90.0 + i * ROW_H

func _rows(rows: Array, start := 0) -> void:
    for i in rows.size():
        var r: Dictionary = rows[i]
        var y := _row_y(i + start)
        var on: bool = r.get("on", false)
        var lb := U.btn(panel, str(r.label), r.get("preview", func(): pass), 28, Color(0.32, 0.4, 0.2) if on else Color(0.15, 0.2, 0.13, 0.95), HORIZONTAL_ALIGNMENT_LEFT, str(r.get("icon", "")))
        U.place(lb, Vector2(0, 0), Vector2(20, y), Vector2(620, ROW_H - 8))
        if r.has("btn"):
            var ab := U.btn(panel, str(r.btn), r.act, 26, Color(0.32, 0.4, 0.2) if on else Color(0.6, 0.38, 0.07))
            U.place(ab, Vector2(0, 0), Vector2(660, y), Vector2(320, ROW_H - 8))

func _choice(i: int, title: String, opts: Array, cur: int, setter: Callable, refresh: Callable) -> void:
    var y := _row_y(i)
    var l := U.lbl(panel, title, 26, Color(0.85, 0.9, 0.75))
    U.place(l, Vector2(0, 0), Vector2(20, y), Vector2(250, ROW_H - 8))
    var w := 700.0 / opts.size()
    for k in opts.size():
        var b := U.btn(panel, str(opts[k]), _choice_click.bind(setter, k, refresh), 22, Color(0.45, 0.55, 0.2) if k == cur else Color(0.15, 0.2, 0.13, 0.95))
        U.place(b, Vector2(0, 0), Vector2(280 + k * w, y), Vector2(w - 8, ROW_H - 8))

func _choice_click(setter: Callable, k: int, refresh: Callable) -> void:
    setter.call(k)
    refresh.call()

func _set_quality(k: int) -> void:
    Save.D.quality = k
    Save.apply_settings()

func _set_fps(k: int) -> void:
    Save.D.fps = [30, 45, 60][k]
    Save.apply_settings()

func _set_music(v: float) -> void:
    Save.D.music = v
    Sfx.update_volumes()

func _slider(i: int, title: String, lo: float, hi: float, v: float, setter: Callable) -> void:
    var y := _row_y(i)
    var l := U.lbl(panel, title, 26, Color(0.85, 0.9, 0.75))
    U.place(l, Vector2(0, 0), Vector2(20, y), Vector2(250, ROW_H - 8))
    var sl := HSlider.new()
    sl.min_value = lo
    sl.max_value = hi
    sl.step = 0.01
    sl.value = v
    sl.value_changed.connect(setter)
    panel.add_child(sl)
    U.place(sl, Vector2(0, 0), Vector2(290, y + 10), Vector2(680, 40))

# ---------------- sections ----------------
func _show_start() -> void:
    _open("start", "START GAME")
    _show_char(str(Save.D.character))
    var modes := ["CS", "BOTS", "PRACTICE"]
    _choice(0, "MODE", ["CS RANK 5v5", "BOT MATCH", "PRACTICE"], modes.find(DB.mode), func(k): DB.mode = modes[k], _show_start)
    _choice(1, "MAP", ["DESERT BASE", "WAREHOUSE", "ARENA"], DB.map_index, _set_map, _show_start)
    _choice(2, "DIFFICULTY", DB.DIFF_NAMES, DB.difficulty, func(k): DB.difficulty = k, _show_start)
    _choice(3, "CAMERA", ["FIRST PERSON", "THIRD PERSON"], 0 if Save.D.first_person else 1, func(k): Save.D.first_person = (k == 0), _show_start)
    var mp := MapPreview.new()
    mp.idx = DB.map_index
    panel.add_child(mp)
    U.place(mp, Vector2(0, 0), Vector2(20, 410), Vector2(460, 300))
    var info := U.lbl(panel, "Character: %s\n%s\n%s" % [DB.char_name(str(Save.D.character)), DB.MAP_NAMES[DB.map_index], MAP_DESC[DB.map_index]], 24)
    U.place(info, Vector2(0, 0), Vector2(500, 410), Vector2(480, 150))
    var desc := "First team to win 5 rounds. Buy weapons before every round with match money."
    if DB.mode == "BOTS": desc = "Team deathmatch against AI bots with respawns. First team to 30 kills."
    elif DB.mode == "PRACTICE": desc = "Free shooting range with moving targets. Unlimited money - test every weapon."
    var d := U.lbl(panel, desc, 24, Color(0.8, 0.85, 0.7))
    U.place(d, Vector2(0, 0), Vector2(500, 575), Vector2(480, 140))
    var go := U.btn(panel, "START", _start_match, 44, Color(0.32, 0.4, 0.2), HORIZONTAL_ALIGNMENT_CENTER, "play")
    U.place(go, Vector2(0.5, 1), Vector2(0, 30), Vector2(700, 110))

func _set_map(k: int) -> void:
    DB.map_index = k
    _toast("Map: " + DB.MAP_NAMES[k])

func _start_match() -> void:
    Save.save()
    get_tree().change_scene_to_file("res://scenes/game.tscn")

var card_btns := {}
var char_sel_btn: Button

func _show_character() -> void:
    _open("character", "CHARACTER  (%d)" % DB.char_ids.size())
    if preview_char == "" or not DB.char_ids.has(preview_char): preview_char = str(Save.D.character)
    _show_char(preview_char)
    var sc := ScrollContainer.new()
    sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    sc.scroll_deadzone = 14
    panel.add_child(sc)
    U.place(sc, Vector2(0, 0), Vector2(14, 88), Vector2(972, 700))
    var grid := GridContainer.new()
    grid.columns = 4
    grid.add_theme_constant_override("h_separation", 10)
    grid.add_theme_constant_override("v_separation", 10)
    sc.add_child(grid)
    card_btns.clear()
    for id in DB.char_ids:
        var cid: String = id
        var b := Button.new()
        b.custom_minimum_size = Vector2(228, 275)
        b.text = DB.char_name(cid)
        b.add_theme_font_size_override("font_size", 22)
        var th: Texture2D = CHARS.thumb(cid)
        if th != null:
            b.icon = th
            b.expand_icon = true
            b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
            b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
            b.add_theme_constant_override("icon_max_width", 160)
        b.pressed.connect(_pick_char.bind(cid))
        grid.add_child(b)
        card_btns[cid] = b
    char_sel_btn = U.btn(panel, "SELECT", _equip_current, 30, Color(0.32, 0.4, 0.2), HORIZONTAL_ALIGNMENT_CENTER, "check")
    U.place(char_sel_btn, Vector2(0, 1), Vector2(14, 14), Vector2(560, 72))
    var l := U.btn(panel, "<", func(): stage.rotate_y(0.8), 30)
    U.place(l, Vector2(0, 1), Vector2(590, 14), Vector2(190, 72))
    var r := U.btn(panel, ">", func(): stage.rotate_y(-0.8), 30)
    U.place(r, Vector2(0, 1), Vector2(796, 14), Vector2(190, 72))
    _refresh_cards()

func _refresh_cards() -> void:
    for id in card_btns:
        var b: Button = card_btns[id]
        var col := Color(0.15, 0.2, 0.13, 0.95)
        if id == str(Save.D.character): col = Color(0.32, 0.42, 0.2)
        if id == preview_char: col = Color(0.62, 0.4, 0.08)
        b.add_theme_stylebox_override("normal", U.style(col))
        b.add_theme_stylebox_override("hover", U.style(col.lightened(0.15)))
        b.add_theme_stylebox_override("pressed", U.style(col.darkened(0.2)))
        b.add_theme_stylebox_override("focus", U.style(col))
    if char_sel_btn != null:
        var eq: bool = str(Save.D.character) == preview_char
        char_sel_btn.text = "EQUIPPED" if eq else "SELECT  " + DB.char_name(preview_char)

func _pick_char(id: String) -> void:
    Sfx.play("ui")
    preview_char = id
    _show_char(id)
    _refresh_cards()

func _equip_current() -> void:
    Save.D.character = preview_char
    Save.save()
    Sfx.play("buy")
    _refresh_cards()
    _toast("Equipped: " + DB.char_name(preview_char))

func _show_inventory(tab: int) -> void:
    _open("inventory", "INVENTORY")
    var tabs := ["CHARACTERS", "SKINS", "WEAPONS", "GEAR"]
    for i in 4:
        var tb := U.btn(panel, tabs[i], func(): _show_inventory(i), 20, Color(0.45, 0.55, 0.2) if i == tab else Color(0.15, 0.2, 0.13, 0.95), HORIZONTAL_ALIGNMENT_CENTER, ["person", "star", "gun", "shield"][i])
        U.place(tb, Vector2(0, 0), Vector2(20 + i * 245, 90), Vector2(235, 66))
    var rows := []
    if tab == 0:
        _show_char(str(Save.D.character))
        var go := U.btn(panel, "OPEN CHARACTER SELECT  (%d)" % DB.char_ids.size(), _show_character, 28, Color(0.32, 0.4, 0.2), HORIZONTAL_ALIGNMENT_CENTER, "person")
        U.place(go, Vector2(0, 0), Vector2(20, _row_y(1)), Vector2(960, ROW_H))
        var n := U.lbl(panel, "Equipped: %s" % DB.char_name(str(Save.D.character)), 28, Color(0.8, 0.85, 0.7))
        U.place(n, Vector2(0, 0), Vector2(20, _row_y(2) + 10), Vector2(960, 60))
    elif tab == 1:
        var tg := U.btn(panel, "Apply to: %s  (tap to switch)" % ("CHARACTER SKIN" if skin_target == 0 else "WEAPON SKIN"), _toggle_skin_target, 22)
        U.place(tg, Vector2(0, 0), Vector2(20, _row_y(1)), Vector2(960, ROW_H - 8))
        for i in DB.SKIN_IDS.size():
            var sid: String = DB.SKIN_IDS[i]
            var cost: int = DB.SKIN_COST[i]
            var owned: bool = Save.D.skins.has(sid)
            var cur: String = Save.D.char_skin if skin_target == 0 else Save.D.weapon_skin
            var eq2 := cur == sid
            rows.append({"label": DB.SKIN_NAMES[i], "on": eq2, "btn": "EQUIPPED" if eq2 else ("SELECT" if owned else "UNLOCK %d" % cost), "act": func(): _equip_skin(sid, cost, owned)})
        _rows(rows, 2)
        return
    elif tab == 2:
        _weapon_rows(rows, true)
    else:
        _gear_row(rows, "armor", "Body armor at match start", 600)
        _gear_row(rows, "grenades", "2 grenades at match start", 400)
        var n := U.lbl(panel, "Gear is a permanent upgrade carried into every match.\nArmor and grenades can also be bought in the in-match shop.", 24, Color(0.8, 0.85, 0.7))
        U.place(n, Vector2(0, 0), Vector2(20, 400), Vector2(960, 120))
    _rows(rows, 1)

func _equip_inv_char(cid: String) -> void:
    Save.D.character = cid
    Save.save()
    _show_char(cid)
    _show_inventory(0)

func _toggle_skin_target() -> void:
    skin_target = 1 - skin_target
    _show_inventory(1)

func _equip_skin(sid: String, cost: int, owned: bool) -> void:
    if not owned:
        if int(Save.D.coins) < cost:
            _toast("Not enough coins")
            return
        Save.D.coins -= cost
        Save.D.skins.append(sid)
        Sfx.play("buy")
    if skin_target == 0:
        Save.D.char_skin = sid
        _show_char(str(Save.D.character))
    else:
        Save.D.weapon_skin = sid
    Save.save()
    _show_inventory(1)

func _gear_row(rows: Array, id: String, label: String, cost: int) -> void:
    var owned: bool = Save.D.gear.has(id)
    rows.append({"label": label, "on": owned, "btn": "OWNED" if owned else "UNLOCK %d" % cost, "act": _buy_gear.bind(id, cost)})

func _buy_gear(id: String, cost: int) -> void:
    if Save.D.gear.has(id): return
    if int(Save.D.coins) < cost:
        _toast("Not enough coins")
        return
    Save.D.coins -= cost
    Save.D.gear.append(id)
    Sfx.play("buy")
    Save.save()
    _show_inventory(3)

func _weapon_rows(rows: Array, in_inv: bool) -> void:
    for d in DB.WEAPONS:
        var dd: Dictionary = d
        var owned: bool = Save.D.weapons.has(dd.id)
        var eq: bool = Save.D.start_weapon == dd.id
        rows.append({"label": "%s  ($%d)" % [dd.name, DB.price(dd)], "on": eq, "icon": "gun",
            "btn": "START WEAPON" if eq else ("SELECT" if owned else "UNLOCK %d" % int(dd.coin)),
            "preview": _preview_weapon.bind(dd.id, in_inv),
            "act": _pick_weapon.bind(dd, owned, in_inv)})

func _preview_weapon(id: String, in_inv: bool) -> void:
    _show_weapon(id)
    _refresh_weapons(in_inv)

func _refresh_weapons(in_inv: bool) -> void:
    if in_inv: _show_inventory(2)
    else: _show_weapons()

func _pick_weapon(dd: Dictionary, owned: bool, in_inv: bool) -> void:
    if not owned:
        if int(Save.D.coins) < int(dd.coin):
            _toast("Not enough coins")
            return
        Save.D.coins -= int(dd.coin)
        Save.D.weapons.append(dd.id)
        Sfx.play("buy")
    Save.D.start_weapon = dd.id
    Save.save()
    _show_weapon(dd.id)
    _refresh_weapons(in_inv)

func _show_weapons() -> void:
    _open("weapons", "WEAPON COLLECTION")
    _show_weapon(preview_weapon)
    var rows := []
    _weapon_rows(rows, false)
    _rows(rows)
    var st := U.lbl(panel, DB.stats(DB.weapon(preview_weapon)), 24)
    U.place(st, Vector2(0, 0), Vector2(20, 710), Vector2(640, 150))
    var fl := U.btn(panel, "FLIP DIRECTION", _flip_weapon, 24)
    U.place(fl, Vector2(0, 0), Vector2(680, 720), Vector2(300, 80))
    var hint := U.lbl(panel, "Start weapon is used in Bot Match and Practice. If a gun points backwards, press FLIP DIRECTION.", 20, Color(0.8, 0.85, 0.7))
    U.place(hint, Vector2(0, 1), Vector2(20, 20), Vector2(960, 70))

func _flip_weapon() -> void:
    var d := DB.weapon(preview_weapon)
    Save.D.flips[d.id] = not Save.flipped(d)
    Save.save()
    _show_weapon(preview_weapon)

func _show_settings() -> void:
    _open("settings", "SETTINGS")
    _show_char(str(Save.D.character))
    var d: Dictionary = Save.D
    var fps_idx := 0 if int(d.fps) <= 30 else (1 if int(d.fps) <= 45 else 2)
    _choice(0, "GRAPHICS", ["LOW", "MEDIUM", "HIGH", "ULTRA"], int(d.quality), _set_quality, _show_settings)
    _choice(1, "FPS", ["30", "45", "60"], fps_idx, _set_fps, _show_settings)
    _slider(2, "SOUND", 0.0, 1.0, float(d.sfx), func(v): d.sfx = v)
    _slider(3, "MUSIC", 0.0, 1.0, float(d.music), _set_music)
    _slider(4, "SENSITIVITY", 0.2, 3.0, float(d.sens), func(v): d.sens = v)
    _slider(5, "CAMERA SENS", 0.2, 3.0, float(d.cam_sens), func(v): d.cam_sens = v)
    _slider(6, "AIM SENS", 0.2, 2.0, float(d.aim_sens), func(v): d.aim_sens = v)
    _choice(7, "HUD LAYOUT", ["SMALL", "MEDIUM", "LARGE"], int(d.layout), func(k): d.layout = k, _show_settings)
    _choice(8, "FIRE BUTTON", ["RIGHT", "LEFT + RIGHT"], 1 if d.left_fire else 0, func(k): d.left_fire = (k == 1), _show_settings)
    _choice(9, "LANGUAGE", ["ENGLISH", "BANGLISH"], int(d.language), func(k): d.language = k, _show_settings)
