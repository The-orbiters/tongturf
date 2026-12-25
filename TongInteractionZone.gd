class_name TongInteractionZone
extends Area3D
## Reusable 3D interaction trigger ("Area3D") for "Tong & Turf"
## (Godot 4.3+, Compatibility renderer — Desktop Web & Android).
##
## Displays a clean floating 3D prompt ("Order Cha & Snacks", "Sit & Play Carrom",
## "Explore Para") when the player walks near or hovers/taps the object in 3D space.

signal interacted(player: Node3D, zone: TongInteractionZone)
signal proximity_changed(in_range: bool, zone: TongInteractionZone)

enum ZoneAction {
	ORDER_CHA,
	ADDA_BENCH,
	EXPLORE_PARA,
	ENTER_TONG,
	EXIT_TONG,
	PLAY_CARROM_2D,
	PLAY_LUDO_2D,
	MUDIR_SHOP,
	PLAY_CHESS_2D,
	PLAY_FISHING_3D,
	PLAY_BADMINTON_3D,
	PLAY_SHAP_LUDO,
	ROOFTOP_BBQ,
	PLAY_SHOLO_GUTI,
	ROOFTOP_FIREWORKS,
	FISH_MARKET,
	CUSTOM,
}

@export_group("Prompt Display")
@export var prompt_text: String = "Order Cha & Snacks"
@export var prompt_text_bn: String = ""
@export var key_hint: String = "[E] or Tap"
@export var zone_action: ZoneAction = ZoneAction.ORDER_CHA
## Height above this Area3D's origin where the floating prompt hovers.
@export var prompt_height: float = 1.65
@export var prompt_color: Color = Color(1.0, 0.90, 0.56)
## If true, shows a subtle dimmed hint even from afar; brightens when in range.
@export var show_subtle_distant_marker: bool = true

@export_group("Trigger & Bench Link")
## Auto-creates a SphereShape3D collider if this Area3D has no CollisionShape3D child.
@export var auto_trigger_radius: float = 1.65
## Optional seat Node3D (used when zone_action == ADDA_BENCH to snap player onto bench).
@export var seat_anchor_path: NodePath

var player_in_range: bool = false
var _player_ref: Node3D
var _hovered: bool = false
var _prompt_root: Node3D
var _prompt_label: Label3D
var _hint_label: Label3D
var _bob_time: float = 0.0
var _prompt_visibility_blend: float = 0.0


func _ready() -> void:
	add_to_group("tong_interaction_zone")
	input_ray_pickable = true
	monitoring = true
	monitorable = false

	if not _has_collision_shape():
		_create_default_trigger_shape()

	_build_floating_prompt()

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	input_event.connect(_on_area_input_event)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

	var gs := get_node_or_null("/root/GameState")
	if gs and gs.has_signal("language_changed"):
		gs.language_changed.connect(func(_l: String) -> void: _update_localized_prompt())
	_update_localized_prompt()


func get_display_prompt() -> String:
	return prompt_text_bn if not prompt_text_bn.is_empty() else prompt_text


func _update_localized_prompt() -> void:
	if is_instance_valid(_prompt_label):
		_prompt_label.text = get_display_prompt()
	if is_instance_valid(_hint_label):
		_hint_label.text = "[E] অথবা ট্যাপ করুন"


func _process(delta: float) -> void:
	_bob_time += delta
	var should_show := player_in_range or _hovered
	var target_blend := 1.0 if should_show else (0.28 if show_subtle_distant_marker else 0.0)
	_prompt_visibility_blend = lerpf(_prompt_visibility_blend, target_blend, clampf(delta * 9.0, 0.0, 1.0))

	if is_instance_valid(_prompt_root):
		_prompt_root.visible = _prompt_visibility_blend > 0.03
		_prompt_root.position.y = prompt_height + sin(_bob_time * 2.6) * 0.055
		var s := lerpf(0.78, 1.04 if _hovered else 1.0, _prompt_visibility_blend)
		_prompt_root.scale = Vector3.ONE * s

	if is_instance_valid(_prompt_label):
		var c := prompt_color
		c.a = _prompt_visibility_blend
		_prompt_label.modulate = c

	if is_instance_valid(_hint_label):
		_hint_label.visible = should_show
		var hc := Color(0.92, 0.96, 1.0, _prompt_visibility_blend)
		_hint_label.modulate = hc


