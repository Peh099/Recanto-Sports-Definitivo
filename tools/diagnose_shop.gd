extends SceneTree

# Launch from the project directory:
# godot --headless --path . --script res://tools/diagnose_shop.gd
func _initialize() -> void:
	call_deferred("_check_shop")


func _check_shop() -> void:
	var items: Array = AccessoryCatalog.all()
	print("SHOP DIAGNOSTIC | catalog items: ", items.size())
	var cap: AccessoryItem = AccessoryCatalog.by_id("jump_cap")
	var path: String = "res://game/character/accessories/jump_cap.tres"
	print("SHOP DIAGNOSTIC | resource exists: ", ResourceLoader.exists(path))
	print("SHOP DIAGNOSTIC | Jump Cap registered: ", cap != null)
	if cap == null:
		printerr("Jump Cap was not loaded. Check resource import errors in the editor.")
		quit(1)
		return
	print("SHOP DIAGNOSTIC | category=", cap.category, " price=", cap.price,
		" mesh=", cap.mesh != null)
	if cap.category != "head" or cap.price <= 0 or cap.mesh == null:
		printerr("Jump Cap metadata is invalid or its scene did not load.")
		quit(2)
		return
	print("SHOP DIAGNOSTIC | Jump Cap is ready for Head > All Gear")
	quit(0)
