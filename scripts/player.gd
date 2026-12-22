extends "res://scripts/unit.gd"
const U = preload("res://scripts/util.gd")
const SH = preload("res://scripts/shoot.gd")

signal hit_confirm(head, kill)

var weapons: Array = []     # each: {"def": Dictionary, "mag": int, "reserve": int}
var cur := 0
var grenades := 0
var fps := true
var frozen := false
var paused := false
var cam: Camera3D
var pivot: Node3D
var body: Node3D
var weapon_node: Node3D
var hold_fps: Node3D
var hold_tps: Node3D
var yaw := 0.0
var pitch := 0.0
var recoil := 0.0
var kick := 0.0
var next_fire := 0.0
var reload_end := 0.0
var reloading := false
var aiming := false
var crouch := false
var shots := 0
var hits := 0
var step_t := 0.0
var spec := 0.0
var fov := 70.0
var shape: CollisionShape3D

func now() -> float:
    return Time.get_ticks_msec() / 1000.0

func setup() -> void:
    name = "Player"
    is_player = true
    team = 0
    label = "You"
    add_to_group("unit")
    shape = CollisionShape3D.new()
    var cs := CapsuleShape3D.new()
    cs.radius = 0.3
    cs.height = 1.8
    shape.shape = cs
    shape.position = Vector3(0, 0.9, 0)
    add_child(shape)
    pivot = Node3D.new()
    pivot.position = Vector3(0, 1.6, 0)
    add_child(pivot)
    cam = Camera3D.new()
    cam.near = 0.05
    cam.far = 140.0
    cam.fov = 70.0
    cam.cull_mask = 0xFFFFF & ~2          # layer 2 = minimap icons
    pivot.add_child(cam)
    cam.make_current()
    body = U.model("char_" + str(Save.D.character), 1.8, false, false, str(Save.D.char_skin))
    add_child(body)
    hold_fps = Node3D.new()
    hold_fps.position = Vector3(0.22, -0.2, -0.5)
    cam.add_child(hold_fps)
    hold_tps = Node3D.new()
    hold_tps.position = Vector3(0.25, 1.1, -0.3)
    body.add_child(hold_tps)
    fps = bool(Save.D.first_person)
    apply_camera_mode()

func give(def: Dictionary) -> void:
    var idx := -1
    for i in weapons.size():
        if weapons[i].def.slot == def.slot: idx = i
    var ws := {"def": def, "mag": int(def.mag), "reserve": int(def.reserve)}
    if idx >= 0:
        weapons[idx] = ws
        cur = idx
    else:
        weapons.append(ws)
        cur = weapons.size() - 1

func has_weapon(id: String) -> bool:
    for w in weapons:
        if w.def.id == id: return true
    return false

func select(id: String) -> void:
    for i in weapons.size():
        if weapons[i].def.id == id: cur = i
    refresh_weapon()

func current():
    return weapons[cur] if weapons.size() > 0 else null

func refill_reserve() -> void:
    for w in weapons: w.reserve = int(w.def.reserve)

func apply_camera_mode() -> void:
    body.visible = (not fps) or dead
    refresh_weapon()

func refresh_weapon() -> void:
    if weapon_node:
        weapon_node.queue_free()
        weapon_node = null
    var w = current()
    if w == null: return
    weapon_node = U.model("wpn_" + str(w.def.id), float(w.def.length), true, Save.flipped(w.def), str(Save.D.weapon_skin))
    (hold_fps if fps else hold_tps).add_child(weapon_node)
    var anim = body.get_meta("anim", null)
    if anim != null:
        var ln := float(w.def.length)
        var c: Vector3 = hold_tps.position
        anim.set_grips(c + Vector3(0, -0.05, 0.12 * ln), c + Vector3(0, -0.02, -0.22 * ln))

func respawn(xf: Transform3D) -> void:
    global_transform = xf
    velocity = Vector3.ZERO
    yaw = rotation.y
    pitch = 0.0
    recoil = 0.0
    revive()
    reloading = false
    aiming = false
    set_crouch(false)
    body.rotation = Vector3.ZERO
    body.position = Vector3.ZERO
    spec = 0.0
    for w in weapons: w.mag = int(w.def.mag)
    apply_camera_mode()

func on_death() -> void:
    body.rotation.x = -PI / 2.0
    body.position = Vector3(0, 0.2, 0)
    body.visible = true
    if weapon_node: weapon_node.visible = false
    aiming = false
    cam.fov = 70.0

