extends CharacterBody3D
# Base class for anything that can be shot: player, bots, practice dummies.

signal damaged(amount, attacker)
signal died(victim, killer, head)

var hp := 100.0
var max_hp := 100.0
var armor := 0.0
var team := 0
var dead := false
var label := "Unit"
var is_player := false

func take_damage(amt: float, attacker, head: bool) -> bool:
    if dead: return false
    if armor > 0.0:
        var ab := minf(armor, amt * 0.5)
        armor -= ab
        amt -= ab
    hp -= amt
    damaged.emit(amt, attacker)
    if hp <= 0.0:
        hp = 0.0
        dead = true
        died.emit(self, attacker, head)
        return true
    return false

func revive() -> void:
    dead = false
    hp = max_hp

func chest() -> Vector3:
    return global_position + Vector3(0, 1.2, 0)
