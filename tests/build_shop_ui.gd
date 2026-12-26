extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/build_shop_ui.gd
var shop
var db := ItemDatabase.new()
var attrs := AttributeSystem.new()
var slots := []
var hints := ["合成升级 → T2", "", "", ""]
var owned := []
var failures := 0
var build := {
	"sets": [
		{"name":"近战","count":2,"active":"护甲+1","next":"4件 近战+3"},
		{"name":"远程","count":1,"active":"","next":"2件 暴击率+4%"},
		{"name":"元素","count":0,"active":"","next":"2件 元素+2"},
		{"name":"工程","count":3,"active":"工程学+2","next":"4件 攻速+8%"},
	],
	"offers": ["近战 2件 · 护甲+1","远程 2件 · 暴击率+4%","已持有 1/2","元素 2件 · 攻速+8%"],
	"sales": ["失去 近战2件 · 护甲+1","","","","",""],
	"bag": [],
}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _refresh() -> void:
	shop.refresh(slots,143,8,hints,owned,6,attrs,build)


func _setup() -> void:
	root.add_child(db)
	root.add_child(attrs)
	shop = load("res://scripts/ui/shop_ui.gd").new()
	shop.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(shop)
	paused = true
	for id in ["sword","spear","pistol","wrench","wrench","tesla_coil"]:
		var weapon := db.get_weapon_by_id(id)
		var tier := 2 if owned.size() == 4 else 0
		owned.append({"id":id,"name":weapon.display_name,"data":weapon,"tier":tier,"sell_price":7,"can_sell":true})
	for data in [db.get_weapon_by_id("sword"),db.get_weapon_by_id("shotgun"),
			db.get_item_by_id("coffee"),db.get_item_by_id("dog_bone")]:
		var slot = load("res://scripts/economy/shop_manager.gd").ShopSlot.new()
		slot.item_data = data
		slot.price = 17 + 16*slots.size()
		slot.is_weapon = data is WeaponData
		slot.item_tier = 0 if slot.is_weapon else data.tier
		slots.append(slot)
	for item in db.get_all_items().slice(0,13):
		build.bag.append({"name":item.display_name,"id":item.id,"description":item.description,"count":2})
	_refresh()
	shop.show_animated()


func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event)


func _run() -> void:
	_setup()
	for i in 15: await process_frame
	_check(shop._gear_view.visible and not shop._build_view.visible, "start on equipment")
	_check(shop._schools[1].title.text.contains("远程") and shop._schools[1].title.text.contains("1"), "school count")
	_check(shop._schools[0].pips[1].color != shop._schools[0].pips[2].color, "school progress")
	_check(shop._offers[0].preview.text.contains("→"), "merge preview unchanged")
	_check(shop._offers[2].synergy.text == "已持有 1/2", "owned count before purchase")
	shop._gear_button.pressed.emit()
	shop._equipped[0].sell.pressed.emit()
	_check(shop._confirm_sale.visible and build.sales[0] in shop._details.text, "lose a set on sale")
	_check(not shop._details.get_global_rect().intersects(shop._confirm_sale.get_global_rect()), "sale controls separate")
	_key(KEY_B)
	_check(not shop._confirm_sale.visible and not shop._gear_view.visible, "cancel sale on switching")
	_check(shop._build_view.visible and shop._schools[0].current.text == "护甲+1", "active set")
	_check(shop._schools[1].upcoming.text == build.sets[1].next, "next level benefit")
	_check(shop._bag_buttons[0].get_child(0).texture != null and "肥料" in shop._bag_details.text, "first owned item")
	shop._next_page.pressed.emit()
	_check(shop._bag_page.text == "2 / 2" and shop._next_page.disabled, "final page")
	_check(shop._bag_buttons[2].visible and not shop._bag_buttons[3].visible, "last page has no stale entries")
	shop._bag_buttons[2].pressed.emit()
	_check(build.bag[12].name in shop._bag_details.text, "select item on second page")
	build.bag[12].count = 3
	build.sets[0] = {"name":"近战","count":6,"active":"护甲+1 近战+3 最大生命+2","next":"已满阶"}
	build.sets[3] = {"name":"工程","count":6,"active":"工程+1 护甲+3 攻速+6%","next":"已满阶"}
	slots[2].item_data = null
	_refresh()
	var engineering = shop._schools[3]
	_check("近战、元素和工程" in shop._set_hint.text and "6 件" in shop._set_hint.text and shop._set_hint.size.x <= 482,
			"explain six-piece milestones without overlapping merge help")
	for i in 4:
		_check(shop._schools[i].pips.size() == (4 if i == 1 else 6), "progress follows each school's milestones")
	for pip in engineering.pips:
		_check(pip.color == shop.SCHOOL_COLORS[3] and engineering.summary.get_global_rect().encloses(pip.get_global_rect()),
				"full engineering progress fits")
	_check(engineering.current.size.x <= 234 and engineering.current.text == build.sets[3].active,
			"six-piece engineering with flux core fits")
	_check("×3" in shop._bag_details.text and "×6" in shop._schools[0].title.text, "update while browsing")
	_check(shop._offers[2].buy.disabled and not shop._offers[2].synergy.visible, "hide sold offer bonus")
	shop._prev_page.pressed.emit()
	shop._bag_buttons[1].grab_focus()
	_check(shop._prev_page.disabled and "咖啡" in shop._bag_details.text, "navigate back using focus")
	_key(KEY_ESCAPE)
	_check(shop._build_button.has_focus() and shop._gear_view.visible, "escape returns focus to switch")
	shop._build_button.pressed.emit()
	build.bag = []
	_refresh()
	_check(shop._build_view.visible and "尚未" in shop._bag_details.text, "empty inventory")
	_check(not shop._bag_buttons[0].visible and not shop._bag_page.visible, "no empty controls")
	await _check_bounds()
	shop.hide()
	_key(KEY_B)
	shop.show()
	_check(shop._gear_view.visible and not shop._build_view.visible, "new wave resets view")
	await _check_catalog()
	print("Build shop UI checks failed: ", failures)
	quit(1 if failures else 0)


