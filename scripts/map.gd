extends RefCounted
# Builds the three maps from primitives. Geometry lives under a NavigationRegion3D that is baked at runtime.
const U = preload("res://scripts/util.gd")

static var rng := RandomNumberGenerator.new()

static func _r(a: float, b: float) -> float:
    return rng.randf_range(a, b)

static func build(parent: Node, idx: int, practice: bool) -> Dictionary:
    rng.seed = 1234 + idx
    var region := NavigationRegion3D.new()
    var nm := NavigationMesh.new()
    nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
    nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
    nm.agent_radius = 0.5
    nm.agent_height = 1.8
    nm.agent_max_climb = 0.4
    nm.agent_max_slope = 45.0
    nm.cell_size = 0.25
    nm.cell_height = 0.25
    region.navigation_mesh = nm
    parent.add_child(region)
    var halves := [38.0, 32.0, 28.0]
    var h: float = halves[idx]
    var ground: Color
    var wall: Color
    var accent: Color
    var m := {"region": region, "half": h, "covers": [], "waypoints": [], "spawn_a": [], "spawn_b": [], "sky": Color(0.78, 0.85, 0.92), "sun": Color.WHITE, "sun_energy": 1.1, "ambient": 0.5}
    if idx == 0:
        ground = Color(0.76, 0.66, 0.45); wall = Color(0.62, 0.55, 0.4); accent = Color(0.35, 0.4, 0.25); m.sun = Color(1, 0.93, 0.8)
    elif idx == 1:
        ground = Color(0.42, 0.42, 0.44); wall = Color(0.3, 0.32, 0.35); accent = Color(0.85, 0.55, 0.1); m.sky = Color(0.2, 0.22, 0.26); m.sun = Color(0.85, 0.9, 1); m.sun_energy = 0.8; m.ambient = 0.4
    else:
        ground = Color(0.7, 0.72, 0.75); wall = Color(0.85, 0.87, 0.9); accent = Color(0.2, 0.55, 0.9); m.sky = Color(0.6, 0.75, 0.9)
    U.box(region, Vector3(0, -0.5, 0), Vector3(h * 2 + 10, 1, h * 2 + 10), ground, 0, true, "Ground", "sand" if idx == 0 else ("tiles" if idx == 2 else "concrete"))
    var wh := 7.0 if idx == 1 else 5.0
    U.box(region, Vector3(0, wh / 2, h + 0.5), Vector3(h * 2 + 2, wh, 1), wall, 0, true, "Wall", "concrete")
    U.box(region, Vector3(0, wh / 2, -h - 0.5), Vector3(h * 2 + 2, wh, 1), wall, 0, true, "Wall", "concrete")
    U.box(region, Vector3(h + 0.5, wh / 2, 0), Vector3(1, wh, h * 2 + 2), wall, 0, true, "Wall", "concrete")
    U.box(region, Vector3(-h - 0.5, wh / 2, 0), Vector3(1, wh, h * 2 + 2), wall, 0, true, "Wall", "concrete")
    for i in 5:
        var x := -8.0 + i * 4.0
        m.spawn_a.append(Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0.1, -(h - 5))))
        m.spawn_b.append(Transform3D(Basis(Vector3.UP, 0.0), Vector3(x, 0.1, h - 5)))
    U.box(region, Vector3(0, 0.02, -(h - 5)), Vector3(22, 0.04, 6), accent * 0.8, 0, false, "PadA")
    U.box(region, Vector3(0, 0.02, h - 5), Vector3(22, 0.04, 6), accent * 0.8, 0, false, "PadB")
    if practice: _practice(m, region, h, accent, wall)
    elif idx == 0: _desert(m, region, h, accent, wall)
    elif idx == 1: _warehouse(m, region, h, accent, wall)
    else: _arena(m, region, h, accent, wall)
    var x := -h + 6
    while x <= h - 6:
        var z := -h + 6
        while z <= h - 6:
            m.waypoints.append(Vector3(x, 0, z))
            z += 9.0
        x += 9.0
    if not practice: _props(m, region, h, idx)
    region.bake_navigation_mesh(false)
    return m

# Call after two physics frames so the navigation map has synced.
static func finalize(m: Dictionary) -> void:
    var map_rid: RID = (m.region as NavigationRegion3D).get_navigation_map()
    var good: Array = []
    for p in m.waypoints:
        var q := NavigationServer3D.map_get_closest_point(map_rid, p)
        if q.distance_to(p) < 3.0: good.append(q)
    m.waypoints = good
    var gc: Array = []
    for c in m.covers:
        var q2 := NavigationServer3D.map_get_closest_point(map_rid, c)
        if q2.distance_to(c) < 3.5: gc.append(c)
    m.covers = gc

