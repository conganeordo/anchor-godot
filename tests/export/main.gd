extends Node2D

const Player = preload("res://addons/anchor/playback/anchor_player.gd")
var actor = Player.new()

func _ready():
	actor.position = get_viewport_rect().size * 0.5
	actor.playing = false
	add_child(actor)
	if not actor.load_file("res://chest.anchor.json") or not actor.play_clip("open"):
		push_error("ANCHOR_FAIL load")
		return
	actor.set_process(false)
	var closed = actor.view.geo[1].duplicate()
	actor.advance(0.5)
	var opened = actor.view.geo[1].duplicate()
	if closed.is_empty() or closed == opened or not actor.play_clip("close", 0.2):
		push_error("ANCHOR_FAIL motion")
		return
	if opened != actor.view.geo[1]:
		push_error("ANCHOR_FAIL transition")
		return
	actor.advance(0.3)
	if actor.view.geo[1] == opened or actor.marker("Hinge") == null:
		push_error("ANCHOR_FAIL marker")
		return
	await get_tree().process_frame
	await get_tree().process_frame
	print("ANCHOR_PLAYBACK_OK ", OS.get_name())
	while is_inside_tree():
		for clip in ["open", "close"]:
			actor.play_clip(clip, 0.12)
			actor.set_process(true)
			await get_tree().create_timer(0.7).timeout
