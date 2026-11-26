extends Node
## Integration points for an ad SDK. The debug reward succeeds asynchronously.

func show_interstitial() -> void:
	print("[Ads] Interstitial stub")


func show_rewarded(callback: Callable) -> void:
	print("[Ads] Rewarded continue stub")
	if callback.is_valid():
		callback.call_deferred(true)


func show_banner() -> void:
	print("[Ads] Banner stub")