static func _props(m: Dictionary, p: Node, h: float, idx: int) -> void:
    var cols := [Color(0.75, 0.2, 0.15), Color(0.2, 0.35, 0.6), Color(0.35, 0.42, 0.3)]
    for i in 12:
        for t in 10:
            var x := _r(-h + 6, h - 6)
            var z := _r(-h + 14, h - 14)
            if not _free(x, z, h) or (absf(x) < 5 and absf(z) < 7): continue
            U.barrel(p, Vector3(x, 0, z), cols[rng.randi() % cols.size()])
            m.covers.append(Vector3(x, 0, z))
            break
    if idx == 1: return
    for i in 8:
        for t in 10:
            var x2 := _r(-h + 3, h - 3)
            var z2 := _r(-h + 10, h - 10)
            if absf(x2) < 7 or not _free(x2, z2, h) or (absf(x2) < 18 and absf(z2) < 10): continue
            U.tree(p, Vector3(x2, 0, z2))
            break

static func _free(x: float, z: float, h: float) -> bool:
    return absf(z) < h - 12.0 and absf(x) < h - 4.0

static func _cover(m: Dictionary, parent: Node, pos: Vector3, size: Vector3, c: Color, yaw := 0.0, kind := "concrete") -> void:
    U.box(parent, Vector3(pos.x, size.y / 2.0, pos.z), size, c, yaw, true, "Cover", kind)
    m.covers.append(Vector3(pos.x, 0, pos.z))

static func _scatter(m: Dictionary, parent: Node, n: int, size: Vector3, cols: Array, h: float, rot90: bool, kind := "concrete") -> void:
    for i in n:
        for t in 10:
            var x := _r(-h + 6, h - 6)
            var z := _r(-h + 14, h - 14)
            if not _free(x, z, h) or (absf(x) < 5 and absf(z) < 7): continue
            _cover(m, parent, Vector3(x, 0, z), size, cols[rng.randi() % cols.size()], 90.0 if (rot90 and rng.randi() % 2 == 0) else 0.0, kind)
            break

static func _building(m: Dictionary, parent: Node, c: Vector3, w: float, d: float, ht: float, col: Color) -> void:
    var gap := 3.6
    var t := 0.6
    var sw := (w - gap) / 2.0
    var sd := (d - gap) / 2.0
    for sz in [-1.0, 1.0]:
        for sx in [-1.0, 1.0]:
            _cover(m, parent, Vector3(c.x + sx * (gap / 2 + sw / 2), 0, c.z + sz * d / 2), Vector3(sw, ht, t), col)
            _cover(m, parent, Vector3(c.x + sz * w / 2, 0, c.z + sx * (gap / 2 + sd / 2)), Vector3(t, ht, sd), col)

static func _tower(m: Dictionary, parent: Node, start: Vector3, height: float, plat: Color, ramp: Color, yaw: float) -> void:
    var g := Node3D.new()
    parent.add_child(g)
    g.position = start
    g.rotation.y = deg_to_rad(yaw)
    var ang := 25.0
    var L := height / sin(deg_to_rad(ang))
    var run := L * cos(deg_to_rad(ang))
    var r := U.box(g, Vector3(0, height / 2.0, run / 2.0), Vector3(3.2, 0.35, L), ramp, 0, true, "Ramp")
    r.rotation.x = -deg_to_rad(ang)
    U.box(g, Vector3(0, height - 0.15, run + 3.0), Vector3(7, 0.3, 6), plat, 0, true, "Platform")
    U.box(g, Vector3(0, height + 0.45, run + 5.9), Vector3(7, 0.9, 0.25), plat * 0.8)
    U.box(g, Vector3(3.4, height + 0.45, run + 3.0), Vector3(0.25, 0.9, 6), plat * 0.8)
    U.box(g, Vector3(-3.4, height + 0.45, run + 3.0), Vector3(0.25, 0.9, 6), plat * 0.8)
    for sx in [-3.0, 3.0]:
        for sz in [run + 0.3, run + 5.7]:
            U.box(g, Vector3(sx, (height - 0.3) / 2.0, sz), Vector3(0.4, height - 0.3, 0.4), plat * 0.7)

