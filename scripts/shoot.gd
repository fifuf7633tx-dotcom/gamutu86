extends RefCounted
# Hit-scan shooting shared by the player and bots.

static func unit_of(c):
    if c == null: return null
    if c.has_meta("owner_unit"): return c.get_meta("owner_unit")
    if c.is_in_group("unit"): return c
    return null

static func cast_ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, owner_unit) -> Dictionary:
    var excl: Array[RID] = []
    for i in 8:
        var q := PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, excl)
        q.collide_with_areas = true
        var r: Dictionary = space.intersect_ray(q)
        if r.is_empty(): return {}
        if unit_of(r.collider) == owner_unit and owner_unit != null:
            excl.append(r.rid)
            continue
        return r
    return {}

static func spread(f: Vector3, deg: float) -> Vector3:
    if deg <= 0.001: return f
    var c := Vector2.from_angle(randf() * TAU) * tan(deg_to_rad(deg)) * sqrt(randf())
    var right := f.cross(Vector3.UP)
    if right.length_squared() < 0.0001: right = Vector3.RIGHT
    right = right.normalized()
    var up := right.cross(f)
    return (f + right * c.x + up * c.y).normalized()

static func fire(space: PhysicsDirectSpaceState3D, origin: Vector3, fwd: Vector3, w: Dictionary, owner_unit, spread_deg: float, dmg_mul: float, muzzle: Vector3) -> Dictionary:
    var out := {"hit": false, "head": false, "kill": false}
    for p in int(w.pellets):
        var dir := spread(fwd, spread_deg)
        var r := cast_ray(space, origin, origin + dir * float(w.range), owner_unit)
        if not r.is_empty():
            Fx.impact(r.position, r.normal)
            if p == 0: Fx.tracer(muzzle, r.position)
            var u = unit_of(r.collider)
            if u != null and not u.dead and u.team != owner_unit.team:
                var head: bool = r.collider.has_meta("head")
                var dist := origin.distance_to(r.position)
                var dmg: float = float(w.damage) * (2.5 if head else 1.0) * dmg_mul * (0.7 if dist > float(w.range) * 0.5 else 1.0)
                out.hit = true
                if head: out.head = true
                if u.take_damage(dmg, owner_unit, head): out.kill = true
        elif p == 0:
            Fx.tracer(muzzle, origin + dir * minf(float(w.range), 80.0))
    return out
