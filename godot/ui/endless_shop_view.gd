## 无尽战后的三格货架。所有价格、合法对象和扣费都由 Sim 决定。
extends Control

var game
var _content: VBoxContainer
var _head: Label
var _balance: Label
var _purchase_slot := -1
var _remove_card = null
var _message := ""


func _ready() -> void:
	name = "EndlessShop"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 150
	var shade := ColorRect.new()
	shade.color = Color(0.012, 0.027, 0.032, 0.86)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var market := Ui.panel(1.0, Color("#be9a5e"), 12, 2)
	market.custom_minimum_size = Vector2(1180, 620)
	center.add_child(market)
	var shell := Ui.vbox(16)
	market.add_child(shell)
	var header := Ui.hbox(14)
	shell.add_child(header)
	_head = Ui.title("鬼市奇货", 37)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_head)
	_balance = Ui.strong("", 23, Ui.GOLD_BRIGHT)
	header.add_child(_balance)
	shell.add_child(Ui.hline(Ui.GOLD_DIM))
	_content = Ui.vbox(12)
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(_content)
	_show_market()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return
	if event.keycode == KEY_ESCAPE:
		if _purchase_slot >= 0:
			_show_market()
		get_viewport().set_input_as_handled()
	elif event.keycode in [KEY_TAB, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		var buttons := find_children("*", "Button", true, false).filter(func(button):
			return not button.disabled and button.is_visible_in_tree())
		if not buttons.is_empty():
			var previous: bool = event.shift_pressed or event.keycode in [KEY_LEFT, KEY_UP]
			var current := buttons.find(get_viewport().gui_get_focus_owner())
			var index := posmod(current + (-1 if previous else 1), buttons.size()) if current >= 0 else 0
			buttons[index].grab_focus()
		get_viewport().set_input_as_handled()


func _clear_content() -> void:
	for item in _content.get_children():
		_content.remove_child(item)
		item.queue_free()
	_balance.text = "香火  %d" % game.sim.sun


func _show_market() -> void:
	_purchase_slot = -1
	_remove_card = null
	if has_meta("active_choice"):
		remove_meta("active_choice")
	_clear_content()
	_head.text = "鬼市奇货"
	var subtitle := "恶首已退散。闭市后开始 8 秒整备。"
	if not _message.is_empty():
		subtitle = _message
	_content.add_child(Ui.explanation(subtitle, 18))
	var shelf := Ui.hbox(13)
	shelf.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(shelf)
	var offers: Array = game.sim.endless_shop_offers()
	for index in 3:
		_add_offer(shelf, index, offers[index] if index < offers.size() else {})
	_content.add_child(Ui.hline(Ui.GOLD_DIM))
	var actions := Ui.hbox(12)
	_content.add_child(actions)
	var leave := Ui.button("存档并离开", 18, 170, 48)
	leave.pressed.connect(_save_and_leave)
	actions.add_child(leave)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	var price: int = game.sim.endless_shop_refresh_cost()
	var reroll := Ui.button("换一批 · %d 香火" % price, 18, 245, 48)
	reroll.name = "EndlessShopRefresh"
	reroll.disabled = game.sim.sun < price
	reroll.pressed.connect(_refresh_shelf)
	actions.add_child(reroll)
	var close_shop := Ui.button("闭市整备", 20, 185, 48, true)
	close_shop.name = "EndlessShopClose"
	close_shop.pressed.connect(_close_shop)
	actions.add_child(close_shop)
	close_shop.grab_focus()


func _add_offer(shelf: HBoxContainer, index: int, offer: Dictionary) -> void:
	var raw_accent = offer.get("color", Ui.GOLD_DIM)
	var accent: Color = raw_accent if raw_accent is Color else Color(String(raw_accent))
	var card := Ui.panel(0.98, accent, 9, 2)
	card.name = "EndlessShopOffer_%d" % index
	card.custom_minimum_size.x = 355
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf.add_child(card)
	card.draw.connect(func():
		card.draw_rect(Rect2(Vector2(4, 4), card.size - Vector2(8, 8)), accent, false, 2.0))
	var details := Ui.vbox(13)
	card.add_child(details)
	if String(offer.get("id", "")).is_empty():
		details.add_child(Ui.strong("此处暂无货物", 23, Ui.TEXT_DIM))
		return
	details.add_child(Ui.strong(String(offer.get("rarity_name", "")), 16, accent.lightened(0.23)))
	details.add_child(Ui.title(String(offer.name), 28, Ui.GOLD_BRIGHT))
	details.add_child(Ui.hline(accent.darkened(0.2)))
	var copy := Ui.explanation(String(offer.description), 18)
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_child(copy)
	var limit := int(offer.get("limit", 0))
	if limit > 0:
		details.add_child(Ui.label("本局限购 %d 件 · 已购 %d 件" % [limit, int(offer.get("bought", 0))], 16, Ui.TEXT_DIM))
	var price := int(offer.price)
	var buy_text := "购入 · %d 香火" % price
	if bool(offer.sold):
		buy_text = "已售罄"
	elif not bool(offer.eligible):
		buy_text = "当前无法购入"
	elif game.sim.sun < price:
		buy_text = "香火不足 · 需 %d" % price
	var buy := Ui.button(buy_text, 18, 0, 49, true)
	buy.name = "EndlessShopBuy_%d" % index
	buy.disabled = bool(offer.sold) or not bool(offer.eligible) or game.sim.sun < price
	buy.pressed.connect(_begin_purchase.bind(index))
	details.add_child(buy)


func _begin_purchase(index: int) -> void:
	var offers: Array = game.sim.endless_shop_offers()
	if index < 0 or index >= offers.size():
		return
	var offer: Dictionary = offers[index]
	if not bool(offer.eligible) or bool(offer.sold) or int(offer.price) > game.sim.sun:
		return
	var choices: Array = game.sim.endless_shop_choices(index)
	if String(offer.get("selection", "")).is_empty():
		_purchase(index, {})
	elif String(offer.id) == "restore_guardian" and choices.size() == 1:
		_purchase(index, {"target": choices[0].key})
	else:
		_purchase_slot = index
		_remove_card = null
		_show_choices(offer, choices)


func _show_choices(offer: Dictionary, choices: Array) -> void:
	_clear_content()
	_head.text = "鬼市奇货 · %s" % offer.name
	var swap := String(offer.id) == "swap_card"
	var guide := "选好目标后支付 %d 香火。" % int(offer.price)
	if swap:
		guide = "选一张要换下的牌。场上已经种下的草木会留下。" if _remove_card == null else "选一张替换的牌。确定后支付 %d 香火。" % int(offer.price)
	_content.add_child(Ui.explanation(guide, 19))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(scroll)
	var list := HFlowContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("h_separation", 9)
	list.add_theme_constant_override("v_separation", 9)
	scroll.add_child(list)
	if choices.is_empty():
		list.add_child(Ui.label("目前没有可以选择的目标。", 19, Ui.TEXT_DIM))
	for choice: Dictionary in choices:
		var button := Ui.button(String(choice.label), 17, 175, 48)
		button.pressed.connect(_choose.bind(offer, choice.key))
		list.add_child(button)
	var cancel := Ui.button("取消，返回货架", 18, 195, 48)
	cancel.name = "EndlessShopCancelChoice"
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_END
	cancel.pressed.connect(_show_market)
	_content.add_child(cancel)
	cancel.grab_focus()
	set_meta("active_choice", String(offer.id))


func _choose(offer: Dictionary, key) -> void:
	if String(offer.id) == "swap_card" and _remove_card == null:
		_remove_card = key
		_show_choices(offer, game.sim.endless_shop_choices(_purchase_slot, {"remove": _remove_card}))
		return
	var payload := {"target": key}
	if _remove_card != null:
		payload["remove"] = _remove_card
	_purchase(_purchase_slot, payload)


func _purchase(index: int, payload: Dictionary) -> void:
	if game.sim.buy_endless_item(index, payload):
		game.save_run()
		game.hud.refresh()
		game.play_sfx("click")
		_message = "已购入奇货，该货位已售罄。"
	else:
		_message = "这件货物暂时无法购入，香火没有扣除。"
	_show_market()


func _refresh_shelf() -> void:
	if game.sim.roll_endless_shop():
		game.save_run()
		game.play_sfx("click")
		_message = "货架已经换上新货。"
	else:
		_message = "现在无法换货，香火没有扣除。"
	_show_market()


func _close_shop() -> void:
	game.sim.close_endless_shop()
	game.save_run()
	game.play_sfx("click")
	hide()
	game.hud.refresh()


func _save_and_leave() -> void:
	game.save_run()
	game.show_menu()