func set_crouch(c: bool) -> void:
    crouch = c
    (shape.shape as CapsuleShape3D).height = 1.2 if c else 1.8
    shape.position.y = 0.6 if c else 0.9
    pivot.position.y = 1.15 if c else 1.6

func start_reload() -> void:
    var w = current()
    if w == null or reloading or w.mag >= w.def.mag or w.reserve <= 0: return
    reloading = true
    reload_end = now() + float(w.def.reload)
    Sfx.play("reload", global_position)

func throw_grenade() -> void:
    if grenades <= 0: return
    grenades -= 1
    var g := RigidBody3D.new()
    g.set_script(load("res://scripts/grenade.gd"))
    var cs := CollisionShape3D.new()
    var sp := SphereShape3D.new()
    sp.radius = 0.1
    cs.shape = sp
    g.add_child(cs)
    var mi := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.1
    sm.height = 0.2
    mi.mesh = sm
    mi.material_override = U.mat(Color(0.15, 0.3, 0.15))
    g.add_child(mi)
    g.owner_unit = self
    get_tree().current_scene.add_child(g)
    var fwd := -cam.global_transform.basis.z
    g.global_position = cam.global_position + fwd * 0.6
    g.linear_velocity = fwd * 13.0 + Vector3.UP * 3.5
    Sfx.play("ui")

func scoped() -> bool:
    var w = current()
    return fps and aiming and w != null and float(w.def.zoom) > 0.0 and not dead

func _physics_process(delta: float) -> void:
    if paused: return
    if dead:
        spectate(delta)
        return
    if frozen:
        TC.look = Vector2.ZERO
        velocity = Vector3(0, velocity.y - 20.0 * delta, 0)
        move_and_slide()
        return
    var w = current()
    # look
    var sens: float = float(Save.D.sens) * float(Save.D.cam_sens) * (float(Save.D.aim_sens) if aiming else 1.0)
    if aiming and w != null and float(w.def.zoom) > 0.0: sens /= float(w.def.zoom)
    yaw -= TC.look.x * 0.12 * sens * 0.0175
    pitch = clampf(pitch - TC.look.y * 0.12 * sens * 0.0175, -1.4, 1.4)
    recoil = move_toward(recoil, 0.0, delta * 0.12)
    rotation.y = yaw
    pivot.rotation.x = pitch + recoil
    # move
    var mv := TC.move
    mv += Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_down", "ui_up"))
    mv = mv.limit_length(1.0)
    if TC.take("crouch"): set_crouch(not crouch)
    var speed := (2.6 if crouch else 5.4) * (0.65 if aiming else 1.0)
    var dir := transform.basis.x * mv.x + (-transform.basis.z) * mv.y
    velocity.x = dir.x * speed
    velocity.z = dir.z * speed
    if is_on_floor():
        velocity.y = -1.0
        if TC.take("jump") and not crouch: velocity.y = 6.5
    else:
        velocity.y -= 20.0 * delta
    move_and_slide()
    var moving := mv.length_squared() > 0.05 and is_on_floor()
    if moving:
        step_t -= delta * speed * 0.55
        if step_t <= 0.0:
            step_t = 1.0
            Sfx.play("step", global_position, 0.3 if crouch else 0.7, randf_range(0.9, 1.1))
    animate_body(moving, delta)
    # buttons
    if TC.take("aim"): aiming = not aiming
    if TC.take("cam"):
        fps = not fps
        Save.D.first_person = fps
        apply_camera_mode()
    if TC.take("switch") and weapons.size() > 1:
        cur = (cur + 1) % weapons.size()
        reloading = false
        aiming = false
        next_fire = now() + 0.35
        refresh_weapon()
    if TC.take("grenade"): throw_grenade()
    # weapon
    w = current()
    if w != null:
        if reloading and now() >= reload_end:
            var take := mini(int(w.def.mag) - int(w.mag), int(w.reserve))
            w.mag += take
            w.reserve -= take
            reloading = false
        if TC.take("reload"): start_reload()
        var held := TC.is_held("fire") or TC.is_held("fire2")
        var down := TC.take("fire")
        down = TC.take("fire2") or down
        if (held if w.def.auto else down) and not reloading and now() >= next_fire:
            if w.mag > 0: shoot(w, moving)
            else:
                Sfx.play("empty")
                next_fire = now() + 0.3
                start_reload()
        if w.mag == 0 and not reloading and w.reserve > 0: start_reload()
    # view
    var tf := 70.0
    if aiming: tf = 70.0 / float(w.def.zoom) if (w != null and float(w.def.zoom) > 0.0) else 52.0
    fov = lerpf(fov, tf, minf(1.0, delta * 12.0))
    cam.fov = fov
    kick = move_toward(kick, 0.0, delta * 9.0)
    animate_weapon(moving, delta, w)
    update_camera()
    TC.end_frame()
    if not fps:
        var anim = body.get_meta("anim", null)
        if anim != null: anim.update(delta, 1.0 if moving else 0.0)

