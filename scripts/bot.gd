extends "res://scripts/unit.gd"
const U = preload("res://scripts/util.gd")
const SH = preload("res://scripts/shoot.gd")

const PARAMS := [
    {"reaction": 1.0, "spread": 5.0, "dmg": 0.55, "sight": 35.0, "speed": 3.2},
    {"reaction": 0.6, "spread": 3.0, "dmg": 0.8, "sight": 50.0, "speed": 3.8},
    {"reaction": 0.35, "spread": 1.8, "dmg": 1.0, "sight": 65.0, "speed": 4.4},
    {"reaction": 0.15, "spread": 0.9, "dmg": 1.15, "sight": 85.0, "speed": 5.0},
]

var m = null                  # match node
var agent: NavigationAgent3D
var model: Node3D
var weapon_node: Node3D
var def: Dictionary = {}
var role := "attack"          # attack, defend, follow
var diff := 1
var pr: Dictionary
var shape: CollisionShape3D
var head_shape: CollisionShape3D
var icon: MeshInstance3D
var mag := 0
var burst := 0
var reload_end := 0.0
var next_fire := 0.0
var react_at := 0.0
var think_t := 0.0
var strafe_t := 0.0
var cover_until := 0.0
var cover_cool := 0.0
var last_seen_t := 0.0
var pause_until := 0.0
var hear_t := 0.0
var target = null
var last_seen := Vector3.ZERO
var investigate := Vector3.ZERO
var has_inv := false
var reloading := false
var see_now := false

func now() -> float:
    return Time.get_ticks_msec() / 1000.0

func setup(char_id: String, t: int, lbl: String, difficulty: int) -> void:
    name = lbl
    team = t
    label = lbl
    diff = clampi(difficulty, 0, 3)
    pr = PARAMS[diff]
    add_to_group("unit")
    shape = CollisionShape3D.new()
    var cs := CapsuleShape3D.new()
    cs.radius = 0.35
    cs.height = 1.8
    shape.shape = cs
    shape.position = Vector3(0, 0.9, 0)
    add_child(shape)
    var head := Area3D.new()
    head.set_meta("owner_unit", self)
    head.set_meta("head", true)
    head_shape = CollisionShape3D.new()
    var hs := SphereShape3D.new()
    hs.radius = 0.19
    head_shape.shape = hs
    head.add_child(head_shape)
    head.position = Vector3(0, 1.64, 0)
    add_child(head)
    model = U.model("char_" + char_id, 1.8, false)
    add_child(model)
    var col := Color(0.2, 0.5, 1.0) if t == 0 else Color(1.0, 0.25, 0.2)
    var tag := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.1
    sm.height = 0.2
    tag.mesh = sm
    tag.material_override = U.mat(col, true)
    tag.position = Vector3(0, 2.15, 0)
    add_child(tag)
    icon = MeshInstance3D.new()
    var cm := CylinderMesh.new()
    cm.top_radius = 1.5
    cm.bottom_radius = 1.5
    cm.height = 0.05
    icon.mesh = cm
    icon.material_override = U.mat(col, true)
    icon.layers = 2
    icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    icon.position = Vector3(0, 40, 0)
    add_child(icon)
    agent = NavigationAgent3D.new()
    agent.path_desired_distance = 0.7
    agent.target_desired_distance = 1.2
    add_child(agent)

func equip(d: Dictionary) -> void:
    def = d
    mag = int(d.mag)
    reloading = false
    if weapon_node: weapon_node.queue_free()
    weapon_node = U.model("wpn_" + str(d.id), float(d.length), true, Save.flipped(d))
    weapon_node.position = Vector3(0.22, 1.1, -0.35)
    model.add_child(weapon_node)
    var anim = model.get_meta("anim", null)
    if anim != null:
        var ln := float(d.length)
        anim.set_grips(weapon_node.position + Vector3(0, -0.05, 0.12 * ln), weapon_node.position + Vector3(0, -0.02, -0.22 * ln))

func respawn(xf: Transform3D, d: Dictionary) -> void:
    global_transform = xf
    velocity = Vector3.ZERO
    revive()
    armor = 0.0
    model.rotation = Vector3.ZERO
    model.position = Vector3.ZERO
    shape.set_deferred("disabled", false)
    head_shape.set_deferred("disabled", false)
    icon.visible = true
    target = null
    has_inv = false
    cover_until = 0.0
    equip(d)
    agent.target_position = global_position

func on_death() -> void:
    shape.set_deferred("disabled", true)
    head_shape.set_deferred("disabled", true)
    model.rotation.x = -PI / 2.0
    model.position.y = 0.2
    icon.visible = false
    target = null

func on_noise(p: Vector3, src_team: int) -> void:
    if dead or src_team == team or target != null: return
    if global_position.distance_to(p) > float(pr.sight) * 0.9: return
    investigate = p
    has_inv = true
    hear_t = now() + 6.0

func can_see(t) -> bool:
    var o := global_position + Vector3(0, 1.6, 0)
    var to: Vector3 = t.chest() - o
    var d := to.length()
    if d > float(pr.sight): return false
    var fwd := -global_transform.basis.z
    if d > 10.0 and rad_to_deg(fwd.angle_to(to)) > 80.0: return false
    var r := SH.cast_ray(get_world_3d().direct_space_state, o, o + to.normalized() * (d + 0.5), self)
    return (not r.is_empty()) and SH.unit_of(r.collider) == t

