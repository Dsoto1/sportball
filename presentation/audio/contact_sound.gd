class_name ContactSound
extends AudioStreamPlayer
## Bat-on-ball crack synthesized in code (no third-party audio): a short
## noise burst with a fast decay. Better contact is louder, brighter and
## shorter; a miss is a soft whoosh. Cosmetic randomness only.

const RATE := 22050

var _rng := RandomNumberGenerator.new()
var _cache := {}


func _ready() -> void:
	_rng.seed = 1
	bus = &"Effects"
	# Avoid synthesizing a waveform on the first hit of each strength.
	if OS.has_feature("web"):
		for tier in 5:
			_cache[tier] = _make(tier)
			AudioServer.register_stream_as_sample(_cache[tier])


## tier: ContactFeedback.Tier
func play_tier(tier: int, feel := ContactFeedback.Feel.NORMAL) -> void:
	if not _cache.has(tier):
		_cache[tier] = _make(tier)
	stream = _cache[tier]
	# Reuse the five prewarmed samples. A short, bright tip, a hollow
	# handle knock and a full barrel have different pitch and weight.
	match feel:
		ContactFeedback.Feel.JAMMED: pitch_scale = 0.72
		ContactFeedback.Feel.REACH: pitch_scale = 1.29
		ContactFeedback.Feel.UNDER: pitch_scale = 1.13
		ContactFeedback.Feel.TOPPED: pitch_scale = 0.87
		ContactFeedback.Feel.BARREL: pitch_scale = 0.96
		_: pitch_scale = 1.0
	volume_db = [-14.0, -12.0, -8.0, -4.0, 0.0][clampi(tier, 0, 4)]
	play()


func _make(tier: int) -> AudioStreamWAV:
	var miss := tier == ContactFeedback.Tier.MISS
	var length := 0.22 if miss else lerpf(0.16, 0.08, tier / 4.0)
	var decay := 18.0 if miss else lerpf(30.0, 60.0, tier / 4.0)
	var brightness := 0.15 if miss else lerpf(0.35, 0.95, tier / 4.0)
	var frames := int(RATE * length)
	var data := PackedByteArray()
	data.resize(frames * 2)
	# The wood flexes just after the initial snap. Let the lower
	# resonance outlast the noise without extending the sample.
	var resonance := 0.0 if miss else lerpf(0.10, 0.28, tier / 4.0)
	var low := 0.0
	for i in frames:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		# One-pole low-pass: duller for weak contact, sharper for the barrel.
		low = lerpf(low, noise, brightness)
		var env := exp(-t * decay) * (minf(t * 400.0, 1.0) if miss else 1.0)
		var signal_value := low * env
		if not miss:
			var wood := sin(TAU * 235.0 * t) + 0.46 * sin(TAU * 594.0 * t)
			signal_value = 0.84 * signal_value + wood * resonance * exp(-40.0 * t)
		var value := clampi(int(signal_value * 30000.0), -32768, 32767)
		data.encode_s16(i * 2, value)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
