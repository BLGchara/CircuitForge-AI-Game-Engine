extends "mcp_runner.gd"
# Reuse the six cold handlers. This entry point owns the SceneTree and transport.
const MAX_FRAME := 65536
const DENIED := {"ok": false, "error": "Unauthorized or frame too large"}
const HISTORY_LIMIT := 32
const OP_FIELDS := {
	"set_weapon": ["model", "laser", "core", "bonus_watts"],
	"equip_flight": ["slot", "part"], "equip_gun": ["slot", "part"],
	"upgrade": ["inside", "slot"], "move_or_swap": ["inside", "from_slot", "to_slot"],
	"install_custom": ["slot", "spec"], "clear_layer": ["inside"]
}

class Session:
	var peer: StreamPeerTCP
	var buffer := PackedByteArray()
	var authenticated := false
	var accepted := Time.get_ticks_msec()

var server := TCPServer.new()
var sessions: Array[Session] = []
var secret := ""
var idle_ms := 300000
var live_board := Circuit.new(0, 0)
var live_history: Array = []
var live_rev := 0
var handled_requests := 0
var started_msec := Time.get_ticks_msec()
var last_activity_msec := Time.get_ticks_msec()
var bench: Script
var shutting_down := false

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var opts: Dictionary = {}
	for i in range(0, args.size() - 1, 2):
		opts[args[i]] = args[i + 1]
	secret = opts.get("--token", "")
	var port_file: String = opts.get("--port-file", "")
	var port: int = int(opts.get("--port", 0))
	idle_ms = maxi(1, int(opts.get("--idle-timeout", 300))) * 1000
	if secret.is_empty() or port_file.is_empty() or port < 0 or port > 65535:
		printerr("Missing --token, --port-file or invalid --port")
		quit(1)
		return
	var forge_dir: String = get_script().resource_path.get_base_dir()
	OS.set_environment("FORGE_DIR", forge_dir)
	bench = load(forge_dir + "/bench.gd")
	for part in Circuit.FLIGHT_PARTS:
		live_board.owned[part] = 3
	for part in Circuit.GUN_PARTS:
		live_board.owned[part] = 1
	OS.low_processor_usage_mode = true
	OS.low_processor_usage_mode_sleep_usec = 1000
	if bench == null or server.listen(port, "127.0.0.1") != OK:
		printerr("Live RPC startup failed")
		quit(1)
		return
	var out: FileAccess = FileAccess.open(port_file, FileAccess.WRITE)
	if out == null:
		quit(1)
		return
	out.store_string(str(server.get_local_port()))
	out.flush()
	out.close()
	last_activity_msec = Time.get_ticks_msec()
	print("LIVE_RPC_READY port=", server.get_local_port())

func _process(_dt: float) -> bool:
	if shutting_down:
		return false
	if Time.get_ticks_msec() - last_activity_msec >= idle_ms:
		return true
	if server.is_connection_available():
		var session := Session.new()
		session.peer = server.take_connection()
		session.peer.set_no_delay(true)
		if sessions.size() < 16:
			sessions.append(session)
		else:
			session.peer.disconnect_from_host()
	for i in range(sessions.size() - 1, -1, -1):
		if not _poll_session(sessions[i]):
			sessions[i].peer.disconnect_from_host()
			sessions.remove_at(i)
		if shutting_down:
			break
	return false

func _reply(peer: StreamPeerTCP, data: Dictionary) -> bool:
	return peer.put_data((JSON.stringify(data, "", false) + "\n").to_utf8_buffer()) == OK

func _deny(peer: StreamPeerTCP) -> bool:
	# Closing with queued input causes a reset on Windows, hiding the rejection
	# from the client. Discard the already queued tail without parsing it.
	var queued: int = peer.get_available_bytes()
	if queued > 0:
		peer.get_partial_data(mini(queued, 4 * MAX_FRAME))
	_reply(peer, DENIED)
	return false

