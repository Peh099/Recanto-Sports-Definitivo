extends RefCounted
## Keeps the player's save (user://atleta_inventario.cfg) safe while a QA tool
## changes it (credits, items, look, history).
##
##   protect(tree, backup)  at the start: if a backup from a run that died is
##                          still there, it IS the real save, so it goes back
##                          first; then the save is copied to the backup.
##                          A watchdog restores and quits after [param limit].
##   restore(backup)        puts the real save back and removes the backup;
##                          safe to call more than once (call it in _finalize).

const SAVE := "user://atleta_inventario.cfg"

static func protect(tree: SceneTree, backup: String, limit := 120.0) -> void:
	var save_path := ProjectSettings.globalize_path(SAVE)
	var backup_path := ProjectSettings.globalize_path(backup)
	if FileAccess.file_exists(backup):
		printerr("save_seguro: cópia de uma execução interrompida restaurada antes de começar")
		DirAccess.copy_absolute(backup_path, save_path)
	elif FileAccess.file_exists(SAVE):
		DirAccess.copy_absolute(save_path, backup_path)
	tree.create_timer(limit, true, false, true).timeout.connect(func():
		printerr("FALHOU: tempo esgotado")
		restore(backup)
		tree.quit(1))

static func restore(backup: String) -> void:
	if FileAccess.file_exists(backup):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(backup), ProjectSettings.globalize_path(SAVE))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(backup))
