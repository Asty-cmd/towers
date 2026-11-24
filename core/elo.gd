class_name Elo
extends RefCounted
## Pure ELO math shared by the menu preview and the saved match result.


## score: 1.0 win, 0.5 draw, 0.0 loss.
static func after_result(player_elo: int, opponent_elo: int, score: float, k: int = 32, min_elo: int = 100) -> int:
	var current := maxi(min_elo, player_elo)
	var expected := 1.0 / (1.0 + pow(10.0, float(opponent_elo - current) / 400.0))
	var result := clampf(score, 0.0, 1.0)
	var change := roundi(k * (result - expected))
	# Integer rounding must not create an effective upper rating limit.
	if result == 1.0:
		change = maxi(1, change)
	elif result == 0.0:
		change = mini(-1, change)
	return maxi(min_elo, current + change)


static func score_for(winner: int, team: int) -> float:
	if winner == team:
		return 1.0
	if winner == Team.other(team):
		return 0.0
	return 0.5
