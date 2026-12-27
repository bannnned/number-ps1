extends CanvasLayer
## Телефон: корпус с рамкой, статус-бар, пузыри чата, галерея, зум.
## При открытии мир затемняется — тексты на телефоне не смешиваются с миром.

const VIEWFINDER := preload("res://ui/viewfinder/viewfinder.gd")

var _root: Control
var _backdrop: ColorRect
var _body: Panel
var _screen: Control
var _status: Label
var _header: Label
var _chat_scroll: ScrollContainer
var _chat_vbox: VBoxContainer
var _choices_hbox: HBoxContainer
var _gallery_list: GridContainer
var _photo_detail: Control
var _photo_view: TextureRect
var _photo_note: Label
var _btn_navesti: Button
var _notify: Label
var _current_thread := "friend"
var _current_photo := ""
var _viewfinder: CanvasLayer
var _photo_zoom := 1.0
var _th_friend_btn: Button
var _th_unknown_btn: Button
var _input_bar: Panel

## Переключение чата: Друг / Неизвестный аккаунт.
func _switch_thread(thread_id: String) -> void:
	if _current_thread == thread_id:
		return
	_current_thread = thread_id
	_show_tab("chat")
	TestHarness.log_event("chat_opened", {"thread": thread_id})

func _ready() -> void:
	layer = 20
	_build()
	visible = false
	Phone.phone_opened.connect(_on_phone_opened)
	Phone.phone_closed.connect(_on_phone_closed)
	Phone.push_received.connect(_on_push)
	Phone.chat_updated.connect(func(_t): _refresh_chat())
	TestHarness.log_event("phone_ui_ready", {})

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("phone") and not TestHarness.test_mode:
		if _viewfinder != null and _viewfinder.visible:
			_close_viewfinder()
		else:
			Phone.toggle()
			get_viewport().set_input_as_handled()

