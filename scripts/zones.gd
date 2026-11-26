extends RefCounted
## Milestones are indexed in the same order as the zone art and palettes.

const STARTS := [0, 50, 120, 200, 300, 340, 380, 420, 460, 500]
const NAMES := ["SKYPORT CITY", "SKY", "STRATOSPHERE", "SPACE", "MARS", "JUPITER", "SATURN", "URANUS", "NEPTUNE", "NEBULA"]
const NEBULA := 9
const NEBULA_PERIOD := 60

static func at_score(score: int) -> int:
	for i in range(STARTS.size() - 1, 0, -1):
		if score >= STARTS[i]:
			return i
	return 0


static func height_km(score: int) -> float:
	var blocks := float(score)
	return 0.32 * blocks + 0.0048 * blocks * blocks


static func progress(zone: int, score: int) -> float:
	if zone >= NEBULA:
		return float(posmod(score - STARTS[NEBULA], NEBULA_PERIOD)) / float(NEBULA_PERIOD)
	return clampf(inverse_lerp(STARTS[zone], STARTS[zone + 1], score), 0.0, 1.0)