func _poll_session(session: Session) -> bool:
	var peer: StreamPeerTCP = session.peer
	peer.poll()
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return false
	if not session.authenticated and Time.get_ticks_msec() - session.accepted > 5000:
		return false
	var available: int = peer.get_available_bytes()
	if available > 0:
		var packet: Array = peer.get_partial_data(mini(available, MAX_FRAME + 1 - session.buffer.size()))
		if packet[0] != OK:
			return false
		session.buffer.append_array(packet[1])
	# Keep bytes intact across partial UTF-8 reads. Bound pipelined work per tick.
	for frame in 16:
		var end: int = session.buffer.find(10)
		if end < 0:
			if session.buffer.size() > MAX_FRAME:
				return _deny(peer)
			break
		var line: String = session.buffer.slice(0, end).get_string_from_utf8()
		session.buffer = session.buffer.slice(end + 1)
		var req: Variant = JSON.parse_string(line)
		if not session.authenticated:
			if not req is Dictionary or req.get("op") != "auth" or req.get("token") != secret:
				return _deny(peer)
			session.authenticated = true
			if not _reply(peer, {"ok": true, "authenticated": true}):
				return false
		elif req is Dictionary:
			handled_requests += 1
			var start: int = Time.get_ticks_usec()
			var result: Dictionary = _dispatch(req)
			result["engine_ms"] = (Time.get_ticks_usec() - start) / 1000.0
			if not _reply(peer, result):
				return false
			if shutting_down:
				break
		elif not _reply(peer, {"ok": false, "error": "Expected a JSON object"}):
			return false
		last_activity_msec = Time.get_ticks_msec()
	return true

func _dispatch(req: Dictionary) -> Dictionary:
	var action: Variant = req.get("action", req.get("op", ""))
	# The inherited cold handlers assume typed adapter arguments. A TCP caller
	# can skip the adapter, so reject invalid casts before entering the handlers.
	if action in ["validate", "simulate", "optimize", "audit_modules", "batch_simulate"]:
		var err: String = _check_arguments(req)
		if not err.is_empty():
			return {"ok": false, "error": err}
	match action:
		"ping":
			return {"ok": true, "uptime_ms": Time.get_ticks_msec() - started_msec,
				"handled_requests": handled_requests, "live_rev": live_rev,
				"static_mem_mb": OS.get_static_memory_usage() / 1048576.0, "pid": OS.get_process_id()}
		"get_live_state":
			return get_live_state()
		"hot_patch":
			return _hot_patch(req)
		"hot_rollback":
			if live_history.is_empty():
				return {"ok": false, "error": "没有可回滚的热更新历史。"}
			var snap: Dictionary = live_history.pop_back()
			live_board.restore(snap)
			live_rev += 1
			return {"ok": true, "live_rev": live_rev, "history_depth": live_history.size(), "state": get_live_state()}
		"shutdown":
			shutting_down = true
			call_deferred("quit", 0)
			return {"ok": true, "shutting_down": true}
		"schema": return handle_schema()
		"validate": return handle_validate(req)
		"simulate": return handle_simulate(req)
		"optimize": return handle_optimize(req)
		"audit_modules": return handle_audit_modules(req)
		"batch_simulate": return handle_batch_simulate(req)
	return {"ok": false, "error": "Unknown engine action"}

func _check_arguments(req: Dictionary) -> String:
	for key in ["model", "core", "bonus_watts"]:
		if req.has(key) and not Pattern.number(req[key], 0, 2147483647, true):
			return "整数参数无效：" + key
	for key in ["laser", "patrol", "include_matrix", "include_campaign_blueprints"]:
		if req.has(key) and not req[key] is bool:
			return "布尔参数无效：" + key
	for key in ["extra_chips", "gun_parts", "specs", "candidate_specs"]:
		if req.has(key) and not req[key] is Array:
			return "数组参数无效：" + key
	if req.has("owned"):
		if not req.owned is Dictionary:
			return "库存必须为对象。"
		for count in req.owned.values():
			if not Pattern.number(count, 0, 2147483647, true):
				return "库存数量无效。"
	var spec: Variant = req.get("spec")
	if spec is Dictionary and spec.has("watts") and not (spec.watts is float or spec.watts is int):
		return "模块功耗应为数字。"
	return ""

