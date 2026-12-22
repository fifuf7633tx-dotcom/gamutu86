extends "res://scripts/unit.gd"
const U = preload("res://scripts/util.gd")
# Practice target: orange mannequin with a head hit-zone; moves side to side, respawns after being shot down.

var origin := Vector3.ZERO
var moving := false
var speed := 1.0
var amp := 4.0
var phase := 0.0
var body: Node3D
var shape: CollisionShape3D
var head_shape: CollisionShape3D

func setup(pos: Vector3, move: bool) -> void:
    team = 9
    label = "Target"
    add_to_group("unit")
    origin = pos
    moving = move
    speed = randf_range(0.6, 1.4)
    amp = randf_range(3.0, 7.0)
    phase = randf() * 6.0
    shape = CollisionShape3D.new()
    var cs := CapsuleShape3D.new()
    cs.radius = 0.35
    cs.height = 1.8
    shape.shape = cs
    shape.position = Vector3(0, 0.9, 0)
    add_child(shape)
    body = Node3D.new()
    add_child(body)
    var cap := CapsuleMesh.new()
    cap.radius = 0.32
    cap.height = 1.5
    U.shape(body, cap, Vector3(0, 0.8, 0), Color(0.95, 0.45, 0.1))
    var sm := SphereMesh.new()
    sm.radius = 0.17
    sm.height = 0.34
    U.shape(body, sm, Vector3(0, 1.65, 0), Color(0.95, 0.9, 0.85))
    var head := Area3D.new()
    head.set_meta("owner_unit", self)
    head.set_meta("head", true)
    head_shape = CollisionShape3D.new()
    var hs := SphereShape3D.new()
    hs.radius = 0.19
    head_shape.shape = hs
    head.add_child(head_shape)
    head.position = Vector3(0, 1.65, 0)
    add_child(head)
    died.connect(_on_died)
    global_position = pos

func _on_died(_v, _k, _h) -> void:
    body.rotation.x = -PI / 2.0
    body.position.y = 0.1
    shape.set_deferred("disabled", true)
    head_shape.set_deferred("disabled", true)
    await get_tree().create_timer(2.0).timeout
    revive()
    body.rotation = Vector3.ZERO
    body.position = Vector3.ZERO
    shape.set_deferred("disabled", false)
    head_shape.set_deferred("disabled", false)

func _physics_process(_d: float) -> void:
    if moving and not dead:
        global_position = origin + Vector3.RIGHT * sin(Time.get_ticks_msec() * 0.001 * speed + phase) * amp
