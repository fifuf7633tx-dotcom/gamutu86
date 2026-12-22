extends RefCounted
# Loads the rigged characters packed inside chars_N.zip (runtime glTF import) plus their thumbnails.

static var _index := {}
static var _order: Array = []
static var _cache := {}
static var _thumbs := {}
static var _tz: ZIPReader = null
static var _loaded := false

static func _ensure() -> void:
    if _loaded: return
    _loaded = true
    var txt := FileAccess.get_file_as_string("res://chars_index.json")
    var d = JSON.parse_string(txt)
    if d is Dictionary:
        for c in d.chars:
            _index[str(c.id)] = c
            _order.append(str(c.id))
    _tz = _zip("thumbs.zip")

# Opens a zip from res://; if that fails (some Android setups) copies it to user:// once and opens it there.
static func _zip(zname: String) -> ZIPReader:
    var z := ZIPReader.new()
    if z.open("res://" + zname) == OK: return z
    var up := "user://" + zname
    if not FileAccess.file_exists(up):
        var src := FileAccess.open("res://" + zname, FileAccess.READ)
        if src == null: return null
        var dst := FileAccess.open(up, FileAccess.WRITE)
        if dst == null: return null
        dst.store_buffer(src.get_buffer(src.get_length()))
        dst.close()
    if z.open(up) == OK: return z
    return null

static func ids() -> Array:
    _ensure()
    return _order

static func has(id: String) -> bool:
    _ensure()
    return _index.has(id)

static func display_name(id: String) -> String:
    _ensure()
    if _index.has(id): return str(_index[id].name)
    return ""

static func thumb(id: String) -> Texture2D:
    _ensure()
    if _thumbs.has(id): return _thumbs[id]
    if _tz == null or not _index.has(id): return null
    var bytes := _tz.read_file(id + ".jpg")
    if bytes.is_empty(): return null
    var img := Image.new()
    if img.load_jpg_from_buffer(bytes) != OK: return null
    var t := ImageTexture.create_from_image(img)
    _thumbs[id] = t
    return t

# Returns a fresh Node3D instance of the character, or null if it is not in the packs.
static func node(id: String) -> Node3D:
    _ensure()
    if not _index.has(id): return null
    if not _cache.has(id):
        var info: Dictionary = _index[id]
        var z := _zip(str(info.zip))
        if z == null: return null
        var bytes := z.read_file(str(info.file))
        z.close()
        if bytes.is_empty(): return null
        var doc := GLTFDocument.new()
        var st := GLTFState.new()
        if doc.append_from_buffer(bytes, "", st) != OK: return null
        var n = doc.generate_scene(st)
        if n == null: return null
        _cache[id] = n
    var tpl: Node3D = _cache[id]
    return tpl.duplicate() as Node3D