func get_live_state() -> Dictionary:
	var plan: Dictionary = live_board.compile_plan()
	var state: Dictionary = live_board.snapshot()
	state.merge({"ok": true, "live_rev": live_rev, "history_depth": live_history.size(),
		"laser": plan.laser, "power": live_board.power(), "limit": live_board.limit(),
		"resonances": plan.resonances, "masteries": plan.masteries, "dps": plan.dps,
		"damage": plan.damage, "reach": plan.reach, "can_fire": live_board.can_fire()})
	return state

func _apply_op(board: Circuit, op: Dictionary) -> String:
	var kind: Variant = op.get("op")
	if not kind is String or not OP_FIELDS.has(kind):
		return "未注册的热更新操作。"
	var fields: Array = OP_FIELDS[kind]
	for key in op:
		if key != "op" and key not in fields:
			return "热更新包含未知参数。"
	if kind == "set_weapon":
		if op.size() == 1 or not Pattern.number(op.get("model", board.model), 0, 1, true) \
				or not Pattern.number(op.get("core", board.core), 0, 2, true) \
				or not Pattern.number(op.get("bonus_watts", board.bonus_watts), 0, 12, true) \
				or not op.get("laser", board.innate_laser) is bool:
			return "武器、核心、供电或激光参数无效。"
		board.model = int(op.get("model", board.model))
		board.core = int(op.get("core", board.core))
		board.innate_laser = op.get("laser", board.innate_laser)
		board.bonus_watts = int(op.get("bonus_watts", board.bonus_watts))
		return ""
	if not op.has_all(fields) or not op.get("inside", false) is bool:
		return "缺少参数或电路层无效。"
	var inside: bool = op.get("inside", kind == "equip_gun")
	for key in ["slot", "from_slot", "to_slot"]:
		if op.has(key) and not Pattern.number(op[key], 0 if inside else 1, 11, true):
			return "电路槽位越界。"
	var slot: int = int(op.get("slot", 0))
	match kind:
		"equip_flight", "equip_gun":
			if not op.part is String:
				return "组件名无效。"
			if not board.equip(inside, slot, op.part):
				return board.reason
		"upgrade":
			if not board.upgrade(inside, slot):
				return board.reason
		"move_or_swap":
			var move: Dictionary = board.move_or_swap_slot(inside, int(op.from_slot), int(op.to_slot))
			if not move.ok:
				return move.reason
		"install_custom":
			if not op.spec is Dictionary:
				return "试制件必须为 DSL 对象。"
			return board.install(slot, op.spec)
		"clear_layer":
			board.clear_layer(inside)
	return ""

func _hot_patch(req: Dictionary) -> Dictionary:
	var ops: Variant = req.get("ops")
	if not ops is Array or ops.is_empty() or not req.get("probe_sim", true) is bool:
		return _rejected("需要非空操作数组和布尔类型的 probe_sim。")
	var before: Dictionary = live_board.compile_plan()
	# apply_transaction validates the final board only. A rejected equip may
	# leave it valid, so also capture each operation's own outcome.
	var outcome: Dictionary = {"error": "事务未完成。"}
	var txn: Dictionary = live_board.apply_transaction(func(board: Circuit) -> void:
		for op in ops:
			var err: String = _apply_op(board, op) if op is Dictionary else "操作必须为对象。"
			if err.is_empty():
				err = board.verify_invariants()
			if not err.is_empty():
				outcome.error = err
				return
		outcome.error = ""
	)
	if not txn.ok or not outcome.error.is_empty():
		live_board.restore(txn.before)
		return _rejected(outcome.error if txn.ok else txn.error)
	live_history.append(txn.before)
	if live_history.size() > HISTORY_LIMIT:
		live_history.pop_front()
	live_rev += 1
	var state: Dictionary = get_live_state()
	var result: Dictionary = {"ok": true, "live_rev": live_rev, "history_depth": live_history.size(),
		"before_dps": before.dps, "after_dps": state.dps, "state": state}
	if req.get("probe_sim", true):
		var probe: Dictionary = bench.run(live_board.copy_board(), false, false)
		result["probe_damage"] = probe.damage
		result["probe_peak"] = probe.peak
	return result

func _rejected(message: String) -> Dictionary:
	return {"ok": false, "rolled_back": true, "error": message, "state": get_live_state()}
