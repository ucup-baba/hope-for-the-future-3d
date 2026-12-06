extends Node

## Native Godot 4.7 ENet LAN Multiplayer + UDP Auto-Discovery Manager (ATM hope-for-the-future).
## Allows PC & Android devices on the same Wi-Fi/Hotspot to Host & Join 1v1 or 2v2 rooms
## with 4-letter Room Code, IP detection, Lobby slot controls (Human/AI/Kosong), and Authoritative RPCs.

const DEFAULT_PORT: int = 7777
const DISCOVERY_PORT: int = 7778
const MAX_CLIENTS: int = 3
const ROOM_CODE_ALPHABET: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const BEACON_INTERVAL: float = 1.0
const ROOM_EXPIRE_MS: int = 4500

@warning_ignore("unused_signal")
signal lobby_updated(slots: Array, info: Dictionary)
@warning_ignore("unused_signal")
signal discovered_rooms_changed(rooms: Array)
@warning_ignore("unused_signal")
signal connection_status_changed(status: String, message: String)
@warning_ignore("unused_signal")
signal match_started_net(match_cfg: Dictionary)
@warning_ignore("unused_signal")
signal network_command_received(from_peer: int, cmd: Dictionary)
@warning_ignore("unused_signal")
signal snapshot_received(snap: Dictionary)
@warning_ignore("unused_signal")
signal peer_left_mid_match(peer_id: int, slot: Dictionary)

var net_mode: String = "offline" # "offline", "lan_host", "lan_guest"
var local_player_name: String = "Komandan"
var local_hero_class: String = "knight"
var room_code: String = ""
var match_format: String = "1v1" # "1v1" or "2v2"
var starting_gold: int = 120
var active_port: int = DEFAULT_PORT
var match_in_progress: bool = false
var lobby_slots: Array[Dictionary] = []
var discovered_rooms: Dictionary = {} # keyed by "ip:port"

var _enet_peer: ENetMultiplayerPeer = null
var _discovery_udp: PacketPeerUDP = null
var _beacon_udp: PacketPeerUDP = null
var _beacon_timer: float = 0.0
var _prune_timer: float = 0.5
var _pending_room_code: String = ""
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	var mp: MultiplayerAPI = get_tree().get_multiplayer()
	if mp != null:
		mp.peer_connected.connect(_on_peer_connected)
		mp.peer_disconnected.connect(_on_peer_disconnected)
		mp.connected_to_server.connect(_on_connected_to_server)
		mp.connection_failed.connect(_on_connection_failed)
		mp.server_disconnected.connect(_on_server_disconnected)


func is_lan_supported() -> bool:
	return not OS.has_feature("web")


func is_lan_active() -> bool:
	return net_mode != "offline"


func is_host() -> bool:
	return net_mode == "lan_host"


func is_authority() -> bool:
	return net_mode != "lan_guest"


func get_local_peer_id() -> int:
	if not is_lan_active() or get_tree() == null:
		return 1
	var mp: MultiplayerAPI = get_tree().get_multiplayer()
	if mp != null and mp.multiplayer_peer != null:
		return mp.get_unique_id()
	return 1


func get_local_team_id() -> int:
	var pid: int = get_local_peer_id()
	var tid: int = get_team_for_peer(pid)
	return tid if tid >= 0 else 0


func get_team_for_peer(peer_id: int) -> int:
	for s: Dictionary in lobby_slots:
		if int(s.get("peer_id", 0)) == peer_id and str(s.get("kind", "")) == "human":
			return int(s.get("team_id", 0))
	return -1


func get_local_lan_ips() -> Array[String]:
	if OS.has_feature("web"):
		return ["Browser"]
	var preferred: Array[String] = []
	var others: Array[String] = []
	for addr: String in IP.get_local_addresses():
		if ":" in addr or addr.begins_with("127.") or addr.begins_with("169.254."):
			continue
		if addr.begins_with("172.17."):
			continue
		if addr.begins_with("192.168."):
			if not preferred.has(addr):
				preferred.append(addr)
		elif addr.begins_with("10.") or _is_private_172(addr):
			if not others.has(addr):
				others.append(addr)
	var out: Array[String] = []
	out.append_array(preferred)
	out.append_array(others)
	if out.is_empty():
		out.append("127.0.0.1")
	return out


