extends RefCounted
## Shared, side-effect-free payout rules for the SHIFTS desk preview and the live station.
## Duty modifiers scale credits only; clinical XP and assessment thresholds are untouched.

const MIN_MULTIPLIER := 1.0
const MAX_MULTIPLIER := 2.0


static func normalize_multiplier(value: float) -> float:
	if not is_finite(value):
		return MIN_MULTIPLIER
	return clampf(value, MIN_MULTIPLIER, MAX_MULTIPLIER)


static func calculate_payout(base_credits: int, multiplier: float) -> int:
	return maxi(0, roundi(float(maxi(0, base_credits)) * normalize_multiplier(multiplier)))
