extends RefCounted
# Procedurally drawn white icons (tinted by the UI). No image files needed.
const N := 64
static var _cache := {}

static func get_icon(n: String) -> Texture2D:
    if _cache.has(n): return _cache[n]
    var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
    _paint(img, n)
    img.generate_mipmaps()
    var t := ImageTexture.create_from_image(img)
    _cache[n] = t
    return t

# ---------- primitives ----------
static func _put(img: Image, x: int, y: int, a: float) -> void:
    if x < 0 or y < 0 or x >= N or y >= N or a <= 0.0: return
    var c := img.get_pixel(x, y)
    if a > c.a: img.set_pixel(x, y, Color(1, 1, 1, a))

static func _circle(img: Image, cx: float, cy: float, r: float) -> void:
    for y in range(maxi(0, int(cy - r - 1)), mini(N, int(cy + r + 2))):
        for x in range(maxi(0, int(cx - r - 1)), mini(N, int(cx + r + 2))):
            var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
            _put(img, x, y, clampf(r - d + 0.5, 0.0, 1.0))

static func _cut(img: Image, cx: float, cy: float, r: float) -> void:
    for y in range(maxi(0, int(cy - r - 1)), mini(N, int(cy + r + 2))):
        for x in range(maxi(0, int(cx - r - 1)), mini(N, int(cx + r + 2))):
            var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
            var cov := clampf(r - d + 0.5, 0.0, 1.0)
            if cov > 0.0:
                var c := img.get_pixel(x, y)
                c.a = c.a * (1.0 - cov)
                img.set_pixel(x, y, c)

static func _arc(img: Image, cx: float, cy: float, r: float, w: float, a0: float, a1: float) -> void:
    for y in range(maxi(0, int(cy - r - w)), mini(N, int(cy + r + w + 1))):
        for x in range(maxi(0, int(cx - r - w)), mini(N, int(cx + r + w + 1))):
            var dv := Vector2(x + 0.5 - cx, y + 0.5 - cy)
            var ang := fposmod(atan2(dv.y, dv.x), TAU)
            if ang < a0 or ang > a1: continue
            _put(img, x, y, clampf(w * 0.5 - absf(dv.length() - r) + 0.5, 0.0, 1.0))

static func _ring(img: Image, cx: float, cy: float, r: float, w: float) -> void:
    _arc(img, cx, cy, r, w, 0.0, TAU)

static func _rect(img: Image, x0: float, y0: float, x1: float, y1: float) -> void:
    for y in range(maxi(0, int(y0 - 1)), mini(N, int(y1 + 2))):
        for x in range(maxi(0, int(x0 - 1)), mini(N, int(x1 + 2))):
            var fx := x + 0.5
            var fy := y + 0.5
            var m := minf(minf(fx - x0, x1 - fx), minf(fy - y0, y1 - fy))
            _put(img, x, y, clampf(m + 0.5, 0.0, 1.0))

static func _seg(img: Image, a: Vector2, b: Vector2, w: float) -> void:
    var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(w, w)
    var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(w, w)
    var ab := b - a
    var len2 := maxf(ab.length_squared(), 0.0001)
    for y in range(maxi(0, int(lo.y)), mini(N, int(hi.y) + 1)):
        for x in range(maxi(0, int(lo.x)), mini(N, int(hi.x) + 1)):
            var p := Vector2(x + 0.5, y + 0.5)
            var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
            var d := (p - (a + ab * t)).length()
            _put(img, x, y, clampf(w * 0.5 - d + 0.5, 0.0, 1.0))

static func _poly(img: Image, pts: PackedVector2Array) -> void:
    var lo := Vector2(1000, 1000)
    var hi := Vector2(-1000, -1000)
    for p in pts:
        lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
        hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
    for y in range(maxi(0, int(lo.y)), mini(N, int(hi.y) + 1)):
        for x in range(maxi(0, int(lo.x)), mini(N, int(hi.x) + 1)):
            if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pts): _put(img, x, y, 1.0)