func _is_private_172(addr: String) -> bool:
	if not addr.begins_with("172."):
		return false
	var parts: PackedStringArray = addr.split(".")
	if parts.size() < 2:
		return false
	var second: int = int(parts[1])
	return second >= 16 and second <= 31


func generate_room_code() -> String:
	var out: String = ""
	var n: int = ROOM_CODE_ALPHABET.length()
	for _i: int in range(4):
		out += ROOM_CODE_ALPHABET[_rng.randi_range(0, n - 1)]
	return out


func start_discovery_listener(port: int = DISCOVERY_PORT) -> bool:
	if OS.has_feature("web"):
		return false
	stop_discovery_listener()
	var udp := PacketPeerUDP.new()
	var err: Error = udp.bind(port, "*")
	if err != OK:
		udp.close()
		return false
	_discovery_udp = udp
	return true


func stop_discovery_listener() -> void:
	if _discovery_udp != null:
		_discovery_udp.close()
		_discovery_udp = null


func host_lan_room(
	p_name: String,
	p_class: String,
	format: String = "1v1",
	port: int = DEFAULT_PORT,
	start_gold: int = 120
) -> Error:
	if OS.has_feature("web"):
		connection_status_changed.emit("error", "LAN Wi-Fi (ENet/UDP) hanya tersedia di build Desktop & Android. Di Browser gunakan Solo Survival atau PvP Skirmish vs AI.")
		return ERR_UNAVAILABLE
	leave_room()
	local_player_name = p_name.strip_edges() if p_name.strip_edges() != "" else "Host"
	local_hero_class = p_class if p_class != "" else "knight"
	match_format = "2v2" if format == "2v2" else "1v1"
	starting_gold = clampi(start_gold, 60, 500)
	active_port = port

	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		connection_status_changed.emit("error", "Gagal membuka port %d (err %d)" % [port, err])
		return err

	_enet_peer = peer
	if get_tree() != null and get_tree().get_multiplayer() != null:
		get_tree().get_multiplayer().multiplayer_peer = peer
	net_mode = "lan_host"
	match_in_progress = false
	room_code = generate_room_code()
	_rebuild_default_slots()
	_beacon_timer = 0.05

	var info: Dictionary = _build_lobby_info()
	lobby_updated.emit(lobby_slots.duplicate(true), info)
	connection_status_changed.emit("hosting", "Room %s aktif di port %d" % [room_code, port])
	return OK


func join_lan_room(
	ip: String,
	port: int = DEFAULT_PORT,
	p_name: String = "Guest",
	p_class: String = "knight",
	expected_code: String = ""
) -> Error:
	if OS.has_feature("web"):
		connection_status_changed.emit("error", "LAN Wi-Fi (ENet/UDP) hanya tersedia di build Desktop & Android. Di Browser gunakan Solo Survival atau PvP Skirmish vs AI.")
		return ERR_UNAVAILABLE
	leave_room()
	var clean_ip: String = ip.strip_edges()
	if clean_ip == "":
		clean_ip = "127.0.0.1"
	local_player_name = p_name.strip_edges() if p_name.strip_edges() != "" else "Guest"
	local_hero_class = p_class if p_class != "" else "knight"
	active_port = port
	_pending_room_code = expected_code.strip_edges().to_upper()

	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(clean_ip, port)
	if err != OK:
		connection_status_changed.emit("error", "Gagal terhubung ke %s:%d" % [clean_ip, port])
		return err

	_enet_peer = peer
	if get_tree() != null and get_tree().get_multiplayer() != null:
		get_tree().get_multiplayer().multiplayer_peer = peer
	net_mode = "lan_guest"
	match_in_progress = false
	connection_status_changed.emit("connecting", "Menghubungkan ke %s:%d..." % [clean_ip, port])
	return OK


