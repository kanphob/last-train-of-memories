class_name InventoryService
extends Node
## Owner-only snapshots. No client RPC accepts item IDs, quantities or rewards.
signal changed
const PEARL: ItemDefinition = preload("res://assets/items/phoenix_pearl.tres")
const CATALOG: Dictionary[StringName, ItemDefinition] = {&"phoenix_glass_pearl": PEARL}
var local_items: Dictionary[StringName, int] = {}
var accounts: Dictionary[int, Dictionary] = {}
var entitlements: Dictionary[int, Array] = {}

func ensure_player(peer: int) -> void:
	if not multiplayer.is_server():
		return
	if not accounts.has(peer):
		accounts[peer] = {}
		entitlements[peer] = []
	_send(peer)

func grant_opening_reward(peer: int) -> bool:
	if not multiplayer.is_server() or not accounts.has(peer):
		return false
	const ENTITLEMENT: StringName = &"scene03:phoenix_pearl"
	if ENTITLEMENT in entitlements[peer]:
		return false
	var current: int = accounts[peer].get(PEARL.item_id, 0)
	if current >= PEARL.max_stack:
		return false
	accounts[peer][PEARL.item_id] = current + 1
	entitlements[peer].append(ENTITLEMENT)
	_send(peer)
	return true

func _send(peer: int) -> void:
	if peer == multiplayer.get_unique_id():
		_receive_items(accounts[peer])
	elif peer in multiplayer.get_peers():
		_receive_items.rpc_id(peer, accounts[peer])

@rpc("authority", "call_remote", "reliable", 0)
func _receive_items(items: Dictionary) -> void:
	local_items.clear()
	for id: StringName in CATALOG:
		var amount := int(items.get(id, 0))
		if amount > 0:
			local_items[id] = mini(amount, CATALOG[id].max_stack)
	changed.emit()

func forget_player(peer: int) -> void:
	accounts.erase(peer)
	entitlements.erase(peer)

func clear() -> void:
	accounts.clear()
	entitlements.clear()
	local_items.clear()
	changed.emit()
