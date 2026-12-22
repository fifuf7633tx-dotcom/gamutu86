extends Node
# Pooled impact sparks, muzzle flashes, tracers and explosions.

var sparks: Array = []
var lines: Array = []
var active: Array = []   # [node, expire_ms, is_line]
const U = preload("res://scripts/util.gd")

func _spark(c: Color, size: float, pos: Vector3, life: float) -> void:
    var m: MeshInstance3D
    if sparks.size() > 0:
        m = sparks.pop_back()
    else:
        m = MeshInstance3D.new()
        m.mesh = SphereMesh.new()
        m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(m)
    m.material_override = U.mat(c, true)
    m.scale = Vector3.ONE * size
    m.visible = true
    m.global_position = pos
    active.append([m, Time.get_ticks_msec() + int(life * 1000.0), false])

func impact(p: Vector3, n: Vector3) -> void:
    _spark(Color(1, 0.8, 0.3), 0.1, p + n * 0.02, 0.12)
func flash(p: Vector3) -> void:
    _spark(Color(1, 0.9, 0.5), 0.22, p, 0.04)
func explosion(p: Vector3, r: float) -> void:
    _spark(Color(1, 0.5, 0.1), r * 1.6, p, 0.3)

func tracer(a: Vector3, b: Vector3) -> void:
    var d := b - a
    if d.length() < 0.2: return
    var m: MeshInstance3D
    if lines.size() > 0:
        m = lines.pop_back()
    else:
        m = MeshInstance3D.new()
        var bm := BoxMesh.new()
        bm.size = Vector3(0.025, 0.025, 1.0)
        m.mesh = bm
        m.material_override = U.mat(Color(1, 0.9, 0.6), true)
        m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(m)
    m.visible = true
    m.global_transform = Transform3D(Basis.looking_at(d.normalized(), Vector3.UP).scaled(Vector3(1, 1, d.length())), (a + b) * 0.5)
    active.append([m, Time.get_ticks_msec() + 50, true])

func _process(_d: float) -> void:
    var now := Time.get_ticks_msec()
    for i in range(active.size() - 1, -1, -1):
        if now >= active[i][1]:
            var n: MeshInstance3D = active[i][0]
            n.visible = false
            (lines if active[i][2] else sparks).append(n)
            active.remove_at(i)