func leave_room() -> void:
	if _enet_peer != null:
		_enet_peer.close()
		_enet_peer = null
	if _beacon_udp != null:
		_beacon_udp.close()
		_beacon_udp = null
	if get_tree() != null and get_tree().get_multiplayer() != null:
		get_tree().get_multiplayer().multiplayer_peer = null
	var was_active: bool = (net_mode != "offline")
	net_mode = "offline"
	match_in_progress = false
	room_code = ""
	lobby_slots.clear()
	if was_active:
		lobby_updated.emit([], {})
		connection_status_changed.emit("offline", "Keluar dari room LAN.")


func _rebuild_default_slots() -> void:
	lobby_slots.clear()
	if match_format == "2v2":
		lobby_slots.append({"slot_idx": 0, "team_id": 0, "kind": "human", "peer_id": 1, "name": local_player_name, "hero_class": local_hero_class})
		lobby_slots.append({"slot_idx": 1, "team_id": 0, "kind": "ai", "peer_id": 0, "name": "Sekutu AI", "hero_class": "archer" if local_hero_class == "knight" else "hunter"})
		lobby_slots.append({"slot_idx": 2, "team_id": 1, "kind": "ai", "peer_id": 0, "name": "Komandan Merah AI", "hero_class": "wizard"})
		lobby_slots.append({"slot_idx": 3, "team_id": 1, "kind": "ai", "peer_id": 0, "name": "Pengawal Merah AI", "hero_class": "assassin"})
	else:
		lobby_slots.append({"slot_idx": 0, "team_id": 0, "kind": "human", "peer_id": 1, "name": local_player_name, "hero_class": local_hero_class})
		lobby_slots.append({"slot_idx": 1, "team_id": 1, "kind": "ai", "peer_id": 0, "name": "Komandan Merah AI", "hero_class": "wizard"})


func set_match_format(format: String) -> void:
	if not is_host() or match_in_progress:
		return
	var next_fmt: String = "2v2" if format == "2v2" else "1v1"
	if next_fmt == match_format:
		return
	var old_humans: Array[Dictionary] = []
	for s: Dictionary in lobby_slots:
		if str(s.get("kind", "")) == "human":
			old_humans.append(s.duplicate(true))
	match_format = next_fmt
	_rebuild_default_slots()
	for h: Dictionary in old_humans:
		var pid: int = int(h.get("peer_id", 0))
		if pid == 1:
			lobby_slots[0]["name"] = h.get("name", local_player_name)
			lobby_slots[0]["hero_class"] = h.get("hero_class", local_hero_class)
			continue
		for si: int in range(lobby_slots.size()):
			if str(lobby_slots[si].get("kind", "")) != "human":
				lobby_slots[si]["kind"] = "human"
				lobby_slots[si]["peer_id"] = pid
				lobby_slots[si]["name"] = h.get("name", "Guest")
				lobby_slots[si]["hero_class"] = h.get("hero_class", "knight")
				break
	_broadcast_lobby_sync()


func set_starting_gold(val: int) -> void:
	if not is_host() or match_in_progress:
		return
	starting_gold = clampi(val, 60, 500)
	_broadcast_lobby_sync()


func toggle_slot_kind(slot_idx: int) -> void:
	if not is_host() or match_in_progress or slot_idx < 0 or slot_idx >= lobby_slots.size():
		return
	var s: Dictionary = lobby_slots[slot_idx]
	if str(s.get("kind", "")) == "human":
		return
	var next_kind: String = "empty" if str(s.get("kind", "")) == "ai" else "ai"
	s["kind"] = next_kind
	if next_kind == "empty":
		s["name"] = "Slot Kosong"
	else:
		var tid: int = int(s.get("team_id", 0))
		s["name"] = ("Sekutu AI" if tid == 0 else "Komandan Merah AI")
	lobby_slots[slot_idx] = s
	_broadcast_lobby_sync()