func animate_body(moving: bool, delta: float) -> void:
    var t := Time.get_ticks_msec() * 0.001 * (7.0 if crouch else 11.0)
    var k := minf(1.0, delta * 12.0)
    var sway := sin(t) * 0.09 if moving else 0.0
    var lean := -0.14 if moving else 0.0
    body.rotation.z = lerpf(body.rotation.z, sway, k)
    body.rotation.x = lerpf(body.rotation.x, lean, k)
    body.position.y = lerpf(body.position.y, absf(sin(t)) * 0.07 if moving else 0.0, k)

func shoot(w: Dictionary, moving: bool) -> void:
    w.mag -= 1
    next_fire = now() + 60.0 / float(w.def.rpm)
    shots += 1
    var spread := float(w.def.spread) * (0.35 if aiming else 1.0) * (1.6 if moving else 1.0) * (0.7 if crouch else 1.0) * (1.0 if is_on_floor() else 2.0)
    var origin := cam.global_position
    var fwd := -cam.global_transform.basis.z
    var muzzle := origin + fwd
    if weapon_node: muzzle = weapon_node.global_position + (-weapon_node.global_transform.basis.z) * float(w.def.length) * 0.5
    var r := SH.fire(get_world_3d().direct_space_state, origin, fwd, w.def, self, spread, 1.0, muzzle)
    Fx.flash(muzzle)
    Sfx.play(str(w.def.sound), global_position, 1.0, randf_range(0.95, 1.05))
    recoil += float(w.def.recoil) * 0.008
    yaw += randf_range(-0.25, 0.25) * float(w.def.recoil) * 0.004
    kick = 1.0
    if r.hit:
        hits += 1
        Sfx.play("head" if r.head else "hit", null, 0.8)
        hit_confirm.emit(r.head, r.kill)
    get_tree().call_group("match", "emit_noise", global_position, 45.0, 0)

func animate_weapon(moving: bool, delta: float, w) -> void:
    if weapon_node == null: return
    weapon_node.visible = not scoped()
    if fps:
        var target := Vector3(0, -0.14, -0.45) if aiming else Vector3(0.22, -0.2, -0.5)
        hold_fps.position = hold_fps.position.lerp(target, minf(1.0, delta * 14.0))
    var bob := sin(Time.get_ticks_msec() * 0.01) * 0.012 if moving else sin(Time.get_ticks_msec() * 0.0015) * 0.003
    var dip := 0.0
    if reloading and w != null:
        var p := 1.0 - (reload_end - now()) / float(w.def.reload)
        dip = sin(clampf(p, 0.0, 1.0) * PI) * 0.95
    weapon_node.position = Vector3(0, bob, kick * 0.06)
    weapon_node.rotation = Vector3(-dip + kick * 0.07, 0, 0)

func update_camera() -> void:
    if fps:
        cam.position = Vector3.ZERO
        cam.rotation = Vector3.ZERO
        return
    var desired := pivot.global_transform * Vector3(0.55, 0.25, 3.1)
    var q := PhysicsRayQueryParameters3D.create(pivot.global_position, desired, 0xFFFFFFFF, [get_rid()])
    var r := get_world_3d().direct_space_state.intersect_ray(q)
    if not r.is_empty(): desired = r.position + r.normal * 0.2
    cam.global_position = desired
    cam.global_rotation = pivot.global_rotation

func spectate(delta: float) -> void:
    spec += delta * 20.0
    var c := global_position + Vector3.UP
    var off := Basis.from_euler(Vector3(deg_to_rad(-25), deg_to_rad(spec), 0)) * Vector3(0, 0, 4.5)
    cam.global_position = c + off
    cam.look_at(c)
    TC.end_frame()
