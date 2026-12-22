extends RigidBody3D
var owner_unit = null
var t := 2.2

func _physics_process(d: float) -> void:
    t -= d
    if t > 0.0: return
    var p := global_position
    Fx.explosion(p, 6.0)
    Sfx.play("boom", p)
    for u in get_tree().get_nodes_in_group("unit"):
        if u.dead: continue
        if owner_unit != null and u.team == owner_unit.team and u != owner_unit: continue
        var dist: float = u.global_position.distance_to(p)
        if dist < 6.0: u.take_damage(130.0 * (1.0 - dist / 6.0), owner_unit, false)
    get_tree().call_group("match", "emit_noise", p, 60.0, owner_unit.team if owner_unit != null else 0)
    queue_free()