func swap_slot_team(slot_idx: int) -> void:
	if not is_host() or match_in_progress or slot_idx < 0 or slot_idx >= lobby_slots.size():
		return
	var cur_tid: int = int(lobby_slots[slot_idx].get("team_id", 0))
	lobby_slots[slot_idx]["team_id"] = 1 - cur_tid
	if str(lobby_slots[slot_idx].get("kind", "")) == "ai":
		lobby_slots[slot_idx]["name"] = "Sekutu Biru AI" if (1 - cur_tid) == 0 else "Komandan Merah AI"
	_broadcast_lobby_sync()


func set_local_hero_class(class_id: String) -> void:
	var cdef: Dictionary = HeroClassCatalog.get_class_def(class_id)
	local_hero_class = str(cdef.get("id", "knight"))
	if net_mode == "lan_host":
		var pid: int = get_local_peer_id()
		for i: int in range(lobby_slots.size()):
			if int(lobby_slots[i].get("peer_id", 0)) == pid:
				lobby_slots[i]["hero_class"] = local_hero_class
				break
		_broadcast_lobby_sync()
	elif net_mode == "lan_guest":
		rpc_guest_set_class.rpc_id(1, local_hero_class)


func can_start_lan_match() -> Dictionary:
	var team_counts: Array[int] = [0, 0]
	for s: Dictionary in lobby_slots:
		if str(s.get("kind", "empty")) != "empty":
			var tid: int = clampi(int(s.get("team_id", 0)), 0, 1)
			team_counts[tid] += 1
	if team_counts[0] <= 0 or team_counts[1] <= 0:
		return {"ok": false, "reason": "Tim Biru dan Tim Merah minimal harus punya 1 pemain/AI!"}
	return {"ok": true, "reason": ""}


func start_lan_match() -> bool:
	if not is_host():
		return false
	var check: Dictionary = can_start_lan_match()
	if not bool(check.get("ok", false)):
		connection_status_changed.emit("error", str(check.get("reason", "Lobby belum siap!")))
		return false
	match_in_progress = true
	var match_cfg: Dictionary = {
		"mode": "pvp_skirmish",
		"is_lan": true,
		"format": match_format,
		"room_code": room_code,
		"starting_gold": starting_gold,
		"slots": lobby_slots.duplicate(true),
		"difficulty": "normal",
	}
	rpc_start_match.rpc(match_cfg)
	return true


func send_command(cmd: Dictionary) -> void:
	if net_mode == "lan_guest":
		rpc_send_command.rpc_id(1, cmd)


func _build_lobby_info() -> Dictionary:
	return {
		"net_mode": net_mode,
		"room_code": room_code,
		"format": match_format,
		"starting_gold": starting_gold,
		"port": active_port,
		"ips": get_local_lan_ips(),
		"local_peer_id": get_local_peer_id(),
	}


func _broadcast_lobby_sync() -> void:
	var info: Dictionary = _build_lobby_info()
	if net_mode == "lan_host" and get_tree() != null and get_tree().get_multiplayer() != null and get_tree().get_multiplayer().multiplayer_peer != null:
		rpc_sync_lobby.rpc(lobby_slots.duplicate(true), info)
	else:
		lobby_updated.emit(lobby_slots.duplicate(true), info)


func _process(delta: float) -> void:
	if _enet_peer != null and get_tree() != null and get_tree().get_multiplayer() != null:
		var mp: MultiplayerAPI = get_tree().get_multiplayer()
		if mp != null and mp.has_multiplayer_peer():
			pass # SceneTree automatically polls MultiplayerAPI unless disabled

	# Host UDP Broadcast Beacon
	if net_mode == "lan_host" and not match_in_progress and DisplayServer.get_name() != "headless":
		_beacon_timer -= delta
		if _beacon_timer <= 0.0:
			_beacon_timer = BEACON_INTERVAL
			_send_host_beacon()

	# Discovery UDP Listener
	if _discovery_udp != null:
		var changed: bool = false
		while _discovery_udp.get_available_packet_count() > 0:
			var pkt: PackedByteArray = _discovery_udp.get_packet()
			var src_ip: String = _discovery_udp.get_packet_ip()
			var txt: String = pkt.get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(txt)
			if parsed is Dictionary:
				var d: Dictionary = parsed as Dictionary
				if str(d.get("app", "")) == "hftf3d":
					var rport: int = int(d.get("port", DEFAULT_PORT))
					var key: String = "%s:%d" % [src_ip, rport]
					d["ip"] = src_ip
					d["last_seen_ms"] = Time.get_ticks_msec()
					discovered_rooms[key] = d
					changed = true
		_prune_timer -= delta
		if _prune_timer <= 0.0:
			_prune_timer = 1.0
			var now_ms: int = Time.get_ticks_msec()
			for k: Variant in discovered_rooms.keys():
				var rd: Dictionary = discovered_rooms[k] as Dictionary
				if (now_ms - int(rd.get("last_seen_ms", 0))) > ROOM_EXPIRE_MS:
					discovered_rooms.erase(k)
					changed = true
		if changed:
			discovered_rooms_changed.emit(get_discovered_rooms_list())