# ---------- the icons ----------
static func _paint(img: Image, n: String) -> void:
    match n:
        "play":
            _poly(img, PackedVector2Array([Vector2(20, 12), Vector2(52, 32), Vector2(20, 52)]))
        "person":
            _circle(img, 32, 19, 11)
            _poly(img, PackedVector2Array([Vector2(14, 58), Vector2(16, 40), Vector2(25, 33), Vector2(39, 33), Vector2(48, 40), Vector2(50, 58)]))
        "bag":
            _rect(img, 12, 26, 52, 58)
            _arc(img, 32, 26, 10, 5, PI, TAU)
            _cut(img, 32, 40, 4)
        "gun":
            _rect(img, 6, 20, 52, 32)
            _poly(img, PackedVector2Array([Vector2(16, 32), Vector2(30, 32), Vector2(27, 54), Vector2(14, 54)]))
            _rect(img, 50, 22, 60, 26)
        "gear":
            _ring(img, 32, 32, 14, 9)
            for i in 8:
                var d := Vector2.from_angle(i * TAU / 8.0)
                _seg(img, Vector2(32, 32) + d * 15.0, Vector2(32, 32) + d * 26.0, 9)
        "exit":
            _rect(img, 8, 8, 12, 56)
            _rect(img, 8, 8, 32, 12)
            _rect(img, 8, 52, 32, 56)
            _seg(img, Vector2(24, 32), Vector2(48, 32), 6)
            _poly(img, PackedVector2Array([Vector2(44, 20), Vector2(60, 32), Vector2(44, 44)]))
        "pause":
            _rect(img, 16, 12, 28, 52)
            _rect(img, 36, 12, 48, 52)
        "camera":
            _rect(img, 6, 20, 58, 54)
            _rect(img, 22, 12, 42, 22)
            _cut(img, 32, 37, 12)
            _circle(img, 32, 37, 7)
        "cart":
            _seg(img, Vector2(6, 12), Vector2(15, 12), 5)
            _seg(img, Vector2(15, 12), Vector2(21, 42), 5)
            _poly(img, PackedVector2Array([Vector2(17, 20), Vector2(58, 20), Vector2(51, 38), Vector2(22, 38)]))
            _seg(img, Vector2(21, 42), Vector2(52, 42), 4)
            _circle(img, 26, 52, 5)
            _circle(img, 47, 52, 5)
        "reload":
            _arc(img, 32, 34, 18, 7, 0.6, TAU - 0.2)
            _poly(img, PackedVector2Array([Vector2(46, 6), Vector2(58, 24), Vector2(36, 24)]))
        "crouch":
            _seg(img, Vector2(14, 18), Vector2(32, 36), 8)
            _seg(img, Vector2(50, 18), Vector2(32, 36), 8)
            _seg(img, Vector2(14, 36), Vector2(32, 54), 8)
            _seg(img, Vector2(50, 36), Vector2(32, 54), 8)
        "jump":
            _seg(img, Vector2(32, 56), Vector2(32, 26), 9)
            _poly(img, PackedVector2Array([Vector2(12, 32), Vector2(32, 8), Vector2(52, 32)]))
        "grenade":
            _circle(img, 32, 38, 18)
            _rect(img, 27, 8, 38, 22)
            _seg(img, Vector2(37, 12), Vector2(52, 8), 5)
            _cut(img, 25, 33, 4)
        "aim":
            _ring(img, 32, 32, 19, 4)
            _seg(img, Vector2(32, 4), Vector2(32, 22), 4)
            _seg(img, Vector2(32, 42), Vector2(32, 60), 4)
            _seg(img, Vector2(4, 32), Vector2(22, 32), 4)
            _seg(img, Vector2(42, 32), Vector2(60, 32), 4)
            _circle(img, 32, 32, 3)
        "fire":
            _circle(img, 32, 20, 9)
            _rect(img, 23, 20, 41, 50)
            _rect(img, 20, 50, 44, 58)
            _poly(img, PackedVector2Array([Vector2(32, 2), Vector2(24, 14), Vector2(40, 14)]))
        "swap":
            _seg(img, Vector2(8, 22), Vector2(46, 22), 5)
            _poly(img, PackedVector2Array([Vector2(42, 10), Vector2(58, 22), Vector2(42, 34)]))
            _seg(img, Vector2(18, 44), Vector2(56, 44), 5)
            _poly(img, PackedVector2Array([Vector2(22, 32), Vector2(6, 44), Vector2(22, 56)]))
        "shield":
            _poly(img, PackedVector2Array([Vector2(32, 5), Vector2(55, 13), Vector2(52, 38), Vector2(32, 59), Vector2(12, 38), Vector2(9, 13)]))
        "ammo":
            for bx in [16.0, 32.0, 48.0]:
                _rect(img, bx - 5, 28, bx + 5, 54)
                _circle(img, bx, 28, 5)
        "coin":
            _ring(img, 32, 32, 20, 6)
            _circle(img, 32, 32, 8)
        "map":
            _poly(img, PackedVector2Array([Vector2(6, 16), Vector2(22, 11), Vector2(22, 50), Vector2(6, 55)]))
            _poly(img, PackedVector2Array([Vector2(25, 11), Vector2(39, 16), Vector2(39, 55), Vector2(25, 50)]))
            _poly(img, PackedVector2Array([Vector2(42, 16), Vector2(58, 11), Vector2(58, 50), Vector2(42, 55)]))
        "star":
            var pts := PackedVector2Array()
            for i in 10:
                var rr := 27.0 if i % 2 == 0 else 11.0
                pts.append(Vector2(32, 34) + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * rr)
            _poly(img, pts)
        "check":
            _seg(img, Vector2(12, 34), Vector2(26, 48), 8)
            _seg(img, Vector2(26, 48), Vector2(54, 16), 8)
        "heart":
            _circle(img, 22, 24, 12)
            _circle(img, 42, 24, 12)
            _poly(img, PackedVector2Array([Vector2(11, 28), Vector2(53, 28), Vector2(32, 56)]))
        _:
            _circle(img, 32, 32, 16)
