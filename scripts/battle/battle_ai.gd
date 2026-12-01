extends RefCounted
## Simple utility AI used by enemies (and by the player side when Auto is on).
## Scores every reachable cell + action pair and picks the best one.

const Grid = preload("res://scripts/battle/battle_grid.gd")


static func plan(battle, u, can_move: bool = true, can_act: bool = true) -> Dictionary:
	var other: String = battle.other_team(u.team)
	var foes: Array = battle.alive_units(other)
	var best := {"score": -INF, "move_to": u.cell, "action": "", "target": u.cell}
	if foes.is_empty():
		return best

	var reach: Dictionary = {u.cell: 0}
	if can_move:
		reach = battle.grid.reachable(u.cell, u.get_move(), battle.cells_of_team(other), battle.cells_of_all())
	var foe_cells: Array = foes.map(func(f): return f.cell)
	var dist_map: Dictionary = battle.grid.distance_map(foe_cells, {})
	var keeps_distance: bool = u.range_min >= 2 or u.job_name == "Healer"

	for cell in reach.keys():
		var nearest := _nearest_distance(cell, foes)
		var pos_score := 0.0
		if keeps_distance:
			pos_score = -absf(nearest - 3.0) * 1.5
		else:
			pos_score = -float(dist_map.get(cell, 99))
		pos_score -= reach[cell] * 0.05
		_consider(best, pos_score, cell, "", cell)

		if not can_act:
			continue
		for action in battle.available_actions(u):
			for t_cell in battle.action_targets(u, action, cell):
				var s := _score_action(battle, u, action, cell, t_cell, foes)
				if s <= 0.0:
					continue
				_consider(best, 100.0 + s + pos_score * 0.3, cell, action, t_cell)
	return best


static func _score_action(battle, u, action: String, from_cell: Vector2i, t_cell: Vector2i, foes: Array) -> float:
	var target = u if t_cell == from_cell else battle.unit_at(t_cell)
	if target == null:
		return 0.0
	if action == "attack":
		return _damage_score(battle, u, target, 1.0)
	var sk: Dictionary = battle.skill_of(u, action)
	match sk["type"]:
		"damage":
			return _damage_score(battle, u, target, sk["power"]) + 2.0
		"pin":
			return _damage_score(battle, u, target, sk["power"]) + 4.0
		"drain":
			var dmg: int = battle.expected_damage(u, target, sk["power"])
			var heal := minf(dmg * 0.5, u.max_hp - u.hp)
			return _damage_score(battle, u, target, sk["power"]) + heal * 0.6 + 1.0
		"heal":
			var missing: int = target.max_hp - target.hp
			if missing < target.max_hp * 0.25:
				return 0.0
			return minf(battle.calc_heal(u, sk["power"], sk.get("flat", 0)), missing) * 1.5
		"guard":
			for f in foes:
				if Grid.distance(f.cell, from_cell) <= 3:
					return 8.0
			return 0.0
	return 0.0


static func _damage_score(battle, u, target, power: float) -> float:
	var dmg: int = battle.expected_damage(u, target, power)
	var score := float(dmg)
	if dmg >= target.hp:
		score += 30.0
	score += (1.0 - float(target.hp) / float(target.max_hp)) * 5.0
	if u.team == "enemy" and target.job_name == "Healer":
		score += 3.0 # the Drowned go for whoever keeps the crew standing
	return score


static func _nearest_distance(cell: Vector2i, foes: Array) -> float:
	var best := 999
	for f in foes:
		best = mini(best, Grid.distance(cell, f.cell))
	return float(best)


static func _consider(best: Dictionary, score: float, cell: Vector2i, action: String, target: Vector2i) -> void:
	if score > best["score"]:
		best["score"] = score
		best["move_to"] = cell
		best["action"] = action
		best["target"] = target