func _send_host_beacon() -> void:
	if _beacon_udp == null:
		_beacon_udp = PacketPeerUDP.new()
		_beacon_udp.set_broadcast_enabled(true)
	var humans: int = 0
	for s: Dictionary in lobby_slots:
		if str(s.get("kind", "")) == "human":
			humans += 1
	var payload: String = JSON.stringify({
		"app": "hftf3d",
		"code": room_code,
		"host": local_player_name,
		"format": match_format,
		"players": humans,
		"max_players": lobby_slots.size(),
		"port": active_port,
	})
	_beacon_udp.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	_beacon_udp.put_packet(payload.to_utf8_buffer())


func get_discovered_rooms_list() -> Array[Dictionary]:
	var arr: Array[Dictionary] = []
	for k: Variant in discovered_rooms.keys():
		var rd: Dictionary = (discovered_rooms[k] as Dictionary).duplicate()
		arr.append(rd)
	return arr


func _on_peer_connected(_id: int) -> void:
	pass


func _on_peer_disconnected(id: int) -> void:
	if net_mode != "lan_host":
		return
	var found_idx: int = -1
	for i: int in range(lobby_slots.size()):
		if int(lobby_slots[i].get("peer_id", 0)) == id:
			found_idx = i
			break
	if found_idx < 0:
		return
	var old_slot: Dictionary = lobby_slots[found_idx].duplicate(true)
	var tid: int = int(old_slot.get("team_id", 0))
	lobby_slots[found_idx]["kind"] = "ai"
	lobby_slots[found_idx]["peer_id"] = 0
	lobby_slots[found_idx]["name"] = ("Sekutu AI" if tid == 0 else "Komandan Merah AI")
	if match_in_progress:
		peer_left_mid_match.emit(id, old_slot)
		EventBus.status_banner_requested.emit("%s terputus — AI mengambil alih!" % str(old_slot.get("name", "Pemain")), Color(1.0, 0.72, 0.34))
	else:
		_broadcast_lobby_sync()


func _on_connected_to_server() -> void:
	connection_status_changed.emit("connected", "Terhubung ke Host LAN, mendaftar slot...")
	rpc_register_player.rpc_id(1, local_player_name, local_hero_class, _pending_room_code)


func _on_connection_failed() -> void:
	leave_room()
	connection_status_changed.emit("error", "Koneksi gagal — periksa IP/Port atau firewall Wi-Fi.")


func _on_server_disconnected() -> void:
	leave_room()
	connection_status_changed.emit("offline", "Koneksi ke Host LAN terputus.")
	EventBus.status_banner_requested.emit("Koneksi ke Host LAN terputus!", Color(1.0, 0.36, 0.28))