static func _desert(m: Dictionary, p: Node, h: float, accent: Color, wall: Color) -> void:
    U.box(p, Vector3(0, 0.02, 0), Vector3(6, 0.04, h * 2), Color(0.25, 0.25, 0.27), 0, false, "Road")
    var z := -h + 4
    while z < h - 4:
        U.box(p, Vector3(0, 0.05, z), Vector3(0.25, 0.02, 2.5), Color(0.9, 0.85, 0.5), 0, false, "Line")
        z += 6.0
    _building(m, p, Vector3(0, 0, 0), 14, 12, 3.4, Color(0.6, 0.55, 0.45))
    _building(m, p, Vector3(-22, 0, 12), 9, 8, 3.2, Color(0.55, 0.5, 0.4))
    _building(m, p, Vector3(22, 0, -12), 9, 8, 3.2, Color(0.55, 0.5, 0.4))
    _scatter(m, p, 8, Vector3(6, 2.6, 2.4), [Color(0.2, 0.35, 0.55), Color(0.6, 0.25, 0.2), Color(0.3, 0.45, 0.3), Color(0.7, 0.6, 0.2)], h, true, "stripes")
    _scatter(m, p, 14, Vector3(3, 1.1, 1), [Color(0.65, 0.58, 0.4)], h, true)
    _scatter(m, p, 8, Vector3(1, 1.1, 3), [Color(0.7, 0.7, 0.7)], h, true)
    _tower(m, p, Vector3(-26, 0, -14), 4.0, Color(0.5, 0.45, 0.35), Color(0.45, 0.4, 0.3), 0)
    _tower(m, p, Vector3(26, 0, 14), 4.0, Color(0.5, 0.45, 0.35), Color(0.45, 0.4, 0.3), 180)

static func _warehouse(m: Dictionary, p: Node, h: float, accent: Color, wall: Color) -> void:
    var x := -h + 10
    while x <= h - 10:
        for zz in [-12.0, 0.0, 12.0]:
            _cover(m, p, Vector3(x, 0, zz), Vector3(1.1, 7, 1.1), Color(0.5, 0.5, 0.52))
        x += 12.0
    var cont := [Color(0.8, 0.45, 0.1), Color(0.2, 0.4, 0.6), Color(0.5, 0.15, 0.15), Color(0.3, 0.5, 0.35)]
    _scatter(m, p, 10, Vector3(6, 2.6, 2.4), cont, h, true, "stripes")
    for i in 4:
        var cx := _r(-h + 8, h - 8)
        var cz := _r(-12, 12)
        U.box(p, Vector3(cx, 3.9, cz), Vector3(6, 2.6, 2.4), cont[i % 4])
        _cover(m, p, Vector3(cx, 0, cz), Vector3(6, 2.6, 2.4), cont[(i + 1) % 4])
    _scatter(m, p, 14, Vector3(1.5, 1.5, 1.5), [Color(0.6, 0.45, 0.25)], h, false)
    _scatter(m, p, 6, Vector3(8, 3, 1), [Color(0.35, 0.35, 0.4)], h, true)
    _tower(m, p, Vector3(-8, 0, -4), 3.0, Color(0.45, 0.47, 0.5), Color(0.4, 0.42, 0.45), 90)
    _tower(m, p, Vector3(8, 0, 4), 3.0, Color(0.45, 0.47, 0.5), Color(0.4, 0.42, 0.45), 270)
    U.box(p, Vector3(0, 0.02, 0), Vector3(h * 2, 0.03, 0.3), accent, 0, false, "Stripe")

static func _arena(m: Dictionary, p: Node, h: float, accent: Color, wall: Color) -> void:
    _cover(m, p, Vector3.ZERO, Vector3(2, 3.2, 16), wall)
    _cover(m, p, Vector3.ZERO, Vector3(16, 3.2, 2), wall)
    for sx in [-1.0, 1.0]:
        for sz in [-1.0, 1.0]:
            _cover(m, p, Vector3(sx * 15, 0, sz * 8), Vector3(7, 1.3, 1), accent)
    for i in [-2, -1, 1, 2]:
        _cover(m, p, Vector3(i * 9.0, 0, 17.0 if i % 2 == 0 else -17.0), Vector3(3, 1.2, 1), accent * 0.9)
    _scatter(m, p, 8, Vector3(2, 1.2, 2), [Color(0.3, 0.35, 0.4)], h, false)
    _tower(m, p, Vector3(-20, 0, -6), 3.5, Color(0.55, 0.6, 0.66), Color(0.5, 0.55, 0.6), 0)
    _tower(m, p, Vector3(20, 0, 6), 3.5, Color(0.55, 0.6, 0.66), Color(0.5, 0.55, 0.6), 180)
    for i in 6:
        U.box(p, Vector3(_r(-h + 5, h - 5), 0.02, _r(-10, 10)), Vector3(3, 0.03, 3), accent * 0.7, 0, false, "Pad")

static func _practice(m: Dictionary, p: Node, h: float, accent: Color, wall: Color) -> void:
    for sx in [-1.0, 1.0]:
        U.box(p, Vector3(sx * 12, 1.5, 0), Vector3(0.6, 3, h * 1.4), wall, 0, true, "Lane")
    for i in 4:
        _cover(m, p, Vector3(-4.0 if i % 2 == 0 else 4.0, 0, -6.0 + i * 12.0), Vector3(2.5, 1.2, 0.8), accent)
    _tower(m, p, Vector3(-20, 0, -4), 3.0, wall, wall * 0.9, 0)
