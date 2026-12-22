extends CanvasLayer
# CS-Rank style weapon shop, shown before every round (CS mode) or on demand (Bot Match / Practice).
const U = preload("res://scripts/util.gd")

var M
var sel: Dictionary
var is_open := false
var money_t: Label
var timer_t: Label
var warn: Label
var stats: Label
var warn_until := 0.0
var buy_btns: Array = []
var armor_b: Button
var gren_b: Button
var ammo_b: Button
var ready_b: Button
var vp: SubViewport
var holder: Node3D
var cur_model: Node3D

func build(m) -> void:
    M = m
    layer = 20
    sel = DB.weapon("m4a1")
    var bg := U.rect(self, Color(0, 0, 0, 0.85))
    bg.mouse_filter = Control.MOUSE_FILTER_STOP
    U.fill(bg)
    var title := U.lbl(self, "WEAPON SHOP", 56, Color(1, 0.62, 0.12))
    U.place(title, Vector2(0, 0), Vector2(140, 20), Vector2(700, 90))
    var tic := U.icon_rect(self, "cart", Color(1, 0.62, 0.12))
    U.place(tic, Vector2(0, 0), Vector2(60, 28), Vector2(70, 70))
    money_t = U.lbl(self, "", 52, Color(0.3, 0.8, 0.3), HORIZONTAL_ALIGNMENT_RIGHT)
    U.place(money_t, Vector2(1, 0), Vector2(60, 20), Vector2(700, 90))
    timer_t = U.lbl(self, "", 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
    U.place(timer_t, Vector2(0.5, 0), Vector2(0, 30), Vector2(500, 60))
    for i in DB.WEAPONS.size():
        var d: Dictionary = DB.WEAPONS[i]
        var y := 130 + i * 98
        var lb := U.btn(self, "%s   $%d" % [d.name, DB.price(d)], func(): _select(d), 28, Color(0.15, 0.2, 0.13, 0.95), HORIZONTAL_ALIGNMENT_LEFT, "gun")
        U.place(lb, Vector2(0, 0), Vector2(60, y), Vector2(520, 86))
        var bb := U.btn(self, "BUY", func(): _on_buy(d), 26, Color(0.6, 0.38, 0.07))
        U.place(bb, Vector2(0, 0), Vector2(590, y), Vector2(220, 86))
        buy_btns.append(bb)
    # 3D preview in its own world
    vp = SubViewport.new()
    vp.size = Vector2i(768, 480)
    vp.own_world_3d = true
    vp.transparent_bg = false
    vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
    add_child(vp)
    var cam := Camera3D.new()
    cam.fov = 30.0
    cam.position = Vector3(0, 0, 2.4)
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.07, 0.09, 0.07)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.7, 0.7, 0.7)
    cam.environment = env
    vp.add_child(cam)
    var dl := DirectionalLight3D.new()
    dl.rotation = Vector3(-0.6, 0.5, 0)
    vp.add_child(dl)
    holder = Node3D.new()
    vp.add_child(holder)
    var tex := TextureRect.new()
    tex.texture = vp.get_texture()
    tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    add_child(tex)
    U.place(tex, Vector2(1, 0), Vector2(60, 120), Vector2(900, 560))
    stats = U.lbl(self, "", 28)
    U.place(stats, Vector2(1, 0), Vector2(60, 700), Vector2(900, 150))
    armor_b = U.btn(self, "", func(): _try(M.buy_armor()), 22, Color(0.15, 0.2, 0.13, 0.95), HORIZONTAL_ALIGNMENT_CENTER, "shield")
    U.place(armor_b, Vector2(1, 1), Vector2(560, 120), Vector2(200, 100))
    gren_b = U.btn(self, "", func(): _try(M.buy_grenade()), 22, Color(0.15, 0.2, 0.13, 0.95), HORIZONTAL_ALIGNMENT_CENTER, "grenade")
    U.place(gren_b, Vector2(1, 1), Vector2(340, 120), Vector2(200, 100))
    ammo_b = U.btn(self, "", func(): _try(M.buy_ammo()), 22, Color(0.15, 0.2, 0.13, 0.95), HORIZONTAL_ALIGNMENT_CENTER, "ammo")
    U.place(ammo_b, Vector2(1, 1), Vector2(120, 120), Vector2(200, 100))
    ready_b = U.btn(self, "READY", func(): M.ready_pressed(), 36, Color(0.32, 0.4, 0.2), HORIZONTAL_ALIGNMENT_CENTER, "check")
    U.place(ready_b, Vector2(1, 1), Vector2(60, 20), Vector2(420, 90))
    warn = U.lbl(self, "", 40, Color(0.8, 0.2, 0.15))
    U.place(warn, Vector2(0, 1), Vector2(60, 30), Vector2(900, 80))
    process_mode = Node.PROCESS_MODE_ALWAYS
    visible = false

func _select(d: Dictionary) -> void:
    sel = d
    _show()

func _show() -> void:
    if cur_model: cur_model.queue_free()
    cur_model = U.model("wpn_" + str(sel.id), 1.5, true, Save.flipped(sel), str(Save.D.weapon_skin))
    holder.add_child(cur_model)
    stats.text = DB.stats(sel)
    _refresh()

func _try(ok: bool) -> void:
    if not ok: _warn("NOT ENOUGH MONEY / ALREADY FULL")
    _refresh()

func _warn(s: String) -> void:
    warn.text = s
    warn_until = Time.get_ticks_msec() / 1000.0 + 2.0
    Sfx.play("empty")

func _on_buy(d: Dictionary) -> void:
    if M.player.has_weapon(d.id):
        M.player.select(d.id)
    elif not M.buy(d):
        _warn("NOT ENOUGH MONEY")
    sel = d
    _show()

func _refresh() -> void:
    var cur = M.player.current()
    for i in DB.WEAPONS.size():
        var d: Dictionary = DB.WEAPONS[i]
        var has: bool = M.player.has_weapon(d.id)
        var eq: bool = cur != null and cur.def.id == d.id
        buy_btns[i].text = "EQUIPPED" if eq else ("EQUIP" if has else "BUY")
        U.set_btn_color(buy_btns[i], Color(0.32, 0.4, 0.2) if eq else (Color(0.6, 0.38, 0.07) if (has or M.can_afford(DB.price(d))) else Color(0.3, 0.15, 0.15)))
    armor_b.text = "ARMOR\n$%d%s" % [int(M.cfg.armor_price), " (FULL)" if M.player.armor >= 100.0 else ""]
    gren_b.text = "GRENADE x%d\n$%d" % [M.player.grenades, int(M.cfg.grenade_price)]
    ammo_b.text = "AMMO\n$%d" % int(M.cfg.ammo_price)

func open(buy_phase: bool) -> void:
    is_open = true
    visible = true
    vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    TC.reset()
    M.player.frozen = true
    var cur = M.player.current()
    if cur != null: sel = cur.def
    _show()
    ready_b.text = "READY" if buy_phase else "CLOSE"

func close() -> void:
    if not is_open: return
    is_open = false
    visible = false
    vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
    if M.state != "buy" and not M.match_over: M.player.frozen = false

func _process(delta: float) -> void:
    if not is_open: return
    holder.rotate_y(delta * 0.7)
    money_t.text = "$ UNLIMITED" if M.unlimited else "$%d" % M.money
    timer_t.text = "BUY TIME  %d" % ceili(M.timer) if (M.mode == "CS" and M.state == "buy") else ""
    if warn.text != "" and Time.get_ticks_msec() / 1000.0 > warn_until: warn.text = ""
