extends Node
# Round flow, economy, bot/dummy spawning for all three modes.
const PLAYER = preload("res://scripts/player.gd")
const BOT = preload("res://scripts/bot.gd")
const DUMMY = preload("res://scripts/dummy.gd")

var live := false
var state := "buy"          # buy, live, round_end, match_end
var round_no := 0
var score := [0, 0]
var money := 0
var timer := 0.0
var player
var map: Dictionary
var mode := "CS"
var cfg: Dictionary
var bots: Array = []
var kills := 0
var deaths := 0
var headshots := 0
var match_over := false
var player_won := false
var hud
var shop
var respawn_at := {}
var bot_pool: Array = []
var unlimited := false

func init(p, m: Dictionary, h, s, world: Node) -> void:
    add_to_group("match")
    player = p
    map = m
    hud = h
    shop = s
    mode = DB.mode
    cfg = DB.eco
    money = int(cfg.start_money)
    unlimited = mode == "PRACTICE"
    p.died.connect(_on_died)
    p.give(DB.weapon("pistol"))
    if mode != "CS":
        var sw := DB.weapon(str(Save.D.start_weapon))
        p.give(sw)
        if sw.slot == "primary": p.give(DB.weapon("pistol"))
        p.select(sw.id)
    if Save.D.gear.has("armor"): p.armor = 100.0
    if Save.D.gear.has("grenades"): p.grenades = 2
    if unlimited:
        money = 999999
        p.grenades = 3
        var o: Vector3 = map.spawn_a[2].origin
        for i in 10:
            var d = DUMMY.new()
            world.add_child(d)
            d.setup(o + Vector3(((i % 5) - 2) * 3.8, 0, 10.0 + i * 3.6), i % 2 == 1)
            d.died.connect(_on_died)
    else:
        for i in 5: bot_pool.append(DB.char_ids[randi() % DB.char_ids.size()])
        for i in 4: _add_bot(world, 0, "Ally %d" % (i + 1), "follow" if i == 0 else ("attack" if i % 2 == 0 else "defend"))
        for i in 5: _add_bot(world, 1, "Enemy %d" % (i + 1), "attack" if i < 3 else "defend")
    if mode == "CS":
        start_round()
    else:
        state = "live"
        live = true
        respawn_all()
        hud.message("BOT MATCH - FIRST TO %d KILLS" % int(cfg.bot_kills_to_win) if mode == "BOTS" else "PRACTICE RANGE", 3.0)

func _add_bot(world: Node, team: int, lbl: String, role: String) -> void:
    var b = BOT.new()
    world.add_child(b)
    b.setup(bot_pool[randi() % bot_pool.size()], team, lbl, DB.difficulty)
    b.role = role
    b.m = self
    b.died.connect(_on_died)
    bots.append(b)

func pick_bot_weapon() -> Dictionary:
    var n := DB.WEAPONS.size()
    var tier := clampi(round_no * 2, 2, n) if mode == "CS" else n
    return DB.WEAPONS[randi() % tier]

func respawn_all() -> void:
    var ai := 1
    var bi := 0
    player.respawn(map.spawn_a[2 if unlimited else 0])
    for b in bots:
        var xf: Transform3D
        if b.team == 0:
            xf = map.spawn_a[clampi(ai, 0, 4)]
            ai += 1
        else:
            xf = map.spawn_b[clampi(bi, 0, 4)]
            bi += 1
        b.respawn(xf, pick_bot_weapon())

func alive(team: int) -> int:
    var n := 0
    for u in get_tree().get_nodes_in_group("unit"):
        if not u.dead and u.team == team: n += 1
    return n

func start_round() -> void:
    round_no += 1
    state = "buy"
    live = false
    timer = float(cfg.buy_time)
    respawn_all()
    player.frozen = true
    shop.open(true)
    hud.message("ROUND %d - BUY PHASE" % round_no, 2.5)

func ready_pressed() -> void:
    if mode == "CS" and state == "buy": timer = 0.0
    else: shop.close()

func begin_live() -> void:
    shop.close()
    state = "live"
    live = true
    timer = float(cfg.round_time)
    player.frozen = false
    hud.message("FIGHT!", 1.5)
    Sfx.play("ui")

func end_round(winner: int) -> void:
    if state != "live": return
    state = "round_end"
    live = false
    timer = 5.0
    score[winner] += 1
    if winner == 0:
        money += int(cfg.round_win)
        Sfx.play("win")
        hud.message("ROUND WON  +$%d" % int(cfg.round_win), 3.0)
    else:
        money += int(cfg.round_loss)
        Sfx.play("lose")
        hud.message("ROUND LOST  +$%d" % int(cfg.round_loss), 3.0)
    money = mini(money, int(cfg.max_money))

