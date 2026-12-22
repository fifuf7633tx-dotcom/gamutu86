extends Node
# Procedural walk cycle + two-handed aim pose for the rigged characters (they ship without animations).
# Works on the bone_* skeleton of the Free Fire models. Does nothing for models without that skeleton.

const BONES := ["bone_LeftLegUpper", "bone_LeftLeg", "bone_RightLegUpper", "bone_RightLeg",
    "bone_LeftArm", "bone_LeftForeArm", "bone_LeftHand", "bone_RightArm", "bone_RightForeArm", "bone_RightHand"]

var root: Node3D
var rigs: Array = []
var ok := false
var ready_rel := false
var phase := 0.0
var amt := 0.0
var grip_r = null
var grip_l = null
var arms_dirty := false

func setup(model_root: Node3D) -> void:
    root = model_root
    for s in model_root.find_children("*", "Skeleton3D", true, false):
        var sk: Skeleton3D = s
        var idx := {}
        for n in BONES:
            var i := sk.find_bone(n)
            if i >= 0: idx[n] = i
        if not (idx.has("bone_LeftLegUpper") and idx.has("bone_RightLegUpper")): continue
        var rq := {}
        var gr := {}
        for k in idx.values():
            rq[k] = sk.get_bone_rest(k).basis.orthonormalized().get_rotation_quaternion()
            gr[k] = sk.get_bone_global_rest(k).basis.orthonormalized()
        rigs.append({"skel": sk, "idx": idx, "rest_q": rq, "grest": gr})
    ok = rigs.size() > 0

func _prep() -> bool:
    if ready_rel: return true
    if root == null or not root.is_inside_tree(): return false
    for r in rigs:
        var sk: Skeleton3D = r.skel
        var rel: Transform3D = root.global_transform.affine_inverse() * sk.global_transform
        r["rel"] = rel
        r["to_skel"] = rel.affine_inverse()
        r["axis"] = (rel.basis.orthonormalized().inverse() * Vector3.RIGHT).normalized()
    ready_rel = true
    return true

# Hand targets in the model-root frame (forward = -Z, right = +X).
func set_grips(right_root: Vector3, left_root: Vector3) -> void:
    grip_r = right_root
    grip_l = left_root
    arms_dirty = true

func update(delta: float, moving: float) -> void:
    if not ok or not _prep(): return
    amt = lerpf(amt, moving, minf(1.0, delta * 10.0))
    phase += delta * 11.0 * amt
    if arms_dirty: _apply_arms()
    if amt < 0.01 and moving < 0.5 and phase == 0.0: return
    for r in rigs: _legs(r)

func _rot(r: Dictionary, bone: String, rot: Basis) -> void:
    var i: int = r.idx[bone]
    var g: Basis = r.grest[i]
    var q: Quaternion = (g.inverse() * rot * g).get_rotation_quaternion()
    (r.skel as Skeleton3D).set_bone_pose_rotation(i, (r.rest_q[i] as Quaternion) * q)

func _legs(r: Dictionary) -> void:
    var idx: Dictionary = r.idx
    var ax: Vector3 = r.axis
    var sides := [["bone_LeftLegUpper", "bone_LeftLeg", 0.0], ["bone_RightLegUpper", "bone_RightLeg", PI]]
    for s in sides:
        var ph: float = phase + float(s[2])
        if idx.has(s[0]): _rot(r, s[0], Basis(ax, sin(ph) * 0.65 * amt))
        if idx.has(s[1]): _rot(r, s[1], Basis(ax, -maxf(0.0, cos(ph)) * 0.9 * amt))

func _apply_arms() -> void:
    arms_dirty = false
    if grip_r == null or grip_l == null: return
    for r in rigs:
        _ik(r, "bone_RightArm", "bone_RightForeArm", "bone_RightHand", grip_r, Vector3(0.4, -1.0, 0.3))
        _ik(r, "bone_LeftArm", "bone_LeftForeArm", "bone_LeftHand", grip_l, Vector3(-0.4, -1.0, 0.3))

# Analytic two-bone IK: upper arm + forearm reach the target, elbow bends toward the pole direction.
func _ik(r: Dictionary, upper: String, fore: String, hand: String, target_root: Vector3, pole_root: Vector3) -> void:
    var idx: Dictionary = r.idx
    if not (idx.has(upper) and idx.has(fore) and idx.has(hand)): return
    var sk: Skeleton3D = r.skel
    var iu: int = idx[upper]
    var ifo: int = idx[fore]
    var ih: int = idx[hand]
    var s0: Vector3 = sk.get_bone_global_rest(iu).origin
    var e0: Vector3 = sk.get_bone_global_rest(ifo).origin
    var h0: Vector3 = sk.get_bone_global_rest(ih).origin
    var la := s0.distance_to(e0)
    var lb := e0.distance_to(h0)
    if la < 0.0001 or lb < 0.0001: return
    var tgt: Vector3 = (r.to_skel as Transform3D) * target_root
    var dist := clampf(s0.distance_to(tgt), absf(la - lb) + 0.001, la + lb - 0.001)
    var dir := (tgt - s0).normalized()
    var x := (la * la - lb * lb + dist * dist) / (2.0 * dist)
    var hh := sqrt(maxf(la * la - x * x, 0.0))
    var pole: Vector3 = (r.rel as Transform3D).basis.orthonormalized().inverse() * pole_root
    var side := pole - dir * pole.dot(dir)
    if side.length_squared() < 0.0001: side = dir.cross(Vector3.UP)
    side = side.normalized()
    var e1 := s0 + dir * x + side * hh
    var h1 := s0 + dir * dist
    var d1 := (e1 - s0).normalized()
    var d2 := (h1 - e1).normalized()
    var r1 := (e0 - s0).normalized()
    var r2 := (h0 - e0).normalized()
    var arc1 := Basis(Quaternion(r1, d1))
    var g1: Basis = r.grest[iu]
    sk.set_bone_pose_rotation(iu, (r.rest_q[iu] as Quaternion) * (g1.inverse() * arc1 * g1).get_rotation_quaternion())
    var cur2 := (arc1 * r2).normalized()
    var arc2 := Basis(Quaternion(cur2, d2))
    var g2: Basis = r.grest[ifo]
    sk.set_bone_pose_rotation(ifo, (r.rest_q[ifo] as Quaternion) * (g2.inverse() * arc1.inverse() * arc2 * arc1 * g2).get_rotation_quaternion())
