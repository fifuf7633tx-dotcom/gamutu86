extends CanvasLayer
# In-game HUD: touch controls, bars, minimap, pause and end-of-match screens.
const U = preload("res://scripts/util.gd")
const ICONS = preload("res://scripts/icons.gd")
const KEY_ICONS := {"fire": "fire", "fire2": "fire", "aim": "aim", "jump": "jump", "reload": "reload", "crouch": "crouch", "switch": "swap", "grenade": "grenade"}

class TouchBtn extends Control:
    var key := ""
    var text := ""
    var col := Color(1, 1, 1, 0.4)
    var fs := 26
    var is_down := false
    var icon: Texture2D = null
    func _ready() -> void:
        mouse_filter = Control.MOUSE_FILTER_STOP
    func _gui_input(e: InputEvent) -> void:
        if e is InputEventScreenTouch:
            is_down = e.pressed
            if e.pressed: TC.down(key)
            else: TC.up(key)
            queue_redraw()
    func _draw() -> void:
        var r := minf(size.x, size.y) / 2.0
        draw_circle(size / 2.0, r, Color(col.r, col.g, col.b, col.a + (0.3 if is_down else 0.0)))
        draw_arc(size / 2.0, r - 2, 0, TAU, 40, Color(1, 1, 1, 0.5), 3.0)
        if icon != null:
            var s := size.x * 0.46
            draw_texture_rect(icon, Rect2(size.x / 2.0 - s / 2.0, size.y * 0.12, s, s), false, Color(1, 1, 1, 0.95))
            var f2 := maxi(13, int(fs * 0.62))
            draw_string(ThemeDB.fallback_font, Vector2(0, size.y * 0.84), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, f2)
        else:
            draw_string(ThemeDB.fallback_font, Vector2(0, size.y / 2.0 + fs * 0.35), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs)

class Stick extends Control:
    var idx := -1
    var knob := Vector2.ZERO
    var radius := 110.0
    func _ready() -> void:
        mouse_filter = Control.MOUSE_FILTER_STOP
    func _gui_input(e: InputEvent) -> void:
        if e is InputEventScreenTouch:
            if e.pressed:
                idx = e.index
                _upd(e.position)
            elif e.index == idx:
                idx = -1
                knob = Vector2.ZERO
                TC.move = Vector2.ZERO
                queue_redraw()
        elif e is InputEventScreenDrag and e.index == idx:
            _upd(e.position)
    func _upd(p: Vector2) -> void:
        knob = (p - size / 2.0).limit_length(radius)
        TC.move = Vector2(knob.x, -knob.y) / radius
        queue_redraw()
    func _draw() -> void:
        draw_circle(size / 2.0, size.x / 2.0, Color(1, 1, 1, 0.12))
        draw_arc(size / 2.0, size.x / 2.0 - 2, 0, TAU, 48, Color(1, 1, 1, 0.45), 3.0)
        draw_circle(size / 2.0 + knob, 52.0, Color(1, 1, 1, 0.5))

class LookPad extends Control:
    func _ready() -> void:
        mouse_filter = Control.MOUSE_FILTER_STOP
    func _gui_input(e: InputEvent) -> void:
        if e is InputEventScreenDrag: TC.look += e.relative

var pl
var M
var sc := 1.0
var score_t: Label
var info_t: Label
var money_t: Label
var ammo_t: Label
var weapon_t: Label
var hp_t: Label
var enemies_t: Label
var msg_t: Label
var hit_t: Label
var practice_t: Label
var hp_fill: ColorRect
var arm_fill: ColorRect
var flash: ColorRect
var scope: Control
var pause_panel: Control
var end_panel: Control
var end_title: Label
var end_stats: Label
var fire2: Control
var feed_l: Array = []
var feed_exp: Array = []
var msg_until := 0.0
var hit_until := 0.0
var flash_a := 0.0
var mini_cam: Camera3D
var mini_vp: SubViewport
var paused := false
var map_frame: ColorRect
var map_big := false

func _now() -> float:
    return Time.get_ticks_msec() / 1000.0

