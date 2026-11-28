extends RefCounted

# ─────────────────────────────────────────────────────────────────────────────
# Soundtrack — autoload-free looping music player on the Music bus (0.9.1)
# Headless & null-host safe; supports smooth fade-in and pause ducking.
# ─────────────────────────────────────────────────────────────────────────────

const MENU_TRACK := "res://assets/audio/music_menu.wav"
const GAME_TRACK := "res://assets/audio/music_game.wav"

static func play(host: Node, track_path: String, volume_db := -7.0, fade_in := 1.0) -> AudioStreamPlayer:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return null
	if DisplayServer.get_name() == "headless":
		return null
	if not ResourceLoader.exists(track_path):
		return null
	var existing := host.get_node_or_null("SoundtrackPlayer")
	if existing:
		existing.queue_free()
	var res := ResourceLoader.load(track_path)
	if res == null or not (res is AudioStream):
		return null
	var stream: AudioStream = res.duplicate() if res is AudioStreamWAV else res
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		var frame_count := int(round(wav.get_length() * float(wav.mix_rate)))
		if frame_count > 0:
			wav.loop_end = frame_count
	var p := AudioStreamPlayer.new()
	p.name = "SoundtrackPlayer"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.stream = stream
	p.bus = "Music" if AudioServer.get_bus_index("Music") != -1 else "Master"
	p.set_meta("target_db", volume_db)
	p.volume_db = -28.0 if fade_in > 0.01 else volume_db
	p.add_to_group("soundtrack_player")
	host.add_child(p)
	p.play()
	if fade_in > 0.01:
		var tw := p.create_tween()
		tw.tween_property(p, "volume_db", volume_db, fade_in).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return p

static func set_ducked(tree: SceneTree, ducked: bool, duck_offset_db := -9.0) -> void:
	if tree == null or DisplayServer.get_name() == "headless":
		return
	for node in tree.get_nodes_in_group("soundtrack_player"):
		if node is AudioStreamPlayer and is_instance_valid(node):
			var base_db: float = float(node.get_meta("target_db", -7.0))
			var dest: float = base_db + duck_offset_db if ducked else base_db
			var tw := node.create_tween()
			tw.tween_property(node, "volume_db", dest, 0.22).set_trans(Tween.TRANS_SINE)