# --- RPC PROTOCOL (GODOT 4) ---
@rpc("any_peer", "call_remote", "reliable")
func rpc_register_player(p_name: String, p_class: String, p_code: String) -> void:
	if net_mode != "lan_host" or get_tree() == null or get_tree().get_multiplayer() == null:
		return
	var sender: int = get_tree().get_multiplayer().get_remote_sender_id()
	if p_code != "" and p_code != room_code:
		connection_status_changed.emit("error", "Guest kode room tidak cocok (%s != %s)" % [p_code, room_code])
		return
	var clean_name: String = p_name.strip_edges() if p_name.strip_edges() != "" else ("Guest %d" % sender)
	var cdef: Dictionary = HeroClassCatalog.get_class_def(p_class)
	var clean_cls: String = str(cdef.get("id", "knight"))

	# Re-assign if already registered
	for i: int in range(lobby_slots.size()):
		if int(lobby_slots[i].get("peer_id", 0)) == sender:
			lobby_slots[i]["name"] = clean_name
			lobby_slots[i]["hero_class"] = clean_cls
			_broadcast_lobby_sync()
			return

	# Prefer opposing team first, then empty, then ai on any team
	var pick_idx: int = -1
	for pass_idx: int in range(4):
		for i: int in range(lobby_slots.size()):
			var s: Dictionary = lobby_slots[i]
			if str(s.get("kind", "")) == "human":
				continue
			var want_team: bool = (int(s.get("team_id", 0)) == 1) if (pass_idx < 2) else true
			var want_empty: bool = (str(s.get("kind", "")) == "empty") if (pass_idx % 2 == 0) else true
			if want_team and want_empty:
				pick_idx = i
				break
		if pick_idx >= 0:
			break

	if pick_idx < 0:
		connection_status_changed.emit("warning", "Room penuh untuk %s" % clean_name)
		return

	lobby_slots[pick_idx]["kind"] = "human"
	lobby_slots[pick_idx]["peer_id"] = sender
	lobby_slots[pick_idx]["name"] = clean_name
	lobby_slots[pick_idx]["hero_class"] = clean_cls
	_broadcast_lobby_sync()


@rpc("any_peer", "call_remote", "reliable")
func rpc_guest_set_class(p_class: String) -> void:
	if net_mode != "lan_host" or get_tree() == null or get_tree().get_multiplayer() == null:
		return
	var sender: int = get_tree().get_multiplayer().get_remote_sender_id()
	var cdef: Dictionary = HeroClassCatalog.get_class_def(p_class)
	var clean_cls: String = str(cdef.get("id", "knight"))
	for i: int in range(lobby_slots.size()):
		if int(lobby_slots[i].get("peer_id", 0)) == sender:
			lobby_slots[i]["hero_class"] = clean_cls
			_broadcast_lobby_sync()
			return


@rpc("authority", "call_local", "reliable")
func rpc_sync_lobby(slots_data: Array, info: Dictionary) -> void:
	lobby_slots.clear()
	for item: Variant in slots_data:
		if item is Dictionary:
			lobby_slots.append((item as Dictionary).duplicate(true))
	room_code = str(info.get("room_code", room_code))
	match_format = str(info.get("format", match_format))
	starting_gold = int(info.get("starting_gold", starting_gold))
	active_port = int(info.get("port", active_port))
	lobby_updated.emit(lobby_slots.duplicate(true), info)


@rpc("authority", "call_local", "reliable")
func rpc_start_match(match_cfg: Dictionary) -> void:
	match_in_progress = true
	var slots_raw: Array = match_cfg.get("slots", []) as Array
	lobby_slots.clear()
	for s: Variant in slots_raw:
		if s is Dictionary:
			lobby_slots.append((s as Dictionary).duplicate(true))
	match_started_net.emit(match_cfg)


@rpc("any_peer", "call_remote", "reliable")
func rpc_send_command(cmd: Dictionary) -> void:
	if net_mode != "lan_host" or get_tree() == null or get_tree().get_multiplayer() == null:
		return
	var sender: int = get_tree().get_multiplayer().get_remote_sender_id()
	network_command_received.emit(sender, cmd)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func rpc_apply_snapshot(snap: Dictionary) -> void:
	if net_mode != "lan_guest":
		return
	snapshot_received.emit(snap)


@rpc("authority", "call_local", "reliable")
func rpc_match_ended(winner_team: int, reason: String, _summary: Dictionary) -> void:
	match_in_progress = false
	GameManager.trigger_pvp_result(winner_team, reason)
