extends RefCounted
# Static helpers: materials, primitives, GLB model fitting, UI building.
const ICONS = preload("res://scripts/icons.gd")
const CHARS = preload("res://scripts/chars.gd")
const CHAR_ANIM = preload("res://scripts/char_anim.gd")

static var _mats := {}

static func mat(c: Color, unshaded := false) -> StandardMaterial3D:
    var k := "%s_%s" % [c.to_html(true), unshaded]
    if _mats.has(k): return _mats[k]
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    if unshaded: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _mats[k] = m
    return m

static var _texs := {}
static var _tmats := {}

static func _tex(kind: String) -> ImageTexture:
    if _texs.has(kind): return _texs[kind]
    var n := 64
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(kind)
    var grid := []
    for i in 64: grid.append(rng.randf())
    var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
    for y in n:
        for x in n:
            var fx := x * 8.0 / n
            var fy := y * 8.0 / n
            var ix := int(floor(fx))
            var iy := int(floor(fy))
            var tx := smoothstep(0.0, 1.0, fx - ix)
            var ty := smoothstep(0.0, 1.0, fy - iy)
            var v00: float = grid[(iy % 8) * 8 + (ix % 8)]
            var v10: float = grid[(iy % 8) * 8 + ((ix + 1) % 8)]
            var v01: float = grid[((iy + 1) % 8) * 8 + (ix % 8)]
            var v11: float = grid[((iy + 1) % 8) * 8 + ((ix + 1) % 8)]
            var coarse: float = lerpf(lerpf(v00, v10, tx), lerpf(v01, v11, tx), ty)
            var fine := rng.randf()
            var v := 0.9
            if kind == "sand": v = 0.86 + coarse * 0.14 + fine * 0.05
            elif kind == "concrete":
                v = 0.8 + coarse * 0.14 + fine * 0.07
                if x % 32 == 0 or y % 32 == 0: v *= 0.8
            elif kind == "stripes":
                v = 0.92 + fine * 0.06
                if x % 8 < 2: v *= 0.78
            elif kind == "tiles":
                v = 0.88 + fine * 0.06
                if x % 16 == 0 or y % 16 == 0: v *= 0.75
            else: v = 0.85 + coarse * 0.15
            img.set_pixel(x, y, Color(v, v, v, 1.0))
    img.generate_mipmaps()
    var t := ImageTexture.create_from_image(img)
    _texs[kind] = t
    return t

static func tex_mat(c: Color, kind: String) -> StandardMaterial3D:
    var k := "%s_%s" % [c.to_html(true), kind]
    if _tmats.has(k): return _tmats[k]
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.albedo_texture = _tex(kind)
    m.uv1_triplanar = true
    m.uv1_world_triplanar = true
    m.uv1_scale = Vector3(0.25, 0.25, 0.25)
    m.roughness = 0.9
    _tmats[k] = m
    return m

# Box with collision. pos = centre. Returns the StaticBody3D (or MeshInstance3D if no collision).
static func box(parent: Node, pos: Vector3, size: Vector3, c: Color, yaw := 0.0, collide := true, nm := "Box", kind := "") -> Node3D:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    mi.material_override = tex_mat(c, kind) if kind != "" else mat(c)
    var root: Node3D = mi
    if collide:
        var sb := StaticBody3D.new()
        var cs := CollisionShape3D.new()
        var sh := BoxShape3D.new()
        sh.size = size
        cs.shape = sh
        sb.add_child(cs)
        sb.add_child(mi)
        root = sb
    root.name = nm
    parent.add_child(root)
    root.position = pos
    root.rotation.y = deg_to_rad(yaw)
    return root

static func barrel(parent: Node, pos: Vector3, c: Color) -> Node3D:
    var sb := StaticBody3D.new()
    var cs := CollisionShape3D.new()
    var sh := CylinderShape3D.new()
    sh.radius = 0.38
    sh.height = 1.0
    cs.shape = sh
    sb.add_child(cs)
    var cm := CylinderMesh.new()
    cm.top_radius = 0.38
    cm.bottom_radius = 0.38
    cm.height = 1.0
    var mi := MeshInstance3D.new()
    mi.mesh = cm
    mi.material_override = mat(c)
    sb.add_child(mi)
    var rm := CylinderMesh.new()
    rm.top_radius = 0.4
    rm.bottom_radius = 0.4
    rm.height = 0.1
    var ring := MeshInstance3D.new()
    ring.mesh = rm
    ring.material_override = mat(c.darkened(0.35))
    ring.position.y = 0.2
    sb.add_child(ring)
    parent.add_child(sb)
    sb.position = Vector3(pos.x, 0.5, pos.z)
    return sb