func _style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	return s

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Затемнение мира под телефоном
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0, 0, 0, 0.55)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_backdrop)

	# Уведомление о вибрации
	_notify = Label.new()
	_notify.text = "Телефон вибрирует [Tab]"
	_notify.position = Vector2(196, 4)
	_notify.add_theme_font_size_override("font_size", 8)
	_notify.add_theme_color_override("font_color", Color(0.95, 0.95, 0.7))
	_root.add_child(_notify)

	# Корпус телефона
	_body = Panel.new()
	_body.add_theme_stylebox_override("panel", _style(Color(0.08, 0.09, 0.11), Color(0.5, 0.53, 0.58), 6))
	_body.position = Vector2(38, 8)
	_body.size = Vector2(244, 224)
	_body.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_body)

	# Экран
	_screen = Control.new()
	_screen.position = Vector2(6, 6)
	_screen.size = Vector2(232, 212)
	_body.add_child(_screen)
	var screen_bg := Panel.new()
	screen_bg.add_theme_stylebox_override("panel", _style(Color(0.043, 0.078, 0.102), Color(0.25, 0.27, 0.3), 3))
	screen_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(screen_bg)

	# Статус-бар
	_status = Label.new()
	_status.position = Vector2(6, 2)
	_status.size = Vector2(220, 10)
	_status.add_theme_font_size_override("font_size", 7)
	_status.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7))
	_screen.add_child(_status)

	# Строка переключения чатов (правее заголовка)
	var th_friend := Button.new()
	th_friend.text = "Друг"
	th_friend.position = Vector2(146, 10)
	th_friend.size = Vector2(40, 13)
	th_friend.add_theme_font_size_override("font_size", 7)
	th_friend.add_theme_stylebox_override("normal", _style(Color(0.1, 0.11, 0.13), Color(0.3, 0.32, 0.36), 2))
	th_friend.pressed.connect(func(): _switch_thread("friend"))
	_screen.add_child(th_friend)
	var th_unknown := Button.new()
	th_unknown.text = "Неизвестный"
	th_unknown.position = Vector2(188, 10)
	th_unknown.size = Vector2(42, 13)
	th_unknown.add_theme_font_size_override("font_size", 7)
	th_unknown.add_theme_stylebox_override("normal", _style(Color(0.1, 0.11, 0.13), Color(0.3, 0.32, 0.36), 2))
	th_unknown.pressed.connect(func(): _switch_thread("unknown"))
	_screen.add_child(th_unknown)
	_th_friend_btn = th_friend
	_th_unknown_btn = th_unknown

	# Заголовок
	_header = Label.new()
	_header.position = Vector2(6, 12)
	_header.add_theme_font_size_override("font_size", 9)
	_header.add_theme_color_override("font_color", Color(0.85, 0.88, 0.92))
	_screen.add_child(_header)

	var content_top := 24
	var content_h := 158

	# Чат
	_chat_scroll = ScrollContainer.new()
	_chat_scroll.position = Vector2(4, content_top)
	_chat_scroll.size = Vector2(224, content_h - 26)
	_chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_screen.add_child(_chat_scroll)
	_chat_vbox = VBoxContainer.new()
	_chat_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_vbox.add_theme_constant_override("separation", 3)
	_chat_scroll.add_child(_chat_vbox)

	# Поле «Сообщение…» (андроид-стиль, декоративное)
	_input_bar = Panel.new()
	_input_bar.add_theme_stylebox_override("panel", _style(Color(0.165, 0.224, 0.259), Color(0.25, 0.3, 0.33), 10))
	_input_bar.position = Vector2(4, content_top + content_h - 24)
	_input_bar.size = Vector2(224, 20)
	_screen.add_child(_input_bar)
	var input_label := Label.new()
	input_label.text = "Сообщение"
	input_label.position = Vector2(8, 4)
	input_label.add_theme_font_size_override("font_size", 8)
	input_label.add_theme_color_override("font_color", Color(0.55, 0.6, 0.62))
	_input_bar.add_child(input_label)
	var send_btn := Button.new()
	send_btn.text = "▶"
	send_btn.position = Vector2(198, 2)
	send_btn.size = Vector2(16, 16)
	send_btn.add_theme_font_size_override("font_size", 7)
	send_btn.add_theme_stylebox_override("normal", _style(Color(0.0, 0.36, 0.29), Color(0.0, 0.45, 0.37), 8))
	_input_bar.add_child(send_btn)

	_choices_hbox = HBoxContainer.new()
	_choices_hbox.position = Vector2(4, content_top + content_h - 46)
	_choices_hbox.size = Vector2(224, 18)
	_screen.add_child(_choices_hbox)

	# Галерея
	_gallery_list = GridContainer.new()
	_gallery_list.columns = 4
	_gallery_list.position = Vector2(4, content_top)
	_gallery_list.add_theme_constant_override("h_separation", 4)
	_gallery_list.add_theme_constant_override("v_separation", 4)
	_gallery_list.visible = false
	_screen.add_child(_gallery_list)

	# Полный просмотр фото
	_photo_detail = Control.new()
	_photo_detail.position = Vector2.ZERO
	_photo_detail.size = Vector2(232, 212)
	_photo_detail.visible = false
	_screen.add_child(_photo_detail)

	_photo_view = TextureRect.new()
	_photo_view.position = Vector2(4, content_top)
	_photo_view.size = Vector2(152, 114)
	_photo_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_photo_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_photo_view.gui_input.connect(_on_photo_input)
	_photo_detail.add_child(_photo_view)

	_photo_note = Label.new()
	_photo_note.position = Vector2(160, content_top + 4)
	_photo_note.size = Vector2(70, 96)
	_photo_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_photo_note.add_theme_font_size_override("font_size", 7)
	_photo_detail.add_child(_photo_note)

	_btn_navesti = Button.new()
	_btn_navesti.text = "Навестись"
	_btn_navesti.position = Vector2(160, content_top + 104)
	_btn_navesti.size = Vector2(68, 16)
	_btn_navesti.add_theme_font_size_override("font_size", 8)
	_btn_navesti.pressed.connect(_open_viewfinder)
	_photo_detail.add_child(_btn_navesti)

	# Нижняя навигация
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(4, 192)
	tabs.size = Vector2(224, 16)
	_screen.add_child(tabs)
	var b_chats := _tab_button("Чаты", func(): _show_tab("chat"))
	var b_gal := _tab_button("Галерея", func(): _show_tab("gallery"))
	var b_close := _tab_button("Свернуть", func(): Phone.toggle())
	tabs.add_child(b_chats)
	tabs.add_child(b_gal)
	tabs.add_child(b_close)

func _tab_button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 8)
	b.add_theme_stylebox_override("normal", _style(Color(0.078, 0.086, 0.098), Color(0.3, 0.32, 0.36), 8))
	b.add_theme_stylebox_override("hover", _style(Color(0.13, 0.14, 0.16), Color(0.45, 0.5, 0.55), 8))
	b.pressed.connect(on_press)
	return b

## Пузырь чата в стиле Android-мессенджера: свои — зелёные справа, чужие — серые слева.
func _bubble(from: String, text: String) -> Control:
	var row := HBoxContainer.new()
	var bubble := PanelContainer.new()
	var mine := from == "me"
	var s := _style(
		Color(0.0, 0.36, 0.29, 0.97) if mine else Color(0.125, 0.173, 0.2, 0.97),
		Color(0.0, 0.45, 0.37, 0.6) if mine else Color(0.22, 0.26, 0.29, 0.6), 9)
	if mine:
		s.corner_radius_bottom_right = 2
	else:
		s.corner_radius_bottom_left = 2
	s.content_margin_left = 5
	s.content_margin_right = 5
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	bubble.add_theme_stylebox_override("panel", s)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(110, 0)
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", Color(0.91, 0.93, 0.92))
	bubble.add_child(l)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if mine:
		row.add_child(spacer)
		row.add_child(bubble)
	else:
		row.add_child(bubble)
		row.add_child(spacer)
	return row

# --- Состояния экранов -------------------------------------------------

