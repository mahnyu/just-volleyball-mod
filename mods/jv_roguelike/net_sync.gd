extends Node
## Host-authoritative multiplayer sync layer for JVRLMod.
## Detects /root/Net (active, is_host, steam_lobby_id) and ball net_puppet/remote_driven.
## Guards physics mutations so only offline/local or host modifies the real ball.
## Also provides a lightweight JSON packet codec + Net.event_received hook (with
## graceful local fallback when Net doesn't expose a public custom-event sender).

signal sync_event(msg: String)
signal remote_active_requested(peer_id: String, ability_id: String, actor_name: String)
signal remote_draft_picked(peer_id: String, item: Dictionary)
signal remote_banner(label: String, tier: String)
signal remote_style(style_name: String)
signal remote_round_state(you_rounds: int, opp_rounds: int)
signal steam_match_started()

const PACKET_VERSION := 1
const PACKET_PREFIX := "JVRL1:"

var net_node: Node
var _connected_net: Node
var _last_role := ""
var packets_sent := 0
var packets_recv := 0
var last_packet := ""


func _ready() -> void:
	_ensure_net()


func _process(_delta: float) -> void:
	if net_node == null or not is_instance_valid(net_node):
		_ensure_net()


func _ensure_net() -> void:
	var n := get_tree().root.get_node_or_null("Net")
	if n == null or not is_instance_valid(n):
		net_node = null
		_connected_net = null
		return
	net_node = n
	if _connected_net != net_node:
		_connected_net = net_node
		_connect_event_signal(net_node)
		if net_node.has_signal("match_started") and not net_node.is_connected("match_started", _on_match_started):
			net_node.connect("match_started", _on_match_started)
		var r := role_label()
		if r != _last_role:
			_last_role = r
			print("[JVRL][NetSync] attached to /root/Net role=%s" % r)
			var team_props: Array = []
			for prop in net_node.get_property_list():
				var pn := str(prop.get("name", ""))
				if pn.contains("team") or pn.contains("side") or pn.contains("slot") or pn.contains("roster") or pn.contains("member"):
					team_props.append(pn)
			if not team_props.is_empty():
				print("[JVRL][NetSync] Net team/slot props: %s" % str(team_props))
			var sig_info: Array = []
			for mm in net_node.get_method_list():
				var mn := str(mm.get("name", ""))
				if mn == "send_event" or mn == "send_chat" or mn == "_s_event":
					var arg_names: Array = []
					for a in mm.get("args", []):
						arg_names.append("%s:%d" % [str(a.get("name", "?")), int(a.get("type", 0))])
					sig_info.append("%s(%s)" % [mn, ", ".join(arg_names)])
			if not sig_info.is_empty():
				print("[JVRL][NetSync] signatures: %s" % str(sig_info))


func _on_match_started(_arg = null) -> void:
	print("[JVRL][NetSync] Steam match_started (role=%s, lobby=%s)" % [role_label(), str(steam_lobby_id())])
	steam_match_started.emit()


func steam_lobby_id() -> int:
	if net_node == null or not is_instance_valid(net_node):
		return 0
	var lid = net_node.get("steam_lobby_id")
	return int(lid) if lid != null else 0


func in_steam_lobby() -> bool:
	return steam_lobby_id() != 0 or is_online()


## Attempt to invoke a lobby-host method if exposed on this build's Net singleton.
func try_host_steam_lobby() -> String:
	if net_node == null or not is_instance_valid(net_node):
		return "Net node absent"
	for m in ["create_steam_lobby", "host_steam_lobby", "create_lobby", "host_lobby"]:
		if net_node.has_method(m):
			net_node.call(m)
			return "Creating Steam lobby via Net.%s()" % m
	return "Open Online -> Custom Lobby (ROUNDS PvP armed for Steam!)"


func _connect_event_signal(n: Node) -> void:
	if not n.has_signal("event_received"):
		return
	# Inspect real argument count so we never silently drop mismatched callbacks.
	var argc := 0
	for sig in n.get_signal_list():
		if sig["name"] == "event_received":
			argc = (sig["args"] as Array).size()
			break
	if argc == 1:
		if not n.is_connected("event_received", _on_net_event_1):
			n.connect("event_received", _on_net_event_1)
	elif argc == 2:
		if not n.is_connected("event_received", _on_net_event_2):
			n.connect("event_received", _on_net_event_2)
	elif argc >= 3:
		var cb := Callable(self, "_on_net_event_2").unbind(argc - 2)
		if not n.is_connected("event_received", cb):
			n.connect("event_received", cb)


func is_online() -> bool:
	return net_node != null and is_instance_valid(net_node) and bool(net_node.get("active"))


func is_host() -> bool:
	if not is_online():
		return true
	return bool(net_node.get("is_host"))


## Returns true if this peer owns ball physics (offline/local, or online host).
func has_ball_authority(ball: Node = null) -> bool:
	if is_online() and not is_host():
		return false
	if ball != null and is_instance_valid(ball):
		if bool(ball.get("net_puppet")) or bool(ball.get("remote_driven")):
			return false
	return true