func _check_bounds() -> void:
	build.offers[0] = "甲".repeat(19)
	build.sets[1].active = "甲".repeat(17)
	build.sets[1].next = "乙".repeat(16)
	build.bag = [{"name":"测试物品","id":"coffee","count":10,"description":"甲".repeat(52)}]
	_refresh()
	for i in 2: await process_frame
	var screen := root.get_visible_rect()
	for node in shop.find_children("*","Control",true,false):
		if node in shop._covers:
			_check(node.get_global_rect().encloses(screen), "shop background covers viewport")
		elif node.is_visible_in_tree():
			_check(screen.encloses(node.get_global_rect()), "loadout overflow " + str(node.get_global_rect()))
	for offer in shop._offers:
		if offer.synergy.visible:
			_check(offer.panel.get_global_rect().encloses(offer.synergy.get_global_rect()), "bonus stays on card")
			_check(not offer.description.get_global_rect().intersects(offer.preview.get_global_rect()), "description fits")
			_check(not offer.preview.get_global_rect().intersects(offer.synergy.get_global_rect()), "preview fits")
			_check(not offer.synergy.get_global_rect().intersects(offer.buy.get_global_rect()), "purchase fits")
	_check(shop._schools[1].current.size.x <= 234 and shop._schools[1].upcoming.size.x <= 234, "set text fits")


# 同一套检查也对导出包的中文字体运行，覆盖武器各品阶、合成对比和道具。
func _check_catalog() -> void:
	var rows := []
	for weapon in db.get_all_weapons():
		for tier in 4:
			rows.append([weapon, tier, ""])
			if tier < 3:
				rows.append([weapon, tier, "合成升级"])
	for item in db.get_all_items():
		rows.append([item, item.tier, ""])
	for start in range(0, rows.size(), slots.size()):
		for i in slots.size():
			var row: Array = rows[mini(rows.size() - 1, start + i)]
			slots[i].item_data = row[0]
			slots[i].is_weapon = row[0] is WeaponData
			slots[i].item_tier = row[1]
			hints[i] = row[2]
		_refresh()
		for frame in 2: await process_frame
		for o in shop._offers:
			for field in [o.title, o.kind, o.badge, o.lock, o.description, o.preview,
					o.synergy, o.link_summary, o.cost_line, o.buy]:
				if field.is_visible_in_tree():
					_check(o.panel.get_global_rect().encloses(field.get_global_rect()), "card overflow " + field.text)
			_check(not o.badge.get_global_rect().intersects(o.lock.get_global_rect()), "category / lock")
			_check(o.description.get_line_count() <= 2 and o.description.size.y <= 54, o.description.text)
			if o.preview.visible:
				_check(not o.description.get_global_rect().intersects(o.preview.get_global_rect()), "preview " + o.title.text)
	print("Catalog rows: ", rows.size())
