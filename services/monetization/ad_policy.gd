class_name AdPolicy
extends RefCounted
## Pure decision logic for when an interstitial may be shown. Interstitials
## are only ever considered at natural breaks (results -> menu/replay), never
## during gameplay, gravity shifts or combos, never right after launch, and
## never after short failed attempts. Purchasing "remove ads" disables them.

var min_games_between := 3
var min_seconds_between := 240.0
var min_session_seconds := 180.0   # app must have been open this long
var min_game_seconds := 45.0       # don't punish a quick failed attempt
var ads_removed := false

var _games_since := 0
var _last_shown_s := -1.0e9


## Call when a game ends. Returns true if an interstitial may be shown now.
func on_game_finished(now_s: float, app_open_s: float, game_s: float, in_gameplay: bool) -> bool:
	_games_since += 1
	if ads_removed or in_gameplay:
		return false
	if app_open_s < min_session_seconds:
		return false
	if game_s < min_game_seconds:
		return false
	if _games_since < min_games_between:
		return false
	if now_s - _last_shown_s < min_seconds_between:
		return false
	return true


func mark_shown(now_s: float) -> void:
	_games_since = 0
	_last_shown_s = now_s


## Rewarded continues are never offered in competitive modes.
static func can_offer_rewarded_continue(config: GameModeConfig) -> bool:
	return not config.competitive
