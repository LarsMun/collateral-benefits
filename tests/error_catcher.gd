class_name ErrorCatcher
extends Logger
## Catches engine error messages during a test. A script error aborts
## a test before its checks; without this such a test looked passed.

var _errors: PackedStringArray = []
## Messages can come from another thread.
var _lock := Mutex.new()


func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	_lock.lock()
	_errors.append("%s (%s:%d)" % [rationale if not rationale.is_empty() else code, file, line])
	_lock.unlock()


## Everything since the previous time.
func take() -> PackedStringArray:
	_lock.lock()
	var result := _errors.duplicate()
	_errors.clear()
	_lock.unlock()
	return result
