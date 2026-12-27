extends Node
## 后台线程：一局的动作（会算战斗）、战斗日志、战后重打都丢到线程池里算，画面照常走。
## 结果回到主线程再发 done。规则层是纯函数，只要数据表先在主线程读好就能放心并行。

signal done(tag: String, result: Variant)

var _jobs: Dictionary = {}


func start(tag: String, job: Callable) -> void:
	var box: Dictionary = {"r": null}
	var id := WorkerThreadPool.add_task(func() -> void: box["r"] = job.call(), false, "shell:" + tag)
	_jobs[id] = {"tag": tag, "box": box, "since": Time.get_ticks_msec()}
	set_process(true)


func busy(tag: String = "") -> bool:
	for j: Dictionary in _jobs.values():
		if tag == "" or j.tag == tag:
			return true
	return false


## 最久那件已经算了多少毫秒，用来决定要不要出「在算」的字。
func waited_ms() -> int:
	var oldest := Time.get_ticks_msec()
	for j: Dictionary in _jobs.values():
		oldest = mini(oldest, int(j.since))
	return Time.get_ticks_msec() - oldest


func _process(_delta: float) -> void:
	for id: int in _jobs.keys():
		if not WorkerThreadPool.is_task_completed(id):
			continue
		WorkerThreadPool.wait_for_task_completion(id)
		var j: Dictionary = _jobs[id]
		_jobs.erase(id)
		var c := FrameCost.begin()
		done.emit(j.tag, j.box.r)
		FrameCost.add("收结果", c)   # 算完回到主线程以后做的全部（校验、存档、算画面、换页）
	if _jobs.is_empty():
		set_process(false)


func _exit_tree() -> void:
	for id: int in _jobs.keys():
		WorkerThreadPool.wait_for_task_completion(id)
	_jobs.clear()
