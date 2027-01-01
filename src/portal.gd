extends RefCounted
## Playgama Bridge v2 + CrazyGames SDK v3 hooks. All calls are guarded and safe off-web.

signal ad_state_changed(active: bool)
signal audio_enabled_changed(enabled: bool)
signal pause_requested()
signal resume_requested()
# Point 170: save backup clipboard bridge.
signal clipboard_ready(text: String)

var _booted: bool = false
var _web: bool = false
var _platform: String = "local"
var _ad_busy: bool = false
var _gameplay_active: bool = false
var _audio_enabled: bool = true
var _gdsignal_cb: Variant = null
var _clipboard_text: String = ""
# Point 251: bridge lifecycle audit — count each transition so main.gd can
# verify gameplay_start/stop, ad open/close, pause/resume fire exactly once.
var _gs_start_count: int = 0
var _gs_stop_count: int = 0
var _ad_open_count: int = 0
var _ad_close_count: int = 0
var _pause_count: int = 0
var _resume_count: int = 0
var _lifecycle_log: Array = []   # ring buffer of {t, event} strings
const LIFECYCLE_LOG_MAX: int = 64

func boot() -> void:
	if _booted:
		return
	_booted = true
	if not OS.has_feature("web"):
		_platform = "local"
		return
	_web = true
	var script_res: Variant = _eval("(typeof window !== 'undefined' && window.NVJS) ? window.NVJS.platform() : 'none'")
	_platform = String(script_res) if script_res != null else "web"
	if script_res == null or _platform == "none":
		_platform = "web"
	_register_callbacks()

func _register_callbacks() -> void:
	if not _web:
		return
	var window: Variant = JavaScriptBridge.get_interface("window")
	if window == null:
		return
	var nvjs: Variant = window.NVJS
	if nvjs == null:
		return
	_gdsignal_cb = JavaScriptBridge.create_callback(_on_js_signal)
	nvjs.onSignal = _gdsignal_cb

# Point 251: record a lifecycle transition for the debug audit overlay.
func _log_lifecycle(event: String) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	_lifecycle_log.append({"t": now, "e": event})
	while _lifecycle_log.size() > LIFECYCLE_LOG_MAX:
		_lifecycle_log.pop_front()

# Point 251: debug audit strings — drawn in main.gd's F3 overlay.
func get_lifecycle_debug() -> Array[String]:
	var out: Array[String] = []
	out.append("gameplay_start x%d" % [_gs_start_count])
	out.append("gameplay_stop  x%d" % [_gs_stop_count])
	out.append("ad_open      x%d" % [_ad_open_count])
	out.append("ad_close     x%d" % [_ad_close_count])
	out.append("pause        x%d" % [_pause_count])
	out.append("resume       x%d" % [_resume_count])
	if _lifecycle_log.size() > 0:
		out.append("")
		out.append("last: %s" % [String(_lifecycle_log[_lifecycle_log.size() - 1].has("e") and _lifecycle_log[_lifecycle_log.size() - 1]["e"] or "")])
	return out

func notify_ready() -> void:
	_call("notifyReady")

func gameplay_start() -> void:
	# Point 251: fire gameplay_start exactly once per session start.
	if _gameplay_active:
		return
	_gameplay_active = true
	_gs_start_count += 1
	_log_lifecycle("gameplay_start")
	_call("gameplayStart")

func gameplay_stop() -> void:
	if not _gameplay_active:
		return
	_gameplay_active = false
	_gs_stop_count += 1
	_log_lifecycle("gameplay_stop")
	_call("gameplayStop")

func show_interstitial() -> void:
	# Point 251: ad open/close each fire exactly once per transition.
	if _ad_busy:
		return
	if not _web:
		return
	_ad_busy = true
	_ad_open_count += 1
	_log_lifecycle("ad_open")
	ad_state_changed.emit(true)
	var ok: Variant = _eval("(window.NVJS && window.NVJS.showInterstitial) ? window.NVJS.showInterstitial() : 0")
	if ok == null or int(ok) == 0:
		_finish_ad()

# Point 92: rewarded revive hook. Wired only when a portal SDK exposes a rewarded
# ad; off-web / SDK-absent returns false and the game keeps playing without ads.
func show_rewarded_ad() -> bool:
	if not _web:
		return false
	var ok: Variant = _eval("(window.NVJS && window.NVJS.showRewardedAd) ? window.NVJS.showRewardedAd() : 0")
	return ok != null and int(ok) != 0

# Point 127: mobile haptics — guarded navigator.vibrate bridge; no-op off-web
# and when the bridge is absent. Desktop never vibrates.
func vibrate(millis: int) -> void:
	if not _web:
		return
	_eval("(window.navigator && window.navigator.vibrate) ? (window.navigator.vibrate(%d), 1) : 0" % [millis])

# Point 158: share score — copies seed+score to clipboard (or triggers portal share).
func share(text: String) -> void:
	if not _web:
		return
	var js_text: String = text.replace("\"", "\\\"")
	_eval("(window.NVJS && window.NVJS.share) ? window.NVJS.share(\"%s\") : 0" % [js_text])

# Point 170: save backup export / import via clipboard code string.
func clipboard_write(text: String) -> void:
	if not _web:
		return
	var js_text: String = text.replace("\"", "\\\"")
	_eval("(navigator.clipboard && navigator.clipboard.writeText) ? navigator.clipboard.writeText(\"%s\") : Promise.resolve()" % [js_text])

func clipboard_request_read() -> void:
	if not _web:
		return
	_eval("(navigator.clipboard && navigator.clipboard.readText) ? navigator.clipboard.readText().then(t => window.NVJS.onSignal(['clipboard_text', t])).catch(e => window.NVJS.onSignal(['clipboard_text', ''])) : window.NVJS.onSignal(['clipboard_text', ''])")

func clipboard_take() -> String:
	var t: String = _clipboard_text
	_clipboard_text = ""
	return t

func clipboard_ready() -> bool:
	return _clipboard_text != ""

func is_ad_busy() -> bool:
	return _ad_busy

func open_fullscreen() -> void:
	_call("openFullscreen")

func get_platform_name() -> String:
	return _platform

func _finish_ad() -> void:
	if not _ad_busy:
		return
	_ad_busy = false
	_ad_close_count += 1
	_log_lifecycle("ad_close")
	ad_state_changed.emit(false)

func _on_js_signal(args: Variant) -> void:
	var what: String = ""
	if args is Array:
		if args.size() < 1:
			return
		what = String(args[0])
	elif args is String:
		what = args
	else:
		return
	match what:
		"ad_start":
			if not _ad_busy:
				_ad_busy = true
				ad_state_changed.emit(true)
		"ad_end":
			_finish_ad()
		"pause":
			_pause_count += 1
			_log_lifecycle("pause")
			pause_requested.emit()
		"resume":
			_resume_count += 1
			_log_lifecycle("resume")
			resume_requested.emit()
		"audio_on":
			_audio_enabled = true
			audio_enabled_changed.emit(true)
		"audio_off":
			_audio_enabled = false
			audio_enabled_changed.emit(false)
		"clipboard_text":
			if args.size() >= 2:
				_clipboard_text = String(args[1])
				clipboard_ready.emit(_clipboard_text)

func _call(fn_name: String) -> void:
	if not _web:
		return
	_eval("(window.NVJS && window.NVJS.%s) ? (window.NVJS.%s(), 1) : 0" % [fn_name, fn_name])

func _eval(code: String) -> Variant:
	if not _web:
		return null
	var res: Variant = JavaScriptBridge.eval(code)
	if res is JavaScriptObject:
		return str(res)
	return res