func _show_tab(tab: String) -> void:
	_chat_scroll.visible = tab == "chat"
	_choices_hbox.visible = tab == "chat"
	_gallery_list.visible = tab == "gallery"
	_photo_detail.visible = false
	_header.text = "ТЕЛЕФОН" if tab == "gallery" else Phone.threads[_current_thread]["name"]
	if tab == "chat":
		_refresh_chat()
	else:
		_refresh_gallery()

func _refresh_chat() -> void:
	if _th_unknown_btn != null:
		var pending: bool = Phone.threads.get("unknown", {}).get("choices", []).size() > 0
		_th_unknown_btn.text = "Неизвестный •" if pending else "Неизвестный"
	if not _chat_scroll.visible:
		return
	for c in _chat_vbox.get_children():
		c.queue_free()
	var t: Dictionary = Phone.threads[_current_thread]
	for m in t["messages"]:
		_chat_vbox.add_child(_bubble(m["from"], str(m["text"])))
	for c in _choices_hbox.get_children():
		c.queue_free()
	var i := 0
	for choice in t["choices"]:
		var b := Button.new()
		b.text = "%d. %s" % [i + 1, str(choice)]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 8)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", _style(Color(0.1, 0.12, 0.16), Color(0.35, 0.4, 0.5), 3))
		var idx := i
		b.pressed.connect(func():
			Phone.add_message(_current_thread, "me", choice)
			Phone.set_choices(_current_thread, [])
			Phone.choice_sent.emit(_current_thread, idx)
			TestHarness.log_event("chat_choice", {"thread": _current_thread, "index": idx}))
		_choices_hbox.add_child(b)
		i += 1
	await get_tree().process_frame
	_chat_scroll.scroll_vertical = 100000

func _refresh_gallery() -> void:
	for c in _gallery_list.get_children():
		c.queue_free()
	for id in Phone.gallery:
		var b := Button.new()
		b.custom_minimum_size = Vector2(50, 38)
		b.icon = await PhotoRegistry.get_photo_texture(id)
		b.expand_icon = true
		b.add_theme_stylebox_override("normal", _style(Color(0.05, 0.06, 0.08), Color(0.3, 0.32, 0.36), 2))
		var pid := id
		b.pressed.connect(func(): _show_photo(pid))
		_gallery_list.add_child(b)

func _show_photo(id: String) -> void:
	_current_photo = id
	var data: Dictionary = PhotoRegistry.get_photo(id)
	_photo_detail.visible = true
	_gallery_list.visible = false
	_photo_zoom = 1.0
	_photo_view.scale = Vector2.ONE
	_photo_view.texture = await PhotoRegistry.get_photo_texture(id)
	_photo_note.text = data.get("note", "")
	_btn_navesti.visible = data.get("functional", false) and not PhotoRegistry.is_identified(id)

## Колесо мыши — зум фото в полном просмотре.
func _on_photo_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_photo_zoom = clampf(_photo_zoom + 0.25, 1.0, 4.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_photo_zoom = clampf(_photo_zoom - 0.25, 1.0, 4.0)
		else:
			return
		_photo_view.scale = Vector2(_photo_zoom, _photo_zoom)
		_photo_view.pivot_offset = _photo_view.size / 2.0
		get_viewport().set_input_as_handled()

# --- Открытие/закрытие -------------------------------------------------

func _on_phone_opened() -> void:
	visible = true
	_notify.visible = false
	var now := Time.get_time_dict_from_system()
	_status.text = "%02d:%02d              signal ▮▮▮   87%%" % [now["hour"], now["minute"]]
	# Автооткрытие чата с ожидающим выбором — иначе игрок его не найдёт.
	if Phone.threads.get("unknown", {}).get("choices", []).size() > 0:
		_current_thread = "unknown"
	else:
		_current_thread = "friend"
	_show_tab("chat")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_phone_closed() -> void:
	_photo_detail.visible = false
	visible = false
	_close_viewfinder(true)
	if not TestHarness.test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_push(_photo_id: String) -> void:
	if not Phone.is_open:
		_notify.visible = true

func _process(delta: float) -> void:
	if _notify.visible:
		var t := Time.get_ticks_msec() / 1000.0
		_notify.modulate.a = 0.5 + 0.5 * sin(t * 6.0)

# --- Viewfinder ---------------------------------------------------------

func _open_viewfinder() -> void:
	if _viewfinder == null:
		_viewfinder = VIEWFINDER.new()
		add_child(_viewfinder)
	PhotoRegistry.start_search(_current_photo)
	_body.visible = false
	_backdrop.visible = false
	_notify.visible = false
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_viewfinder.open(_current_photo)
	_viewfinder.finished.connect(_close_viewfinder, CONNECT_ONE_SHOT)
	TestHarness.log_event("viewfinder_open", {"photo": _current_photo})

func _close_viewfinder(silent: bool = false) -> void:
	if _viewfinder == null or not _viewfinder.visible:
		return
	PhotoRegistry.cancel_search()
	_viewfinder.close()
	visible = true
	_body.visible = true
	_backdrop.visible = true
	if not TestHarness.test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	TestHarness.log_event("viewfinder_close", {})