func _process(delta: float) -> void:
    if match_over: return
    if mode == "CS":
        if state == "buy":
            timer -= delta
            if timer <= 0.0: begin_live()
        elif state == "live":
            timer -= delta
            var a0 := alive(0)
            var a1 := alive(1)
            if a1 == 0: end_round(0)
            elif a0 == 0: end_round(1)
            elif timer <= 0.0: end_round(0 if a0 > a1 else 1)
        elif state == "round_end":
            timer -= delta
            if timer <= 0.0:
                if score[0] >= int(cfg.rounds_to_win): end_match(true)
                elif score[1] >= int(cfg.rounds_to_win): end_match(false)
                else: start_round()
    elif mode == "BOTS":
        var now := Time.get_ticks_msec() / 1000.0
        for u in respawn_at.keys():
            if now >= respawn_at[u]:
                respawn_at.erase(u)
                _respawn(u)

func _respawn(u) -> void:
    if u == player:
        player.respawn(map.spawn_a[randi() % 5])
        shop.open(false)
    else:
        var xf: Transform3D = map.spawn_a[randi() % 5] if u.team == 0 else map.spawn_b[randi() % 5]
        u.respawn(xf, pick_bot_weapon())

func _on_died(victim, killer, head: bool) -> void:
    if match_over or victim.team == 9 and killer == null: return
    var who: String = killer.label if killer != null else "World"
    hud.feed(who + "  >  " + victim.label + ("  [HEADSHOT]" if head else ""))
    if killer != null and killer == player:
        if not unlimited: money = mini(int(cfg.max_money), money + int(cfg.kill))
        kills += 1
        if head: headshots += 1
    if victim == player:
        deaths += 1
        player.on_death()
        hud.message("YOU WERE ELIMINATED", 2.5)
        Sfx.play("lose")
    elif victim.has_method("on_death"):
        victim.on_death()
    if mode == "BOTS" and victim.team != 9:
        if killer != null and killer.team != victim.team:
            score[killer.team] += 1
            if score[killer.team] >= int(cfg.bot_kills_to_win):
                end_match(killer.team == 0)
                return
        respawn_at[victim] = Time.get_ticks_msec() / 1000.0 + float(cfg.respawn_time)

func end_match(won: bool) -> void:
    match_over = true
    live = false
    state = "match_end"
    player_won = won
    player.frozen = true
    shop.close()
    var coins := (int(cfg.coins_win) if won else int(cfg.coins_loss)) + kills * int(cfg.coins_per_kill)
    var xp := int(cfg.xp_win) if won else int(cfg.xp_loss)
    Save.D.matches += 1
    if won: Save.D.wins += 1
    Save.D.coins += coins
    Save.D.xp += xp
    commit()
    Sfx.play("win" if won else "lose")
    hud.show_end(won, "Score  %d : %d\nKills %d   Deaths %d   Headshots %d\n+%d coins    +%d XP" % [score[0], score[1], kills, deaths, headshots, coins, xp])

func commit() -> void:
    Save.D.kills += kills
    Save.D.deaths += deaths
    Save.D.headshots += headshots
    Save.D.shots += player.shots
    Save.D.hits += player.hits
    kills = 0
    deaths = 0
    headshots = 0
    player.shots = 0
    player.hits = 0
    Save.save()

func leave_match() -> void:
    if not match_over: commit()

# ---------------- economy / shop ----------------
func can_afford(c: int) -> bool:
    return unlimited or money >= c
func _spend(c: int) -> void:
    if not unlimited: money -= c
    Sfx.play("buy")
func buy(d: Dictionary) -> bool:
    var p := DB.price(d)
    if not can_afford(p): return false
    _spend(p)
    player.give(d)
    player.refresh_weapon()
    return true
func buy_armor() -> bool:
    if player.armor >= 100.0 or not can_afford(int(cfg.armor_price)): return false
    _spend(int(cfg.armor_price))
    player.armor = 100.0
    return true
func buy_grenade() -> bool:
    if player.grenades >= 3 or not can_afford(int(cfg.grenade_price)): return false
    _spend(int(cfg.grenade_price))
    player.grenades += 1
    return true
func buy_ammo() -> bool:
    if not can_afford(int(cfg.ammo_price)): return false
    _spend(int(cfg.ammo_price))
    player.refill_reserve()
    return true

func emit_noise(pos: Vector3, radius: float, t: int) -> void:
    for b in bots:
        if not b.dead and b.global_position.distance_to(pos) < radius: b.on_noise(pos, t)