func role_label() -> String:
	if not is_online():
		return "LOCAL"
	return "HOST" if is_host() else "CLIENT"


func lobby_summary() -> String:
	if net_node == null or not is_instance_valid(net_node):
		return "Net: absent (local only)"
	var active := bool(net_node.get("active"))
	var host := bool(net_node.get("is_host"))
	var lid = net_node.get("steam_lobby_id")
	return "Role: %s | active=%s | is_host=%s | lobby=%s | sent=%d recv=%d" % [
		role_label(), str(active), str(host), str(lid), packets_sent, packets_recv
	]


# --- Packet codec & transport -------------------------------------------------

static func encode_packet(kind: String, data: Dictionary) -> String:
	return PACKET_PREFIX + JSON.stringify({
		"v": PACKET_VERSION,
		"t": kind,
		"data": data
	})


static func decode_packet(raw: String) -> Dictionary:
	if not raw.begins_with(PACKET_PREFIX):
		return {}
	var parsed = JSON.parse_string(raw.substr(PACKET_PREFIX.length()))
	if not (parsed is Dictionary):
		return {}
	if int(parsed.get("v", 0)) != PACKET_VERSION:
		return {}
	return parsed


func broadcast(kind: String, data: Dictionary) -> bool:
	var pkt := encode_packet(kind, data)
	last_packet = pkt
	packets_sent += 1
	if not is_online() or net_node == null or not is_instance_valid(net_node):
		# Local/loopback test path: just log & return false (no remote peers).
		print("[JVRL][NetSync] local packet %s" % pkt)
		return false
	# Try Net.send_event() matching its real arg count & type (Dictionary or String).
	if net_node.has_method("send_event"):
		var argc := 2
		var second_is_dict := false
		for mm in net_node.get_method_list():
			if str(mm.get("name", "")) == "send_event":
				var args: Array = mm.get("args", [])
				argc = args.size()
				if argc >= 2 and int(args[1].get("type", 0)) == TYPE_DICTIONARY:
					second_is_dict = true
				break
		if argc == 1:
			net_node.call("send_event", {"jvrl_pkt": pkt})
		else:
			net_node.call("send_event", "jvrl", {"jvrl_pkt": pkt} if second_is_dict else pkt)
		print("[JVRL][NetSync] sent via Net.send_event(argc=%d, dict=%s) kind=%s" % [argc, str(second_is_dict), kind])
		return true
	for method_name in ["broadcast_event", "emit_event"]:
		if net_node.has_method(method_name):
			net_node.call(method_name, "jvrl", pkt)
			return true
	print("[JVRL][NetSync] no public Net send method found; packet queued locally: %s" % pkt)
	return false


func send_active_request(ability_id: String, actor_name: String = "") -> bool:
	return broadcast("active", {"ability": ability_id, "actor": actor_name})


func send_draft_pick(item: Dictionary) -> bool:
	return broadcast("draft", {"item": item})


func send_banner(label: String, tier: String) -> bool:
	return broadcast("banner", {"label": label, "tier": tier})


func send_style(style_name: String) -> bool:
	return broadcast("style", {"style": style_name})


func send_round_state(you_rounds: int, opp_rounds: int) -> bool:
	return broadcast("round", {"you": you_rounds, "opp": opp_rounds})


func _on_net_event_1(payload) -> void:
	_handle_incoming("peer", payload)


func _on_net_event_2(a, b) -> void:
	if a is String and (a as String).begins_with(PACKET_PREFIX):
		_handle_incoming(str(b), a)
	else:
		_handle_incoming(str(a), b)


func _handle_incoming(peer_id: String, payload) -> void:
	var raw := ""
	if payload is String:
		raw = payload
	elif payload is Dictionary and payload.has("jvrl_pkt"):
		raw = str(payload["jvrl_pkt"])
	else:
		return
	var pkt := decode_packet(raw)
	if pkt.is_empty():
		return
	packets_recv += 1
	var kind := str(pkt.get("t", ""))
	var data: Dictionary = pkt.get("data", {}) if pkt.get("data") is Dictionary else {}
	match kind:
		"active":
			var ab := str(data.get("ability", ""))
			var actor := str(data.get("actor", ""))
			if ab != "":
				remote_active_requested.emit(peer_id, ab, actor)
				sync_event.emit("Remote [%s] requested %s" % [peer_id, ab])
		"draft":
			var item: Dictionary = data.get("item", {}) if data.get("item") is Dictionary else {}
			if not item.is_empty():
				remote_draft_picked.emit(peer_id, item)
		"banner":
			remote_banner.emit(str(data.get("label", "")), str(data.get("tier", "Common")))
		"style":
			remote_style.emit(str(data.get("style", "")))
		"round":
			remote_round_state.emit(int(data.get("you", 0)), int(data.get("opp", 0)))