func _unhandled_input(event: InputEvent) -> void:
	if not player_in_range:
		return
	if _is_ui_blocking():
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E or event.physical_keycode == KEY_F or event.physical_keycode == KEY_ENTER:
			trigger_interaction(_player_ref)
			get_viewport().set_input_as_handled()


## Fires the interaction (called by key press, 3D tap/click, or mobile HUD button).
func trigger_interaction(actor: Node3D = null) -> void:
	var target_player := actor if is_instance_valid(actor) else _resolve_player()
	if _is_ui_blocking():
		return

	# If this is an Adda Bench zone with a seat anchor, smoothly sit the player down!
	if zone_action == ZoneAction.ADDA_BENCH and target_player is ParaPlayer:
		var seat := get_seat_anchor()
		if is_instance_valid(seat):
			(target_player as ParaPlayer).sit_at_bench(seat)

	interacted.emit(target_player, self)


func get_seat_anchor() -> Node3D:
	if not seat_anchor_path.is_empty():
		return get_node_or_null(seat_anchor_path) as Node3D
	return null


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") or body is ParaPlayer:
		_player_ref = body
		player_in_range = true
		proximity_changed.emit(true, self)


func _on_body_exited(body: Node3D) -> void:
	if body == _player_ref or body.is_in_group("player"):
		player_in_range = false
		proximity_changed.emit(false, self)


func _on_mouse_entered() -> void:
	_hovered = true


func _on_mouse_exited() -> void:
	_hovered = false


func _on_area_input_event(_camera: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if _is_ui_blocking():
		return

	var tapped := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tapped = true
	elif event is InputEventScreenTouch and event.pressed:
		tapped = true

	if tapped:
		trigger_interaction(_resolve_player())
		get_viewport().set_input_as_handled()


func _resolve_player() -> Node3D:
	if is_instance_valid(_player_ref):
		return _player_ref
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0] is Node3D:
		_player_ref = players[0]
		return _player_ref
	return null


func _is_ui_blocking() -> bool:
	var p := _resolve_player()
	if p is ParaPlayer:
		return (p as ParaPlayer).ui_blocks_movement
	return false


func _has_collision_shape() -> bool:
	for child in get_children():
		if child is CollisionShape3D:
			return true
	return false


func _create_default_trigger_shape() -> void:
	var col := CollisionShape3D.new()
	col.name = "TriggerShape"
	var sphere := SphereShape3D.new()
	sphere.radius = auto_trigger_radius
	col.shape = sphere
	col.position = Vector3(0.0, 0.85, 0.0)
	add_child(col)


func _build_floating_prompt() -> void:
	_prompt_root = Node3D.new()
	_prompt_root.name = "FloatingPrompt"
	_prompt_root.position = Vector3(0.0, prompt_height, 0.0)
	add_child(_prompt_root)

	var bn_font: Font = load("res://fonts/KohinoorBangla.ttc") if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc") else null

	_prompt_label = Label3D.new()
	if bn_font:
		_prompt_label.font = bn_font
	_prompt_label.name = "PromptTitle"
	_prompt_label.text = prompt_text
	_prompt_label.font_size = 38
	_prompt_label.pixel_size = 0.0046
	_prompt_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_label.shaded = false
	_prompt_label.no_depth_test = true
	_prompt_label.render_priority = 10
	_prompt_label.modulate = prompt_color
	_prompt_label.outline_size = 10
	_prompt_label.outline_modulate = Color(0.06, 0.09, 0.12, 0.92)
	_prompt_root.add_child(_prompt_label)

	_hint_label = Label3D.new()
	if bn_font:
		_hint_label.font = bn_font
	_hint_label.name = "PromptHint"
	_hint_label.text = key_hint
	_hint_label.font_size = 24
	_hint_label.pixel_size = 0.0038
	_hint_label.position = Vector3(0.0, -0.22, 0.0)
	_hint_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hint_label.shaded = false
	_hint_label.no_depth_test = true
	_hint_label.render_priority = 10
	_hint_label.modulate = Color(0.92, 0.96, 1.0, 0.95)
	_hint_label.outline_size = 8
	_hint_label.outline_modulate = Color(0.05, 0.08, 0.10, 0.92)
	_prompt_root.add_child(_hint_label)
