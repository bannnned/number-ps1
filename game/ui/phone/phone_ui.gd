extends CanvasLayer
## UI телефона: панель с вкладками «Чаты» / «Галерея», полный просмотр фото,
## уведомление о вибрации. Строится программно. Открытие — Phone.toggle() (Tab).

const VIEWFINDER := preload("res://ui/viewfinder/viewfinder.gd")

var _root: Control
var _panel: Panel
var _header: Label
var _content: Control
var _chat_scroll: ScrollContainer
var _chat_vbox: VBoxContainer
var _choices_hbox: HBoxContainer
var _gallery_list: HFlowContainer
var _photo_detail: Control
var _photo_view: TextureRect
var _photo_note: Label
var _btn_navesti: Button
var _notify: Label
var _current_thread := "friend"
var _current_photo := ""
var _viewfinder: CanvasLayer
var _photo_zoom := 1.0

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

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_notify = Label.new()
	_notify.text = "Телефон вибрирует [Tab]"
	_notify.position = Vector2(70, 222)
	_notify.add_theme_font_size_override("font_size", 8)
	_notify.add_theme_color_override("font_color", Color(0.95, 0.95, 0.7))
	_root.add_child(_notify)

	_panel = Panel.new()
	_panel.position = Vector2(20, 18)
	_panel.size = Vector2(280, 196)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_panel)

	_header = Label.new()
	_header.position = Vector2(8, 4)
	_header.add_theme_font_size_override("font_size", 10)
	_panel.add_child(_header)

	_content = Control.new()
	_content.position = Vector2(6, 18)
	_content.size = Vector2(268, 146)
	_panel.add_child(_content)

	_chat_scroll = ScrollContainer.new()
	_chat_scroll.position = Vector2.ZERO
	_chat_scroll.size = Vector2(268, 116)
	_chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.add_child(_chat_scroll)
	_chat_vbox = VBoxContainer.new()
	_chat_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_vbox.add_theme_constant_override("separation", 2)
	_chat_scroll.add_child(_chat_vbox)

	_choices_hbox = HBoxContainer.new()
	_choices_hbox.position = Vector2(0, 120)
	_choices_hbox.size = Vector2(268, 22)
	_content.add_child(_choices_hbox)

	_gallery_list = HFlowContainer.new()
	_gallery_list.position = Vector2.ZERO
	_gallery_list.size = Vector2(268, 146)
	_gallery_list.add_theme_constant_override("h_separation", 4)
	_gallery_list.add_theme_constant_override("v_separation", 4)
	_gallery_list.visible = false
	_content.add_child(_gallery_list)

	_photo_detail = Control.new()
	_photo_detail.position = Vector2.ZERO
	_photo_detail.size = Vector2(268, 146)
	_photo_detail.visible = false
	_content.add_child(_photo_detail)

	_photo_view = TextureRect.new()
	_photo_view.position = Vector2(0, 0)
	_photo_view.size = Vector2(180, 135)
	_photo_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_photo_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_photo_view.gui_input.connect(_on_photo_input)
	_photo_detail.add_child(_photo_view)

	_photo_note = Label.new()
	_photo_note.position = Vector2(184, 8)
	_photo_note.size = Vector2(82, 100)
	_photo_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_photo_note.add_theme_font_size_override("font_size", 8)
	_photo_detail.add_child(_photo_note)

	_btn_navesti = Button.new()
	_btn_navesti.text = "Навестись"
	_btn_navesti.position = Vector2(184, 112)
	_btn_navesti.size = Vector2(80, 22)
	_btn_navesti.add_theme_font_size_override("font_size", 8)
	_btn_navesti.pressed.connect(_open_viewfinder)
	_photo_detail.add_child(_btn_navesti)

	# Нижняя панель вкладок
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(6, 168)
	tabs.size = Vector2(268, 24)
	_panel.add_child(tabs)
	var b_chats := _tab_button("Чаты", func(): _show_tab("chat"))
	var b_gal := _tab_button("Галерея", func(): _show_tab("gallery"))
	var b_close := _tab_button("Закрыть", func(): Phone.toggle())
	tabs.add_child(b_chats)
	tabs.add_child(b_gal)
	tabs.add_child(b_close)

func _tab_button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 9)
	b.pressed.connect(on_press)
	return b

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
	if not _chat_scroll.visible:
		return
	for c in _chat_vbox.get_children():
		c.queue_free()
	var t: Dictionary = Phone.threads[_current_thread]
	for m in t["messages"]:
		var l := Label.new()
		l.text = ("Ты: " if m["from"] == "me" else t["name"] + ": ") + str(m["text"])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(250, 0)
		l.add_theme_font_size_override("font_size", 8)
		_chat_vbox.add_child(l)
	for c in _choices_hbox.get_children():
		c.queue_free()
	var i := 0
	for choice in t["choices"]:
		var b := Button.new()
		b.text = str(choice)
		b.add_theme_font_size_override("font_size", 8)
		var idx := i
		b.pressed.connect(func():
			for c in _choices_hbox.get_children():
				c.queue_free()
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
		var data: Dictionary = PhotoRegistry.get_photo(id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(58, 44)
		b.icon = await PhotoRegistry.get_photo_texture(id)
		b.expand_icon = true
		b.add_theme_font_size_override("font_size", 8)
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

# --- Открытие/закрытие -------------------------------------------------

func _on_phone_opened() -> void:
	visible = true
	_notify.visible = false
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
	_panel.visible = false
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
	_panel.visible = true
	if not TestHarness.test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	TestHarness.log_event("viewfinder_close", {})
