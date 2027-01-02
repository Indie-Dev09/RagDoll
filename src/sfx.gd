extends Node
class_name NVGameAudio
## RAGDOLL RICOCHET — synthesized SFX + music.
## No audio files/assets. Builds 16-bit mono AudioStreamWAV buffers at boot (22050 Hz).
## Pooled ~14 AudioStreamPlayers, round-robin, ~28 ms throttle per sound name.
## Safe under headless/dummy audio driver: creates nodes/resources only, never crashes.

const MIX_RATE: int = 22050
const MUSIC_RATE: int = 11025
const POOL_SIZE: int = 14
const THROTTLE: float = 0.028  # seconds between repeats of the same sound name

var _players: Array = []
var _player_idx: int = 0
var _last_play: Dictionary = {}
var _streams: Dictionary = {}
var _music_player: AudioStreamPlayer2D = null
var _music_player_b: AudioStreamPlayer2D = null   # second player for crossfaded music loops
var _music_stream: AudioStreamWAV = null
var _music_playing: bool = false
var _music_intensity: float = 0.5
# Point 255: -12 dB music duck applied while a portal/rewarded ad is active.
var _music_duck_db: float = 0.0
var _muted: bool = false
var _wind_player: AudioStreamPlayer2D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
# Point 215: crossfaded music loops (30-45s). State for the active crossfade.
var _music_crossfade_t: float = 0.0
var _music_crossfade_duration: float = 0.0
var _music_crossfade_from: AudioStreamPlayer2D = null
var _music_crossfade_to: AudioStreamPlayer2D = null

func _ready() -> void:
	_rng.randomize()
	_make_pool()

func _process(delta: float) -> void:
	# Point 215: interpolate a music crossfade between the two loop players.
	if _music_crossfade_duration > 0.0 and _music_crossfade_from != null and _music_crossfade_to != null:
		_music_crossfade_t = min(_music_crossfade_t + delta, _music_crossfade_duration)
		var t: float = _music_crossfade_t / max(_music_crossfade_duration, 0.001)
		# Equal-power-ish linear crossfade: out fades to -60 dB, in fades to -14 dB.
		var out_db: float = lerp(-14.0, -60.0, t)
		var in_db: float = lerp(-60.0, -14.0, t)
		_music_crossfade_from.volume_db = out_db
		_music_crossfade_to.volume_db = in_db
		if _music_crossfade_t >= _music_crossfade_duration:
			_music_crossfade_from.stop()
			_music_crossfade_from.volume_db = -14.0
			_music_player = _music_crossfade_to
			_music_crossfade_from = null
			_music_crossfade_to = null
			_music_crossfade_duration = 0.0
			_music_crossfade_t = 0.0

# Build the heavy audio buffers (streams + music) lazily after the title screen,
# so startup memory stays low. Called from main.gd before the first run starts.
func init() -> void:
	_build_streams()
	_build_music()

func _make_pool() -> void:
	for _ in range(POOL_SIZE):
		var pl: AudioStreamPlayer2D = AudioStreamPlayer2D.new()
		add_child(pl)
		_players.append(pl)
	# Dedicated looped player for the wind-rush ambience during flight.
	var wind: AudioStreamPlayer2D = AudioStreamPlayer2D.new()
	wind.loop = true
	add_child(wind)
	_wind_player = wind

func _next_player() -> AudioStreamPlayer2D:
	_player_idx = (_player_idx + 1) % POOL_SIZE
	return _players[_player_idx]

