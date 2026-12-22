extends Node
# Builds the whole match at runtime: map, lighting, player, bots, HUD, shop.
const PLAYER = preload("res://scripts/player.gd")
const MAP = preload("res://scripts/map.gd")

var dbg: Label

func _step(t: String) -> void:
    if dbg: dbg.text += t + "\n"

func _ready() -> void:
    var cl := CanvasLayer.new()
    cl.layer = 100
    add_child(cl)
    dbg = Label.new()
    dbg.add_theme_font_size_override("font_size", 20)
    dbg.position = Vector2(300, 20)
    cl.add_child(dbg)
    dbg.visible = false
    var has_err := false
    get_tree().paused = false
    TC.reset()
    Sfx.play_music()
    var practice: bool = DB.mode == "PRACTICE"
    var map := MAP.build(self, DB.map_index, practice)
    # let the navigation map sync before anyone queries it
    _step("map ok")
    await get_tree().physics_frame
    await get_tree().physics_frame
    MAP.finalize(map)
    _step("nav ok")
    var env := Environment.new()
    var skyc: Color = map.sky
    var top: Color = skyc.lerp(Color(0.2, 0.4, 0.85), 0.55)
    if DB.map_index == 1: top = Color(0.1, 0.12, 0.17)
    var psm := ProceduralSkyMaterial.new()
    psm.sky_top_color = top
    psm.sky_horizon_color = skyc
    psm.ground_horizon_color = skyc
    psm.ground_bottom_color = skyc.darkened(0.5)
    var sky := Sky.new()
    sky.sky_material = psm
    env.background_mode = Environment.BG_SKY
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = (skyc * float(map.ambient) + Color(0.28, 0.28, 0.28))
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure = 1.2
    env.adjustment_enabled = true
    env.adjustment_saturation = 1.2
    env.adjustment_contrast = 1.08
    env.fog_enabled = true
    env.fog_light_color = skyc
    env.fog_density = 0.004
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)
    var sun := DirectionalLight3D.new()
    sun.light_color = map.sun
    sun.light_energy = float(map.sun_energy)
    sun.shadow_enabled = int(Save.D.quality) > 0
    sun.directional_shadow_max_distance = [0.0, 25.0, 45.0, 70.0][clampi(int(Save.D.quality), 0, 3)]
    sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(-30), 0)
    add_child(sun)
    var player = PLAYER.new()
    add_child(player)
    player.setup()
    _step("player ok")
    var bad := false
    var classes := {}
    for n in ["game_match", "hud", "shop", "bot", "dummy"]:
        var sc = load("res://scripts/%s.gd" % n)
        if sc == null or not sc.can_instantiate():
            _step("SCRIPT ERROR in %s.gd" % n)
            dbg.visible = true
            bad = true
        classes[n] = sc
    if bad: return
    _step("scripts load ok")
    var mm = classes.game_match.new()
    _step("match new " + str(mm != null))
    add_child(mm)
    var hud = classes.hud.new()
    _step("hud new " + str(hud != null))
    add_child(hud)
    var shop = classes.shop.new()
    _step("shop new " + str(shop != null))
    add_child(shop)
    _step("match created")
    shop.build(mm)
    _step("shop ok")
    mm.player = player
    mm.cfg = DB.eco
    mm.mode = DB.mode
    mm.map = map
    hud.build(player, mm)
    _step("hud ok")
    if DB.selftest:
        DB.eco.buy_time = 1.0
    mm.init(player, map, hud, shop, self)
    if DB.selftest:
        TC.held["fire"] = true
        TC.move = Vector2(0, 1)
    _step("match started")
    if has_err: return
    await get_tree().create_timer(3.0).timeout
    cl.queue_free()
