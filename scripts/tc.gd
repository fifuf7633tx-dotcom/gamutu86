extends Node
# Shared touch-control state written by the HUD, read by the player.
var move := Vector2.ZERO
var look := Vector2.ZERO
var held := {}
var pressed := {}

func down(k: String) -> void:
    held[k] = true
    pressed[k] = true
func up(k: String) -> void:
    held.erase(k)
func is_held(k: String) -> bool:
    return held.has(k)
func take(k: String) -> bool:
    return pressed.erase(k)
func end_frame() -> void:
    pressed.clear()
    look = Vector2.ZERO
func reset() -> void:
    held.clear(); pressed.clear(); move = Vector2.ZERO; look = Vector2.ZERO
