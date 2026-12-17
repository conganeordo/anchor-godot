extends SceneTree
const Player=preload("res://addons/anchor/playback/anchor_player.gd")
var failures=0
func _initialize():
	run.call_deferred()

func check(ok,label):
	if not ok:
		push_error(label)
		failures+=1

func run():
	var asset=load("res://chest.anchor")
	var a=Player.new()
	var b=Player.new()
	for p in [a,b]:
		p.playing=false
		p.initial_clip="close"
		p.resource=asset
		root.add_child(p)
	check(a.view.rig.current=="close","initial clip")
	a.seek_phase(0.5)
	b.seek_phase(0.25)
	var first=a.view.rig.layers[0].assets[0].tex
	check(first==b.view.rig.layers[0].assets[0].tex,"shared texture")
	check(a.set_texture("Lid",first),"override")
	var text=FileAccess.get_file_as_string("res://chest.anchor")
	check(asset.content==text,"source reimport")
	var changed=JSON.parse_string(text)
	changed.layers[1].skins={"test":0}
	changed.points[0].fixed=false
	changed.points[0].locked=false
	check(asset.update_source(JSON.stringify(changed)),"add controls")
	check(a.set_skin("test") and a.set_target("Hinge",Vector2(9,7)),"apply private controls")
	changed.clips[1].fps=17
	check(asset.update_source(JSON.stringify(changed)),"hot reload")
	check(a.view.rig.fps==17 and b.view.rig.fps==17,"all listeners")
	check(a.view.overrides.size()==1 and b.view.overrides.is_empty(),"private textures")
	check(a.skin=="test" and b.skin=="" and a.targets.size()==1 and b.targets.is_empty(),"isolated controls")
	check(a.marker("Hinge").origin==Vector2(9,7) and b.marker("Hinge").origin!=Vector2(9,7),"retained target")
	check(a.normalized_phase()==0.5 and b.normalized_phase()==0.25,"private clocks")
	check(not asset.update_source("{}") and a.view.rig.fps==17,"rollback")
	if failures==0: print("PASS imported resource and reload")
	quit(int(failures>0))
