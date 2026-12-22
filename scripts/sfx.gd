extends Node
# All audio is generated in code (original sounds, no files needed).

const SR := 22050
var clips := {}
var pool3d: Array = []
var pool2d: Array = []
var n3 := 0
var n2 := 0
var music: AudioStreamPlayer

func _gen(dur: float, f: Callable) -> AudioStreamWAV:
    var n := int(dur * SR)
    var b := PackedByteArray()
    b.resize(n * 2)
    for i in n:
        var v: float = clampf(f.call(i / float(SR)), -1.0, 1.0)
        b.encode_s16(i * 2, int(v * 30000.0))
    var w := AudioStreamWAV.new()
    w.format = AudioStreamWAV.FORMAT_16_BITS
    w.mix_rate = SR
    w.stereo = false
    w.data = b
    return w

func _tones(freqs: Array, each: float) -> AudioStreamWAV:
    return _gen(freqs.size() * each, func(t):
        var i := mini(freqs.size() - 1, int(t / each))
        var lt: float = t - i * each
        return sin(TAU * freqs[i] * lt) * exp(-lt * 5.0) * 0.6)

func _noise() -> float:
    return randf_range(-1.0, 1.0)

func _ready() -> void:
    AudioServer.add_bus()
    AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
    clips["shot"] = _gen(0.18, func(t): return _noise() * exp(-t * 38.0) * 0.8 + sin(TAU * 110.0 * t) * exp(-t * 22.0) * 0.6)
    clips["heavy"] = _gen(0.4, func(t): return _noise() * exp(-t * 16.0) * 0.8 + sin(TAU * 70.0 * t) * exp(-t * 10.0) * 0.7)
    clips["shotgun"] = _gen(0.3, func(t): return _noise() * exp(-t * 13.0) * 0.9 + sin(TAU * 90.0 * t) * exp(-t * 14.0) * 0.5)
    clips["reload"] = _gen(0.6, func(t): return (_noise() * (1.0 - t / 0.05) if t < 0.05 else 0.0) + (_noise() * (1.0 - (t - 0.35) / 0.06) * 0.8 if t > 0.35 and t < 0.41 else 0.0) + (sin(TAU * (300.0 + t * 400.0) * t) * 0.12 if t > 0.1 and t < 0.3 else 0.0))
    clips["empty"] = _gen(0.05, func(t): return _noise() * exp(-t * 90.0) * 0.5)
    clips["hit"] = _gen(0.07, func(t): return sin(TAU * 900.0 * t) * exp(-t * 50.0) * 0.6)
    clips["head"] = _gen(0.14, func(t): return (sin(TAU * 1500.0 * t) + sin(TAU * 2200.0 * t)) * exp(-t * 30.0) * 0.4)
    clips["step"] = _gen(0.09, func(t): return _noise() * exp(-t * 55.0) * 0.35 + sin(TAU * 80.0 * t) * exp(-t * 30.0) * 0.3)
    clips["boom"] = _gen(0.8, func(t): return _noise() * exp(-t * 6.0) * 0.9 + sin(TAU * 45.0 * t) * exp(-t * 5.0) * 0.8)
    clips["ui"] = _gen(0.05, func(t): return sin(TAU * 700.0 * t) * exp(-t * 60.0) * 0.5)
    clips["buy"] = _tones([660.0, 880.0], 0.08)
    clips["win"] = _tones([523.0, 659.0, 784.0, 1047.0], 0.16)
    clips["lose"] = _tones([392.0, 349.0, 330.0, 262.0], 0.2)
    var beat := 60.0 / 96.0
    var bass := [55.0, 55.0, 65.4, 49.0]
    var arp := [220.0, 261.6, 329.6, 261.6, 220.0, 329.6, 392.0, 329.6]
    var m := _gen(beat * 8.0, func(t):
        var bar := int(t / (beat * 2.0)) % 4
        var bt := fmod(t, beat)
        var step := int(t / (beat * 0.5)) % 8
        var st := fmod(t, beat * 0.5)
        return sin(TAU * bass[bar] * t) * 0.22 * (0.6 + 0.4 * exp(-bt * 4.0)) + sin(TAU * arp[step] * t) * exp(-st * 7.0) * 0.12)
    m.loop_mode = AudioStreamWAV.LOOP_FORWARD
    m.loop_begin = 0
    m.loop_end = int(beat * 8.0 * SR)
    music = AudioStreamPlayer.new()
    music.stream = m
    music.bus = "Music"
    add_child(music)
    for i in 12:
        var p := AudioStreamPlayer3D.new()
        p.max_distance = 70.0
        p.unit_size = 8.0
        add_child(p)
        pool3d.append(p)
    for i in 4:
        var p2 := AudioStreamPlayer.new()
        add_child(p2)
        pool2d.append(p2)

func update_volumes() -> void:
    if AudioServer.bus_count < 2: return
    AudioServer.set_bus_volume_db(1, linear_to_db(maxf(0.001, float(Save.D.music) * 0.6)))

func play_music() -> void:
    update_volumes()
    if music and not music.playing: music.play()

func play(n: String, pos = null, vol := 1.0, pitch := 1.0) -> void:
    if not clips.has(n): return
    var v: float = linear_to_db(maxf(0.001, vol * float(Save.D.sfx)))
    if pos != null:
        var p: AudioStreamPlayer3D = pool3d[n3 % pool3d.size()]
        n3 += 1
        p.stream = clips[n]
        p.volume_db = v
        p.pitch_scale = pitch
        p.global_position = pos
        p.play()
    else:
        var p2: AudioStreamPlayer = pool2d[n2 % pool2d.size()]
        n2 += 1
        p2.stream = clips[n]
        p2.volume_db = v
        p2.pitch_scale = pitch
        p2.play()