static func tree(parent: Node, pos: Vector3) -> Node3D:
    var sb := StaticBody3D.new()
    var cs := CollisionShape3D.new()
    var sh := CylinderShape3D.new()
    sh.radius = 0.3
    sh.height = 3.4
    cs.shape = sh
    cs.position.y = 1.7
    sb.add_child(cs)
    var tm := CylinderMesh.new()
    tm.top_radius = 0.18
    tm.bottom_radius = 0.3
    tm.height = 3.4
    var trunk := MeshInstance3D.new()
    trunk.mesh = tm
    trunk.material_override = mat(Color(0.42, 0.3, 0.18))
    trunk.position.y = 1.7
    sb.add_child(trunk)
    for i in 5:
        var lm := SphereMesh.new()
        lm.radius = 1.5
        lm.height = 0.7
        var leaf := MeshInstance3D.new()
        leaf.mesh = lm
        leaf.material_override = mat(Color(0.2, 0.5, 0.2).lightened(i * 0.04))
        var a := i * TAU / 5.0
        leaf.position = Vector3(cos(a) * 1.1, 3.5 + (i % 2) * 0.2, sin(a) * 1.1)
        leaf.rotation = Vector3(sin(a) * 0.4, 0, -cos(a) * 0.4)
        sb.add_child(leaf)
    parent.add_child(sb)
    sb.position = Vector3(pos.x, 0.0, pos.z)
    return sb

static func shape(parent: Node, mesh: Mesh, pos: Vector3, c: Color, unshaded := false) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.material_override = mat(c, unshaded)
    parent.add_child(mi)
    mi.position = pos
    return mi

static func _bounds(n: Node, xf: Transform3D, acc: Array) -> void:
    var t := xf
    if n is Node3D: t = xf * n.transform
    if n is MeshInstance3D and n.mesh != null:
        var base := t
        if n.skin != null and n.get_parent() is Skeleton3D: base = xf
        var a: AABB = base * n.mesh.get_aabb()
        acc[0] = a if acc[0] == null else acc[0].merge(a)
    for c in n.get_children(): _bounds(c, t, acc)

static func _get_bounds(n: Node) -> AABB:
    var acc := [null]
    _bounds(n, Transform3D.IDENTITY, acc)
    return acc[0] if acc[0] != null else AABB(Vector3.ZERO, Vector3.ONE)

# Loads res://models/<id>.glb, fixes orientation/scale/pivot.
# Characters: feet at origin, height = size. Weapons: centred, longest axis along Z (barrel = -Z), length = size.
static func model(id: String, size: float, weapon: bool, flip := false, skin := "default") -> Node3D:
    var root := Node3D.new()
    var m: Node3D = null
    if not weapon and id.begins_with("char_"): m = CHARS.node(id.substr(5))
    var path := "res://models/%s.glb" % id
    var ps = null
    if m == null: ps = load(path) if ResourceLoader.exists(path) else null
    if m == null and ps == null:
        push_error("Missing model: " + path)
        var mi := MeshInstance3D.new()
        mi.mesh = BoxMesh.new() if weapon else CapsuleMesh.new()
        mi.material_override = mat(Color.MAGENTA)
        root.add_child(mi)
        return root
    if m == null: m = ps.instantiate()
    root.add_child(m)
    if not weapon: m.transform.basis = Basis(Vector3.UP, PI) * m.transform.basis   # glTF models face +Z, Godot faces -Z
    var bb := _get_bounds(m)
    var s := bb.size
    if weapon:
        if s.x >= s.y and s.x >= s.z: m.transform.basis = Basis(Vector3.UP, PI / 2.0) * m.transform.basis
        elif s.y >= s.x and s.y >= s.z: m.transform.basis = Basis(Vector3.RIGHT, PI / 2.0) * m.transform.basis
        if flip: m.transform.basis = Basis(Vector3.UP, PI) * m.transform.basis
    elif s.y < maxf(s.x, s.z) * 0.8:
        if s.z >= s.x: m.transform.basis = Basis(Vector3.RIGHT, -PI / 2.0) * m.transform.basis
        else: m.transform.basis = Basis(Vector3.BACK, PI / 2.0) * m.transform.basis
    bb = _get_bounds(root)
    var dim := maxf(bb.size.x, maxf(bb.size.y, bb.size.z)) if weapon else bb.size.y
    if dim < 0.0001: dim = 1.0
    var k := size / dim
    m.transform = Transform3D(m.transform.basis.scaled(Vector3.ONE * k), m.transform.origin * k)
    bb = _get_bounds(root)
    var anchor := bb.get_center() if weapon else Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
    m.transform.origin -= anchor
    if skin != "default": apply_skin(root, skin)
    if not weapon:
        var ca = CHAR_ANIM.new()
        root.add_child(ca)
        ca.setup(root)
        root.set_meta("anim", ca)
    return root