func _physics_process(delta: float) -> void:
    if m == null or dead:
        return
    if not m.live:
        velocity = Vector3(0, velocity.y - 20.0 * delta, 0)
        move_and_slide()
        return
    if reloading and now() >= reload_end:
        reloading = false
        mag = int(def.mag)
    if now() >= think_t:
        think_t = now() + 0.2
        think()
    # steer along the navigation path
    var speed: float = float(pr.speed)
    if not agent.is_navigation_finished():
        var nxt := agent.get_next_path_position()
        var d := nxt - global_position
        d.y = 0.0
        if d.length() > 0.1:
            var dir := d.normalized()
            velocity.x = dir.x * speed
            velocity.z = dir.z * speed
            if target == null: face(dir, delta)
        else:
            velocity.x = 0.0
            velocity.z = 0.0
    else:
        velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
        velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
    velocity.y = -1.0 if is_on_floor() else velocity.y - 20.0 * delta
    move_and_slide()
    var spd := Vector2(velocity.x, velocity.z).length()
    var mv := spd > 0.5
    var t := now() * 11.0
    var k := minf(1.0, delta * 12.0)
    model.rotation.z = lerpf(model.rotation.z, sin(t) * 0.09 if mv else 0.0, k)
    model.rotation.x = lerpf(model.rotation.x, -0.14 if mv else 0.0, k)
    model.position.y = lerpf(model.position.y, absf(sin(t)) * 0.07 if mv else 0.0, k)
    if target != null and not target.dead:
        var to: Vector3 = target.global_position - global_position
        to.y = 0.0
        if to.length_squared() > 0.01: face(to.normalized(), delta)
        if see_now and now() >= react_at: try_shoot()
    var anim = model.get_meta("anim", null)
    if anim != null and m.player != null and global_position.distance_squared_to(m.player.global_position) < 4000.0:
        anim.update(delta, 1.0 if mv else 0.0)

func face(dir: Vector3, delta: float) -> void:
    var want := atan2(-dir.x, -dir.z)
    rotation.y = lerp_angle(rotation.y, want, minf(1.0, delta * 9.0))

func think() -> void:
    var best = null
    var bd := 1e9
    for u in get_tree().get_nodes_in_group("unit"):
        if u == self or u.dead or u.team == team: continue
        var d: float = u.global_position.distance_to(global_position)
        if d < bd and d < float(pr.sight) and can_see(u):
            best = u
            bd = d
    see_now = best != null
    if best != null:
        if target != best:
            target = best
            react_at = now() + float(pr.reaction)
        last_seen = best.global_position
        last_seen_t = now()
        has_inv = false
    elif target != null and (target.dead or now() - last_seen_t > 3.0):
        target = null
    if now() < cover_until: return
    if see_now and now() > cover_cool and (hp < 35.0 or (reloading and bd < 25.0)):
        var cv = find_cover(best.global_position)
        if cv != null:
            agent.target_position = cv
            cover_until = now() + 2.5
            cover_cool = now() + 8.0
            return
    if target != null:
        if see_now:
            if bd > float(def.range) * 0.5 or bd > 35.0:
                agent.target_position = target.global_position
            elif now() > strafe_t:
                strafe_t = now() + randf_range(0.8, 1.8)
                var side := global_transform.basis.x * (-1.0 if randf() < 0.5 else 1.0) * randf_range(2.0, 4.0)
                agent.target_position = global_position + side
        else:
            agent.target_position = last_seen
        return
    if has_inv and now() < hear_t:
        agent.target_position = investigate
        if global_position.distance_to(investigate) < 2.0: has_inv = false
        return
    roam()

func roam() -> void:
    if role == "follow" and m.player != null:
        if global_position.distance_to(m.player.global_position) > 7.0:
            agent.target_position = m.player.global_position + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
        return
    if not agent.is_navigation_finished(): return
    var wps: Array = m.map.waypoints
    if wps.size() == 0: return
    var side := 1.0 if team == 0 else -1.0
    var pick: Vector3 = wps[randi() % wps.size()]
    for i in 8:
        var c: Vector3 = wps[randi() % wps.size()]
        var z := c.z * side
        var ok: bool = (z > -2.0) if role == "attack" else (z < 4.0)
        if ok:
            pick = c
            break
    agent.target_position = pick

func find_cover(enemy_pos: Vector3):
    var best = null
    var bs := 1e9
    for c in m.map.covers:
        var d := global_position.distance_to(c)
        if d > 25.0 or d >= bs: continue
        var behind: Vector3 = c + (c - enemy_pos).normalized() * 1.6
        behind.y = 0.0
        bs = d
        best = behind
    return best

func try_shoot() -> void:
    if def.is_empty() or reloading or now() < next_fire or now() < pause_until: return
    if mag <= 0:
        reloading = true
        reload_end = now() + float(def.reload)
        Sfx.play("reload", global_position, 0.7)
        return
    if burst <= 0:
        burst = randi_range(3, 7) if def.auto else 1
        pause_until = now() + randf_range(0.2, 0.7) * (1.0 if def.auto else 1.4)
        if now() < pause_until: return
    burst -= 1
    mag -= 1
    next_fire = now() + 60.0 / float(def.rpm)
    var o := global_position + Vector3(0, 1.55, 0)
    var aim: Vector3 = (target.chest() - o).normalized()
    var spread := float(pr.spread) + float(def.spread) * 0.5
    if Vector2(velocity.x, velocity.z).length() > 1.0: spread *= 1.4
    var muzzle := o + aim * 0.6
    if weapon_node: muzzle = weapon_node.global_position + (-weapon_node.global_transform.basis.z) * float(def.length) * 0.5
    SH.fire(get_world_3d().direct_space_state, o, aim, def, self, spread, float(pr.dmg), muzzle)
    Fx.flash(muzzle)
    Sfx.play(str(def.sound), global_position, 0.8)
    m.emit_noise(global_position, 40.0, team)