func _btn(txt: String, key: String, anchor: Vector2, x: float, y: float, size: float, col: Color, fs: int) -> TouchBtn:
    var b := TouchBtn.new()
    b.key = key
    b.text = txt
    b.col = col
    b.fs = fs
    if KEY_ICONS.has(key): b.icon = ICONS.get_icon(KEY_ICONS[key])
    add_child(b)
    U.place(b, anchor, Vector2(x, y) * sc, Vector2(size, size) * sc)
    return b

func build(p, m) -> void:
    pl = p
    M = m
    layer = 5
    process_mode = Node.PROCESS_MODE_ALWAYS
    sc = [0.85, 1.0, 1.2][clampi(int(Save.D.layout), 0, 2)]
    var look := LookPad.new()
    add_child(look)
    U.fill(look)
    var st := Stick.new()
    st.radius = 110.0 * sc
    add_child(st)
    U.place(st, Vector2(0, 1), Vector2(110, 110) * sc, Vector2(290, 290) * sc)
    var br := Vector2(1, 1)
    _btn("FIRE", "fire", br, 70, 80, 220, Color(0.9, 0.25, 0.15, 0.5), 34)
    fire2 = _btn("FIRE", "fire2", Vector2(0, 1), 90, 470, 150, Color(0.9, 0.25, 0.15, 0.45), 26)
    fire2.visible = bool(Save.D.left_fire)
    _btn("AIM", "aim", br, 320, 250, 130, Color(0.2, 0.5, 0.9, 0.5), 28)
    _btn("JUMP", "jump", br, 330, 70, 120, Color(0.5, 0.5, 0.5, 0.5), 24)
    _btn("RELOAD", "reload", br, 70, 330, 120, Color(0.4, 0.6, 0.3, 0.5), 20)
    _btn("CROUCH", "crouch", br, 210, 340, 110, Color(0.5, 0.5, 0.5, 0.5), 18)
    _btn("SWAP", "switch", br, 470, 150, 100, Color(0.5, 0.4, 0.2, 0.5), 22)
    _btn("NADE", "grenade", br, 470, 270, 100, Color(0.35, 0.5, 0.35, 0.5), 22)
    var ch := U.lbl(self, "+", 64, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
    U.place(ch, Vector2(0.5, 0.5), Vector2.ZERO, Vector2(100, 100))
    hit_t = U.lbl(self, "X", 44, Color(1, 1, 1, 0), HORIZONTAL_ALIGNMENT_CENTER)
    U.place(hit_t, Vector2(0.5, 0.5), Vector2.ZERO, Vector2(100, 100))
    flash = U.rect(self, Color(0.8, 0, 0, 0))
    U.fill(flash)
    scope = Control.new()
    scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(scope)
    U.fill(scope)
    var sl := U.rect(scope, Color(0, 0, 0, 0.92))
    sl.anchor_right = 0.27
    sl.anchor_bottom = 1.0
    var sr := U.rect(scope, Color(0, 0, 0, 0.92))
    sr.anchor_left = 0.73
    sr.anchor_right = 1.0
    sr.anchor_bottom = 1.0
    var h1 := U.rect(scope, Color(0, 0, 0, 0.9))
    h1.anchor_left = 0.27
    h1.anchor_right = 0.73
    h1.anchor_top = 0.499
    h1.anchor_bottom = 0.501
    var v1 := U.rect(scope, Color(0, 0, 0, 0.9))
    v1.anchor_left = 0.499
    v1.anchor_right = 0.501
    v1.anchor_bottom = 1.0
    scope.visible = false
    # top
    score_t = U.lbl(self, "", 48, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
    U.place(score_t, Vector2(0.5, 0), Vector2(0, 8), Vector2(600, 60))
    info_t = U.lbl(self, "", 28, Color(1, 0.62, 0.12), HORIZONTAL_ALIGNMENT_CENTER)
    U.place(info_t, Vector2(0.5, 0), Vector2(0, 68), Vector2(600, 40))
    money_t = U.lbl(self, "", 48, Color(0.3, 0.8, 0.3), HORIZONTAL_ALIGNMENT_RIGHT)
    U.place(money_t, Vector2(1, 0), Vector2(90, 12), Vector2(420, 60))
    var ci := U.icon_rect(self, "coin", Color(0.4, 0.85, 0.4))
    U.place(ci, Vector2(1, 0), Vector2(32, 18), Vector2(48, 48))
    for i in 4:
        var f := U.lbl(self, "", 24, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
        U.place(f, Vector2(1, 0), Vector2(30, 190 + i * 34), Vector2(600, 34))
        feed_l.append(f)
        feed_exp.append(0.0)
    var tr := Vector2(1, 0)
    var pb := U.btn(self, "", toggle_pause, 30, Color(0, 0, 0, 0.6), HORIZONTAL_ALIGNMENT_CENTER, "pause")
    U.place(pb, tr, Vector2(30, 80) * sc, Vector2(80, 80) * sc)
    var cb := U.btn(self, "", func(): TC.down("cam"), 30, Color(0, 0, 0, 0.6), HORIZONTAL_ALIGNMENT_CENTER, "camera")
    U.place(cb, tr, Vector2(120, 80) * sc, Vector2(80, 80) * sc)
    if M.mode != "CS":
        var sb := U.btn(self, "", func(): M.shop.open(false), 30, Color(0.5, 0.35, 0.1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, "cart")
        U.place(sb, tr, Vector2(210, 80) * sc, Vector2(90, 80) * sc)
    # minimap
    mini_vp = SubViewport.new()
    mini_vp.size = Vector2i(512, 512)
    mini_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
    add_child(mini_vp)
    mini_cam = Camera3D.new()
    mini_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
    mini_cam.size = minf(M.map.half * 1.4, 60.0)
    mini_cam.far = 120.0
    mini_vp.add_child(mini_cam)
    var frame := U.rect(self, Color(1, 1, 1, 0.6))
    map_frame = frame
    frame.mouse_filter = Control.MOUSE_FILTER_STOP
    frame.gui_input.connect(_on_map_input)
    U.place(frame, Vector2(0, 0), Vector2(20, 20) * sc, Vector2(250, 250) * sc)
    var tex := TextureRect.new()
    tex.texture = mini_vp.get_texture()
    tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
    frame.add_child(tex)
    tex.set_anchors_preset(Control.PRESET_FULL_RECT)
    tex.offset_left = 4
    tex.offset_top = 4
    tex.offset_right = -4
    tex.offset_bottom = -4
    var pi := MeshInstance3D.new()
    var cm := CylinderMesh.new()
    cm.top_radius = 1.8
    cm.bottom_radius = 1.8
    cm.height = 0.05
    pi.mesh = cm
    pi.material_override = U.mat(Color(0.3, 1, 0.3), true)
    pi.layers = 2
    pi.position = Vector3(0, 40, 0)
    pl.add_child(pi)
    enemies_t = U.lbl(self, "", 28)
    U.place(enemies_t, Vector2(0, 0), Vector2(24, 276) * sc, Vector2(300, 40))
    # bottom bars
    var hpbg := U.rect(self, Color(0, 0, 0, 0.6))
    U.place(hpbg, Vector2(0.5, 1), Vector2(-330, 34), Vector2(380, 28))
    hp_fill = U.rect(hpbg, Color(0.3, 0.75, 0.3))
    U.fill(hp_fill)
    var armbg := U.rect(self, Color(0, 0, 0, 0.6))
    U.place(armbg, Vector2(0.5, 1), Vector2(-330, 68), Vector2(380, 14))
    arm_fill = U.rect(armbg, Color(0.3, 0.6, 1))
    U.fill(arm_fill)
    var si := U.icon_rect(self, "shield", Color(0.4, 0.65, 1.0))
    U.place(si, Vector2(0.5, 1), Vector2(-556, 56), Vector2(40, 40))
    var hi := U.icon_rect(self, "heart", Color(0.4, 0.85, 0.4))
    U.place(hi, Vector2(0.5, 1), Vector2(-556, 22), Vector2(40, 40))
    var ai := U.icon_rect(self, "ammo", Color(1, 0.8, 0.4))
    U.place(ai, Vector2(0.5, 1), Vector2(-90, 46), Vector2(56, 56))
    hp_t = U.lbl(self, "", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
    U.place(hp_t, Vector2(0.5, 1), Vector2(-330, 34), Vector2(380, 28))
    ammo_t = U.lbl(self, "", 56, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
    U.place(ammo_t, Vector2(0.5, 1), Vector2(110, 40), Vector2(320, 70))
    weapon_t = U.lbl(self, "", 26, Color(1, 0.62, 0.12), HORIZONTAL_ALIGNMENT_CENTER)
    U.place(weapon_t, Vector2(0.5, 1), Vector2(110, 108), Vector2(420, 36))
    msg_t = U.lbl(self, "", 64, Color(1, 0.62, 0.12), HORIZONTAL_ALIGNMENT_CENTER)
    U.place(msg_t, Vector2(0.5, 0.25), Vector2(0, 0), Vector2(1400, 120))
    practice_t = U.lbl(self, "", 26)
    U.place(practice_t, Vector2(0, 0.5), Vector2(20, 0), Vector2(300, 130))
    _build_pause()
    _build_end()
    pl.hit_confirm.connect(func(head, kill):
        hit_t.add_theme_color_override("font_color", Color(0.8, 0.2, 0.15) if kill else (Color(1, 0.62, 0.12) if head else Color.WHITE))
        hit_t.modulate.a = 1.0
        hit_until = _now() + 0.18)
    pl.damaged.connect(func(a, _from):
        flash_a = clampf(0.25 + a / 60.0, 0.0, 1.0)
        Sfx.play("hit", null, 0.5, 0.7))

func _build_pause() -> void:
    pause_panel = Control.new()
    add_child(pause_panel)
    U.fill(pause_panel)
    var bg := U.rect(pause_panel, Color(0, 0, 0, 0.75))
    U.fill(bg)
    var t := U.lbl(pause_panel, "PAUSED", 80, Color(1, 0.62, 0.12), HORIZONTAL_ALIGNMENT_CENTER)
    U.place(t, Vector2(0.5, 0.5), Vector2(0, -260), Vector2(800, 120))
    var b1 := U.btn(pause_panel, "RESUME", toggle_pause, 40, Color(0.32, 0.4, 0.2), HORIZONTAL_ALIGNMENT_CENTER, "play")
    U.place(b1, Vector2(0.5, 0.5), Vector2(0, -110), Vector2(520, 110))
    var b2 := U.btn(pause_panel, "SWITCH CAMERA", _switch_cam, 34, Color(0.15, 0.2, 0.13, 0.95), HORIZONTAL_ALIGNMENT_CENTER, "camera")
    U.place(b2, Vector2(0.5, 0.5), Vector2(0, 20), Vector2(520, 110))
    var b3 := U.btn(pause_panel, "EXIT TO MENU", _exit_menu, 34, Color(0.7, 0.2, 0.15), HORIZONTAL_ALIGNMENT_CENTER, "exit")
    U.place(b3, Vector2(0.5, 0.5), Vector2(0, 150), Vector2(520, 110))
    pause_panel.visible = false

func _build_end() -> void:
    end_panel = Control.new()
    add_child(end_panel)
    U.fill(end_panel)
    var bg := U.rect(end_panel, Color(0, 0, 0, 0.8))
    U.fill(bg)
    end_title = U.lbl(end_panel, "", 110, Color(1, 0.62, 0.12), HORIZONTAL_ALIGNMENT_CENTER)
    U.place(end_title, Vector2(0.5, 0.5), Vector2(0, -250), Vector2(1000, 160))
    end_stats = U.lbl(end_panel, "", 36, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
    U.place(end_stats, Vector2(0.5, 0.5), Vector2(0, -60), Vector2(1000, 200))
    var a := U.btn(end_panel, "PLAY AGAIN", _play_again, 36, Color(0.32, 0.4, 0.2), HORIZONTAL_ALIGNMENT_CENTER, "play")
    U.place(a, Vector2(0.5, 0.5), Vector2(-260, 150), Vector2(480, 110))
    var b := U.btn(end_panel, "MENU", _goto_menu, 36, Color(0.15, 0.2, 0.13, 0.95), HORIZONTAL_ALIGNMENT_CENTER, "exit")
    U.place(b, Vector2(0.5, 0.5), Vector2(260, 150), Vector2(480, 110))
    end_panel.visible = false

func _on_map_input(e: InputEvent) -> void:
    if e is InputEventScreenTouch and e.pressed:
        map_big = not map_big
        if map_big:
            U.place(map_frame, Vector2(0.5, 0.5), Vector2.ZERO, Vector2(820, 820))
            mini_cam.size = float(M.map.half) * 2.2
        else:
            U.place(map_frame, Vector2(0, 0), Vector2(20, 20) * sc, Vector2(250, 250) * sc)
            mini_cam.size = minf(float(M.map.half) * 1.4, 60.0)
        Sfx.play("ui")

func _switch_cam() -> void:
    TC.down("cam")
    toggle_pause()

func _exit_menu() -> void:
    M.leave_match()
    get_tree().paused = false
    TC.reset()
    get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _play_again() -> void:
    TC.reset()
    get_tree().change_scene_to_file("res://scenes/game.tscn")

func _goto_menu() -> void:
    TC.reset()
    get_tree().change_scene_to_file("res://scenes/menu.tscn")

func toggle_pause() -> void:
    if M.match_over: return
    paused = not paused
    pause_panel.visible = paused
    get_tree().paused = paused
    pl.paused = paused
    TC.reset()

func show_end(won: bool, stats: String) -> void:
    end_panel.visible = true
    end_title.text = "VICTORY" if won else "DEFEAT"
    end_title.add_theme_color_override("font_color", Color(0.3, 0.8, 0.3) if won else Color(0.8, 0.2, 0.15))
    end_stats.text = stats

func message(s: String, secs: float) -> void:
    msg_t.text = s
    msg_until = _now() + secs

func feed(s: String) -> void:
    for i in range(feed_l.size() - 1, 0, -1):
        feed_l[i].text = feed_l[i - 1].text
        feed_exp[i] = feed_exp[i - 1]
    feed_l[0].text = s
    feed_exp[0] = _now() + 5.0

func _fmt(t: float) -> String:
    var s := maxi(0, ceili(t))
    return "%d:%02d" % [s / 60, s % 60]

func _process(delta: float) -> void:
    if pl == null: return
    var w = pl.current()
    hp_fill.anchor_right = clampf(pl.hp / pl.max_hp, 0.0, 1.0)
    arm_fill.anchor_right = clampf(pl.armor / 100.0, 0.0, 1.0)
    hp_t.text = "HP %d%s" % [ceili(pl.hp), ("   ARMOR %d" % ceili(pl.armor)) if pl.armor > 0 else ""]
    ammo_t.text = "" if w == null else ("RELOADING" if pl.reloading else "%d / %d" % [w.mag, w.reserve])
    weapon_t.text = "" if w == null else "%s    GRENADES %d" % [w.def.name, pl.grenades]
    money_t.text = "$ UNLIMITED" if M.unlimited else "$%d" % M.money
    enemies_t.text = "ENEMIES  %d" % M.alive(1)
    if M.mode == "CS":
        score_t.text = "YOU %d  :  %d ENEMY" % [M.score[0], M.score[1]]
        info_t.text = "ROUND %d    %s%s" % [M.round_no, _fmt(M.timer), "    BUY PHASE" if M.state == "buy" else ""]
    elif M.mode == "BOTS":
        score_t.text = "YOU %d  :  %d ENEMY" % [M.score[0], M.score[1]]
        info_t.text = "FIRST TO %d KILLS" % int(M.cfg.bot_kills_to_win)
    else:
        score_t.text = "PRACTICE"
        info_t.text = "KILLS %d" % M.kills
        practice_t.text = "Shots %d\nHits %d\nAccuracy %d%%" % [pl.shots, pl.hits, int(100.0 * pl.hits / pl.shots) if pl.shots > 0 else 0]
    if _now() > msg_until: msg_t.text = ""
    hit_t.modulate.a = 1.0 if _now() < hit_until else 0.0
    flash_a = move_toward(flash_a, 0.35 if pl.dead else 0.0, delta * 1.5)
    flash.color.a = flash_a
    scope.visible = pl.scoped()
    for i in feed_l.size():
        if feed_l[i].text != "" and _now() > feed_exp[i]: feed_l[i].text = ""
    mini_cam.global_position = pl.global_position + Vector3(0, 60, 0)
    mini_cam.global_rotation = Vector3(-PI / 2.0, PI if map_big else pl.rotation.y, 0)
    if Engine.get_process_frames() % 3 == 0: mini_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