static func apply_skin(n: Node, skin: String) -> void:
    var i := DB.SKIN_IDS.find(skin)
    if i <= 0: return
    for c in n.find_children("*", "MeshInstance3D", true, false):
        var mi: MeshInstance3D = c
        if mi.mesh == null: continue
        for s in mi.mesh.get_surface_count():
            var base = mi.get_active_material(s)
            if base is BaseMaterial3D:
                var d: BaseMaterial3D = base.duplicate()
                d.albedo_color = d.albedo_color * DB.SKIN_COLORS[i]
                mi.set_surface_override_material(s, d)

# ---------------- UI ----------------
# Places a control by corner anchor: off is the distance inward from that corner.
static func place(c: Control, anchor: Vector2, off: Vector2, size: Vector2) -> void:
    c.anchor_left = anchor.x
    c.anchor_right = anchor.x
    c.anchor_top = anchor.y
    c.anchor_bottom = anchor.y
    var l := off.x if anchor.x < 0.25 else (-off.x - size.x if anchor.x > 0.75 else off.x - size.x * 0.5)
    var t := off.y if anchor.y < 0.25 else (-off.y - size.y if anchor.y > 0.75 else off.y - size.y * 0.5)
    c.offset_left = l
    c.offset_right = l + size.x
    c.offset_top = t
    c.offset_bottom = t + size.y

static func fill(c: Control) -> void:
    c.set_anchors_preset(Control.PRESET_FULL_RECT)
    c.offset_left = 0
    c.offset_right = 0
    c.offset_top = 0
    c.offset_bottom = 0

static func rect(parent: Node, c: Color) -> ColorRect:
    var r := ColorRect.new()
    r.color = c
    r.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(r)
    return r

static func lbl(parent: Node, text: String, fs: int, col := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", fs)
    l.add_theme_color_override("font_color", col)
    l.horizontal_alignment = align
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(l)
    return l

static func style(c: Color) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = c
    s.set_corner_radius_all(8)
    s.set_border_width_all(2)
    s.border_color = Color(c.r, c.g, c.b, 1.0).lightened(0.3)
    s.shadow_color = Color(0, 0, 0, 0.45)
    s.shadow_size = 4
    s.content_margin_left = 12
    s.content_margin_right = 12
    return s

static func btn(parent: Node, text: String, cb: Callable, fs := 30, col := Color(0.15, 0.2, 0.13, 0.95), align := HORIZONTAL_ALIGNMENT_CENTER, icon := "") -> Button:
    var b := Button.new()
    b.text = text
    b.add_theme_font_size_override("font_size", fs)
    b.add_theme_stylebox_override("normal", style(col))
    b.add_theme_stylebox_override("hover", style(col.lightened(0.15)))
    b.add_theme_stylebox_override("pressed", style(col.darkened(0.25)))
    b.add_theme_stylebox_override("focus", style(col))
    b.alignment = align
    if icon != "":
        b.icon = ICONS.get_icon(icon)
        b.expand_icon = true
        b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if text != "" else HORIZONTAL_ALIGNMENT_CENTER
        b.add_theme_constant_override("icon_max_width", int(fs * 1.25))
        b.add_theme_constant_override("h_separation", 12)
        for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
            b.add_theme_color_override(k, Color(1, 0.8, 0.4))
    b.pressed.connect(func():
        Sfx.play("ui")
        cb.call())
    parent.add_child(b)
    return b

static func set_btn_color(b: Button, col: Color) -> void:
    b.add_theme_stylebox_override("normal", style(col))
    b.add_theme_stylebox_override("hover", style(col.lightened(0.15)))
    b.add_theme_stylebox_override("pressed", style(col.darkened(0.25)))

static func icon_rect(parent: Node, icon: String, tint := Color(1, 0.8, 0.4)) -> TextureRect:
    var t := TextureRect.new()
    t.texture = ICONS.get_icon(icon)
    t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    t.modulate = tint
    t.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(t)
    return t

static func clear(n: Node) -> void:
    for c in n.get_children():
        n.remove_child(c)
        c.queue_free()
