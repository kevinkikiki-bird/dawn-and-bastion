extends RefCounted
## Only stars and the best endless night cross launches. Formations are local
## to this running game. The Web prototype has its own unrelated storage.
const Stage = preload("res://scripts/defense/campaign_stage.gd")
const SAVE_PATH: String = "user://campaign_stars.cfg"
var best: Dictionary = {}
var endless_best: int = 0
var preview: bool = false
var _path: String = ""


func open(path: String) -> void:
	_path = path
	best.clear()
	endless_best = 0
	var file: ConfigFile = ConfigFile.new()
	if _path.is_empty() or file.load(_path) != OK:
		return
	var high: Variant = file.get_value("challenge", "nights", 0)
	if high is int and high > 0:
		endless_best = high
	for id: int in Stage.Data.LEVELS:
		if id == Stage.ENDLESS:
			continue
		var value: Variant = file.get_value("stars", str(id), 0)
		if value is int and value > 0 and value <= 3:
			best[id] = value


func unlocked(id: int) -> bool:
	return id in Stage.EVENTS or id == Stage.SHOAL or (id in Stage.NORMAL and (preview or best.get(id - 1, 0) > 0))


func record(id: int, stars: int) -> void:
	if not Stage.Data.LEVELS.has(id) or id == Stage.ENDLESS or not unlocked(id) or stars <= best.get(id, 0) or stars > 3:
		return
	best[id] = stars
	_save()


func record_endless(cleared: int) -> void:
	if cleared > endless_best:
		endless_best = cleared
		_save()


func _save() -> void:
	if preview or _path.is_empty():
		return
	var file: ConfigFile = ConfigFile.new()
	file.set_value("challenge", "nights", endless_best)
	for stage: int in best:
		file.set_value("stars", str(stage), best[stage])
	if file.save(_path) != OK:
		push_warning("无法保存本机纪录，本次运行仍保留进度。")
