@tool
extends EditorImportPlugin
const Asset=preload("../anchor/core/anchor_resource.gd")

func _get_importer_name(): return "anchor.project"
func _get_visible_name(): return "Anchor 2D"
func _get_recognized_extensions(): return ["anchor"]
func _get_save_extension(): return "res"
func _get_resource_type(): return "Resource"
func _get_preset_count(): return 1
func _get_preset_name(_index): return "Anchor"
func _get_priority(): return 1.0
func _get_import_order(): return 0
func _get_import_options(_path,_preset_index): return []
func _get_option_visibility(_path,_option_name,_options): return true
func _import(source_file,save_path,_options,_platform_variants,_gen_files):
	var text=FileAccess.get_file_as_string(source_file)
	var data=Asset.Doc.decode(text)
	if not data: return ERR_FILE_CORRUPT
	var asset=Asset.new()
	asset.content=text
	return ResourceSaver.save(asset,save_path+".res",ResourceSaver.FLAG_COMPRESS)
