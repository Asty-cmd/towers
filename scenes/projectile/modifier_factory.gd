extends RefCounted
## Simple Factory: turns a tower's stats row (game/duel_rules.gd) into the
## projectile modifiers its shots carry. Towers ask for their list here and
## never construct modifiers themselves.

const SplashModifier = preload("res://scenes/projectile/modifiers/splash_modifier.gd")
const SlowModifier = preload("res://scenes/projectile/modifiers/slow_modifier.gd")


static func for_tower(stats: Dictionary) -> Array:
	var modifiers: Array = []
	if float(stats.get("splash", 0.0)) > 0.0:
		modifiers.append(SplashModifier.new(stats.splash))
	if float(stats.get("slow", 0.0)) > 0.0:
		modifiers.append(SlowModifier.new(stats.slow))
	return modifiers