func _stream(rate: int, duration: float, gen: Callable) -> AudioStreamWAV:
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	var n: int = int(rate * duration)
	# Pass 1: find peak without storing samples (avoids a large intermediate Variant Array).
	var peak: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(rate)
		peak = max(peak, abs(float(gen.callv([t]))))
	var gain: float = 0.9 / peak if peak > 0.0 else 1.0
	# Pass 2: encode directly to PackedByteArray (no raw/pcm Variant Arrays).
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / float(rate)
		var v: float = float(gen.callv([t]))
		var s: int
		if peak > 0.0:
			s = clampi(int(v * gain * 32767.0), -32768, 32767)
		else:
			s = clampi(int(v * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 255
		pcm[i * 2 + 1] = (s >> 8) & 255
	stream.data = pcm
	return stream

func _sin(t: float, f: float) -> float:
	return sin(t * f * TAU)

func _env(t: float, dur: float, decay: float) -> float:
	var a: float = 1.0
	if dur > 0.0:
		a = 1.0 - clampf(t / dur, 0.0, 1.0)
	if decay > 0.0:
		a = a * exp(-t * decay)
	return clampf(a, 0.0, 1.0)

func _play_stream(stream: AudioStreamWAV, pitch: float, volume_db: float) -> void:
	if _muted or stream == null:
		return
	var pl: AudioStreamPlayer2D = _next_player()
	pl.stream = stream
	pl.pitch_scale = pitch
	pl.volume_db = volume_db
	pl.play()

func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if _muted:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	var last: float = float(_last_play.get(sound, -999.0))
	if now - last < THROTTLE:
		return
	_last_play[sound] = now
	var stream: Variant = _streams.get(sound)
	if stream == null:
		return  # unknown names ignored
	_play_stream(stream, pitch, volume_db)

func set_muted(muted: bool) -> void:
	_muted = bool(muted)
	if _muted and _music_playing:
		set_music_playing(false)
	if _muted and _wind_player != null:
		_wind_player.stop()

func is_muted() -> bool:
	return _muted

func set_music_playing(playing: bool) -> void:
	if _muted:
		playing = false
	if _music_player == null:
		return
	if playing and not _music_playing:
		if _music_stream != null:
			_music_player.stream = _music_stream
		_music_player.play()
		_music_playing = true
	elif not playing and _music_playing:
		_music_player.stop()
		_music_playing = false

func set_music_intensity(intensity: float) -> void:
	_music_intensity = clampf(float(intensity), 0.0, 1.0)
	var base_db: float = -14.0 + _music_intensity * 6.0 + _music_duck_db
	if _music_player != null:
		_music_player.pitch_scale = 1.0 + _music_intensity * 0.05
		_music_player.volume_db = base_db
	if _music_player_b != null:
		_music_player_b.pitch_scale = 1.0 + _music_intensity * 0.05
		_music_player_b.volume_db = base_db
	# Point 274: derive layer tier from intensity so the music layer
	# follows the combo energy (calm/drums/full with 0.5 s crossfade).
	var _tier: int = 0
	if _music_intensity >= 0.66:
		_tier = 2
	elif _music_intensity >= 0.33:
		_tier = 1
	set_music_layer(_tier)

# Point 255: duck music -12 dB while a portal/rewarded ad is active and
# restore the normal level when it ends. Mute state is left untouched.
func set_music_ducking(ducking: bool) -> void:
	_music_duck_db = -12.0 if bool(ducking) else 0.0
	var base_db: float = -14.0 + _music_intensity * 6.0 + _music_duck_db
	if _music_player != null:
		_music_player.volume_db = base_db
	if _music_player_b != null:
		_music_player_b.volume_db = base_db

# Point 215: crossfade the music loop to a new stream over `duration` seconds.
func crossfade_to(stream: AudioStreamWAV, duration: float = 1.5) -> void:
	if _music_player_b == null:
		return
	if _music_crossfade_duration > 0.0:
		# A crossfade is already in flight; retarget the destination player.
		_music_player_b.stream = stream
		_music_player_b.volume_db = -60.0
		_music_player_b.play()
		return
	_music_player_b.stream = stream
	_music_player_b.volume_db = -60.0
	_music_player_b.play()
	_music_crossfade_from = _music_player
	_music_crossfade_to = _music_player_b
	_music_crossfade_t = 0.0
	_music_crossfade_duration = max(duration, 0.001)

# Wind-rush ambience: breathe during flight, pitch and volume climb with speed.
func wind_rush(active: bool, speed: float) -> void:
	if _wind_player == null:
		return
	if _muted:
		_wind_player.stop()
		return
	var s: float = clampf(speed, 0.0, 1200.0)
	if active:
		if _wind_player.stream != _streams.get("wind_rush"):
			_wind_player.stream = _streams.get("wind_rush")
		_wind_player.pitch_scale = clampf(0.7 + s / 1500.0, 0.5, 1.6)
		_wind_player.volume_db = clampf(-26.0 + s / 70.0, -30.0, -8.0)
		if not _wind_player.playing:
			_wind_player.play()
	else:
		_wind_player.stop()

func _build_streams() -> void:
	_streams = {}
	_streams["launch"] = _stream(MIX_RATE, 0.3, func(t):
		var f: float = 220.0 * exp(-t * 5.0) + 40.0
		return _sin(t, f) * _env(t, 0.3, 12.0)
	)
	_streams["pull"] = _stream(MIX_RATE, 0.05, func(t):
		return _rng.randf_range(-1.0, 1.0) * _env(t, 0.05, 40.0)
	)
	# Point 185: near-miss whoosh — fast rising noise burst.
	_streams["whoosh"] = _stream(MIX_RATE, 0.35, func(t):
		var f: float = 300.0 + (1800.0 - 300.0) * clampf(t / 0.35, 0.0, 1.0)
		var n: float = _rng.randf_range(-1.0, 1.0)
		return (_sin(t, f) * 0.5 + n * 0.5) * _env(t, 0.35, 18.0)
	)
	_streams["bounce_soft"] = _stream(MIX_RATE, 0.18, func(t):
		return (_sin(t, 120.0) + 0.5 * _sin(t, 240.0)) * _env(t, 0.18, 20.0)
	)
	_streams["bounce_hard"] = _stream(MIX_RATE, 0.5, func(t):
		return (_sin(t, 160.0) + 0.7 * _sin(t, 320.0) + 0.3 * _sin(t, 480.0)) * _env(t, 0.5, 8.0)
	)
	_streams["saw"] = _stream(MIX_RATE, 0.55, func(t):
		var s: float = 0.0
		for h in range(1, 6):
			s += _sin(t, 150.0 * float(h)) / float(h)
		return s * _env(t, 0.55, 6.0)
	)
	_streams["spike"] = _stream(MIX_RATE, 0.2, func(t):
		return (_sin(t, 900.0) + _sin(t, 1400.0)) * _env(t, 0.2, 25.0)
	)
	_streams["cannon"] = _stream(MIX_RATE, 0.7, func(t):
		var f: float = 70.0 * exp(-t * 2.0) + 35.0
		var n: float = _rng.randf_range(-1.0, 1.0)
		return (_sin(t, f) * 0.6 + n * 0.4) * _env(t, 0.7, 10.0)
	)
	_streams["crusher"] = _stream(MIX_RATE, 0.5, func(t):
		return (_sin(t, 110.0) + 0.5 * _rng.randf_range(-1.0, 1.0)) * _env(t, 0.5, 14.0)
	)
	_streams["laser"] = _stream(MIX_RATE, 0.25, func(t):
		return _sin(t, 900.0) * (0.7 + 0.3 * _sin(t, 12.0)) * _env(t, 0.25, 30.0)
	)
	_streams["fan"] = _stream(MIX_RATE, 1.0, func(t):
		var n: float = _rng.randf_range(-1.0, 1.0)
		return (_sin(t, 70.0) * 0.3 + n * 0.5) * _env(t, 1.0, 2.0)
	)
	_streams["spring"] = _stream(MIX_RATE, 0.35, func(t):
		var f: float = 140.0 + (520.0 - 140.0) * clampf(t / 0.35, 0.0, 1.0)
		return _sin(t, f) * _env(t, 0.35, 15.0)
	)
	_streams["coin"] = _stream(MIX_RATE, 0.14, func(t):
		return (_sin(t, 1100.0) + _sin(t, 1650.0)) * _env(t, 0.14, 35.0)
	)
	_streams["gem"] = _stream(MIX_RATE, 0.7, func(t):
		var notes: Array = [1200.0, 1600.0, 2100.0]
		var idx: int = int(t * 3.0) % notes.size()
		return _sin(t, notes[idx]) * _env(t, 0.7, 3.0)
	)
	_streams["portal"] = _stream(MIX_RATE, 0.9, func(t):
		var f: float = 400.0 + (1300.0 - 400.0) * clampf(t / 0.9, 0.0, 1.0)
		return _sin(t, f) * _env(t, 0.9, 5.0)
	)
	_streams["style_up"] = _stream(MIX_RATE, 0.16, func(t):
		var f: float = 600.0 + (1300.0 - 600.0) * clampf(t / 0.16, 0.0, 1.0)
		return _sin(t, f) * _env(t, 0.16, 40.0)
	)
	_streams["card_pick"] = _stream(MIX_RATE, 0.1, func(t):
		return (_sin(t, 700.0) + _rng.randf_range(-0.5, 0.5)) * _env(t, 0.1, 50.0)
	)
	_streams["card_hover"] = _stream(MIX_RATE, 0.05, func(t):
		return _sin(t, 900.0) * _env(t, 0.05, 60.0)
	)
	_streams["click"] = _stream(MIX_RATE, 0.06, func(t):
		return (_rng.randf_range(-1.0, 1.0) * 0.7 + _sin(t, 1500.0) * 0.3) * _env(t, 0.06, 70.0)
	)
	_streams["wipeout"] = _stream(MIX_RATE, 1.1, func(t):
		var f: float = 420.0 * exp(-t * 2.2) + 70.0
		return _sin(t, f) * _env(t, 1.1, 4.0)
	)
	_streams["win"] = _stream(MIX_RATE, 1.3, func(t):
		var notes: Array = [330.0, 415.0, 494.0, 660.0]
		var idx: int = int(t * 4.0) % notes.size()
		return _sin(t, notes[idx]) * _env(t, 0.25, 2.0) * (0.7 + 0.3 * _sin(t, 4.0))
	)
	_streams["new_best"] = _stream(MIX_RATE, 0.9, func(t):
		var f: float = 550.0 + (1100.0 - 550.0) * clampf(t / 0.9, 0.0, 1.0)
		return (_sin(t, f) + 0.5 * _sin(t, f * 1.5)) * _env(t, 0.9, 4.0)
	)
	_streams["achievement"] = _stream(MIX_RATE, 0.65, func(t):
		return (_sin(t, 880.0) + _sin(t, 1175.0)) * _env(t, 0.65, 6.0)
	)
	_streams["pity"] = _stream(MIX_RATE, 0.4, func(t):
		var f: float = 130.0 if t < 0.2 else 110.0
		return _sin(t, f) * _env(t, 0.4, 15.0)
	)
	_streams["helmet"] = _stream(MIX_RATE, 0.12, func(t):
		return (_sin(t, 600.0) + _rng.randf_range(-0.4, 0.4)) * _env(t, 0.12, 45.0)
	)
	# Point 246: combo timer tick — short bright click, plays once per second
	# while the combo meter is in its last second.
	_streams["tick"] = _stream(MIX_RATE, 0.05, func(t):
		return (_sin(t, 2400.0) * 0.7 + _sin(t, 3600.0) * 0.5) * _env(t, 0.05, 80.0)
	)
	# Wind-rush ambience: breathy noise loop, pitched up with speed.
	_streams["wind_rush"] = _stream(MIX_RATE, 1.0, func(t):
		var n: float = _rng.randf_range(-1.0, 1.0)
		return (n * 0.30 + _sin(t, 90.0) * 0.06)
	)
	# Point 275: pad boing — round sine boing for pad bounces.
	_streams["pad_boing"] = _stream(MIX_RATE, 0.18, func(t):
		return _sin(t, 220.0) * _env(t, 0.18, 14.0) * (0.7 + 0.3 * _sin(t * 6.0))
	)
	# Point 275: hazard click — dry click for hazard impacts.
	_streams["hazard_click"] = _stream(MIX_RATE, 0.06, func(t):
		return (_rng.randf_range(-1.0, 1.0) * 0.7 + _sin(t, 2500.0) * 0.3) * _env(t, 0.06, 70.0)
	)
	# Point 275: crate knock — wood knock for crate impacts.
	_streams["crate_knock"] = _stream(MIX_RATE, 0.2, func(t):
		var f: float = 180.0 * exp(-t * 3.0) + 40.0
		var n: float = _rng.randf_range(-1.0, 1.0)
		return (_sin(t, f) * 0.6 + n * 0.4) * _env(t, 0.2, 10.0)
	)
	# Point 291: launch anticipation creak — rising pitched noise over ~120 ms.
	_streams["creak"] = _stream(MIX_RATE, 0.14, func(t):
		var f: float = 90.0 + 900.0 * clampf(t / 0.14, 0.0, 1.0)
		var n: float = _rng.randf_range(-1.0, 1.0) * 0.35
		return (_sin(t, f) * 0.6 + n * 0.4) * _env(t, 0.14, 20.0)
	)
	# Point 291: stretch-pop on launch — quick downward chirp + pop.
	_streams["launch_pop"] = _stream(MIX_RATE, 0.12, func(t):
		var f: float = 700.0 * exp(-t * 24.0) + 140.0
		var n: float = _rng.randf_range(-1.0, 1.0) * exp(-t * 60.0) * 0.5
		return (_sin(t, f) * 0.7 + n) * _env(t, 0.12, 35.0)
	)
	# Point 298: soft deflate for aim cancel.
	_streams["deflate"] = _stream(MIX_RATE, 0.18, func(t):
		var f: float = 220.0 * exp(-t * 9.0) + 50.0
		return _sin(t, f) * _env(t, 0.18, 14.0)
	)
	# Point 299: combo pitch ladder reset — descending two-note cue.
	_streams["combo_reset"] = _stream(MIX_RATE, 0.35, func(t):
		var f: float = 800.0 if t < 0.17 else 560.0
		return _sin(t, f) * _env(t, 0.35, 10.0)
	)

# Point 274: music intensity layers keyed to combo tier:
#   x1  -> calm (drone only)
#   x5  -> + drums
#   x10 -> full (arp + drums)
# Layer changes crossfade 0.5 s; mute/volume respected.
var _music_layer: int = 0   # 0=calm, 1=drums, 2=full
var _music_layer_stream: Array = []

# Point 215: music loop ~35 s with a chord progression (I–vi–IV–V), crossfaded
# between two players so the loop never audibly restarts.
func _build_music() -> void:
	var rate: int = MUSIC_RATE
	var duration: float = 35.0
	var n: int = int(rate * duration)
	# Chord progression (root, third, fifth) cycled every ~8.75 s.
	var chords: Array = [
		[110.0, 138.6, 164.8],   # A2
		[82.4, 123.5, 146.8],    # F2
		[146.8, 185.0, 220.0],   # D3
		[164.8, 207.7, 246.9],   # E3
	]
	var chord_count: float = float(chords.size())
	# Pass 1: find peak without storing samples (avoids a large intermediate Variant Array).
	var peak: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(rate)
		var bar: float = floor(t / 8.75)
		var ci: int = int(bar) % chord_count
		var c: Array = chords[ci]
		var drone: float = (_sin(t, float(c[0])) * 0.2 + _sin(t, float(c[2])) * 0.15)
		var sub: float = _sin(t, float(c[0]) * 0.5) * 0.1
		var arp: float = (_sin(t, float(c[1])) * 0.15 + _sin(t, float(c[2])) * 0.15) * _env(t % 8.75, 8.75, 1.5)
		var v: float = (drone + sub + arp) * (0.5 + 0.3 * _sin(t * 0.4))
		peak = max(peak, abs(v))
	var gain: float = 0.55 / peak if peak > 0.0 else 1.0
	# Pass 2: encode directly to PackedByteArray (no raw/pcm Variant Arrays).
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / float(rate)
		var bar: float = floor(t / 8.75)
		var ci: int = int(bar) % chord_count
		var c: Array = chords[ci]
		var drone: float = (_sin(t, float(c[0])) * 0.2 + _sin(t, float(c[2])) * 0.15)
		var sub: float = _sin(t, float(c[0]) * 0.5) * 0.1
		var arp: float = (_sin(t, float(c[1])) * 0.15 + _sin(t, float(c[2])) * 0.15) * _env(t % 8.75, 8.75, 1.5)
		var v: float = (drone + sub + arp) * (0.5 + 0.3 * _sin(t * 0.4))
		var s: int
		if peak > 0.0:
			s = clampi(int(v * gain * 32767.0), -32768, 32767)
		else:
			s = clampi(int(v * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 255
		pcm[i * 2 + 1] = (s >> 8) & 255
	_music_stream = AudioStreamWAV.new()
	_music_stream.format = AudioStreamWAV.FORMAT_16_BITS
	_music_stream.mix_rate = rate
	_music_stream.stereo = false
	_music_stream.data = pcm
	_music_player = AudioStreamPlayer2D.new()
	_music_player.stream = _music_stream
	_music_player.loop = true
	_music_player.volume_db = -14.0
	add_child(_music_player)
	# Point 215: second player for crossfaded music loops.
	_music_player_b = AudioStreamPlayer2D.new()
	_music_player_b.loop = true
	_music_player_b.volume_db = -60.0
	add_child(_music_player_b)
	# Point 274: build music layer streams (calm / drums / full).
	_music_layer_stream = []
	for layer in range(3):
		var layer_peak: float = 0.0
		var layer_pcm: PackedByteArray = PackedByteArray()
		layer_pcm.resize(n * 2)
		# Precompute samples to find peak.
		var layer_samples: PackedFloatArray = PackedFloatArray()
		layer_samples.resize(n)
		for i in range(n):
			var t: float = float(i) / float(rate)
			var bar: float = floor(t / 8.75)
			var ci: int = int(bar) % chord_count
			var c: Array = chords[ci]
			var drone: float = (_sin(t, float(c[0])) * 0.2 + _sin(t, float(c[2])) * 0.15)
			var sub: float = _sin(t, float(c[0]) * 0.5) * 0.1
			var arp: float = (_sin(t, float(c[1])) * 0.15 + _sin(t, float(c[2])) * 0.15) * _env(t % 8.75, 8.75, 1.5)
			# Drums layer: kick on beat 1 of each bar.
			var beat: float = mod(t, 8.75)
			var kick: float = 0.0
			if beat < 0.1:
				kick = exp(-beat * 40.0) * 0.6
			# Snare on beat 4.4.
			var snare: float = 0.0
			if beat > 4.3 and beat < 4.45:
				snare = exp(-(beat - 4.35) * 30.0) * 0.4
			var v: float = 0.0
			if layer == 0:
				v = drone * 0.5   # calm: drone only
			elif layer == 1:
				v = (drone + sub + kick * 0.5 + snare * 0.3) * 0.5  # drums
			else:
				v = (drone + sub + arp + kick * 0.6 + snare * 0.4) * 0.5  # full
			layer_samples[i] = v
			layer_peak = max(layer_peak, abs(v))
		var layer_gain: float = 0.55 / layer_peak if layer_peak > 0.0 else 1.0
		for i in range(n):
			var s: int = clampi(int(layer_samples[i] * layer_gain * 32767.0), -32768, 32767)
			layer_pcm[i * 2] = s & 255
			layer_pcm[i * 2 + 1] = (s >> 8) & 255
		var ls: AudioStreamWAV = AudioStreamWAV.new()
		ls.format = AudioStreamWAV.FORMAT_16_BITS
		ls.mix_rate = rate
		ls.stereo = false
		ls.data = layer_pcm
		_music_layer_stream.append(ls)

# Point 274: switch music layer by combo tier; crossfades 0.5 s.
func set_music_layer(tier: int) -> void:
	tier = clamp(int(tier), 0, 2)
	if tier == _music_layer or _music_layer_stream.size() < 3:
		return
	var target: AudioStreamWAV = _music_layer_stream[tier]
	if _music_layer == 0:
		# First time: start on the calm layer directly.
		_music_player.stream = target
		_music_player.volume_db = -14.0
		if not _music_playing:
			_music_player.play()
			_music_playing = true
	else:
		crossfade_to(target, 0.5)
	_music_layer = tier
