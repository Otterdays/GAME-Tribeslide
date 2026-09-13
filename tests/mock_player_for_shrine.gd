extends Node3D
# minimal mock for shrine tests if runner wants to load it
var health: float = 70.0
var healed_amount := 0.0
func heal(a): health = min(100.0, health + a); healed_amount = a
