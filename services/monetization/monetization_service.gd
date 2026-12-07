class_name MonetizationService
extends RefCounted
## Provider-agnostic monetisation interface. The shipped implementation is a
## mock: no advertising or billing SDK is integrated yet (planned for Phase 8,
## AdMob / Play Billing adapters). Nothing in the UI calls this yet, so no
## placeholder ads or fake purchase buttons exist in the game.

signal rewarded_completed(reward_id: String, granted: bool)
signal purchase_completed(product_id: String, success: bool)

enum Consent { UNKNOWN, GRANTED, DENIED }

var consent: int = Consent.UNKNOWN
var online: bool = true
var policy := AdPolicy.new()


func is_available() -> bool:
	return false  # mock provider


## Rewarded ad request. Grants nothing when offline or without consent,
## mirroring how a real adapter must fail gracefully.
func request_rewarded(reward_id: String) -> void:
	var granted := online and consent == Consent.GRANTED and is_available()
	rewarded_completed.emit(reward_id, granted)


func purchase(product_id: String) -> void:
	purchase_completed.emit(product_id, false)


class MockProvider:
	extends MonetizationService
	## Test double that simulates a working provider.
	func is_available() -> bool:
		return true

	func purchase(product_id: String) -> void:
		var ok := online
		if ok and product_id == "remove_ads":
			policy.ads_removed = true
		purchase_completed.emit(product_id, ok)
