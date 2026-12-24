extends Control
const Inventory = preload("res://scripts/inventory.gd")
var hovered_id := ""
var drop_point := Vector2i(-1,-1)
var drop_item: Dictionary = {}
var drop_valid := false
signal selected(id: String)
signal placed(data: Dictionary, point: Vector2i)
signal shortcut(id: String, equip: bool)
signal sound(cue: String)
var section := ""
var in_camp := false
var items: Array = []
var bounds := Vector2i(6,5)
var cell := 44.0
var font: Font
var selected_id := ""

var editable := true
var catalog: Dictionary

func _ready() -> void:
	custom_minimum_size = Vector2(bounds)*cell
	size_flags_horizontal = SIZE_SHRINK_BEGIN
	size_flags_vertical = SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	mouse_exited.connect(func(): hovered_id=""; drop_item={}; queue_redraw())

func at(point: Vector2i) -> String:
	for item in items:
		if Rect2i(Vector2i(int(item.x),int(item.y)),Vector2i(int(item.w),int(item.h))).has_point(point):
			return str(item.id)
	return ""

func _get_tooltip(position_value: Vector2) -> String:
	var id := at(Vector2i(position_value/cell))
	for item in items:
		if item.id==id:
			var result := "%s +%d · %s\n出售 %d金币 / 每格 %.1f金币\n占用 %d×%d格" % [item.name,item.level,catalog.rarities[int(item.rarity)].name,item.value,float(item.value)/(item.w*item.h),item.w,item.h]
			for affix in item.affixes+([item.enchantment] if item.has("enchantment") else []):
				result += "\n%s +%d" % [affix.label,affix.value]
			if not editable:
				return result
			return result+"\n点击查看 · 拖拽整理 · R旋转"
	return "空闲格 · 将装备拖到这里" if editable else ""

func _notification(what: int) -> void:
	if what==NOTIFICATION_DRAG_END:
		drop_item = {}
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hovered_id = at(Vector2i(event.position/cell))
		queue_redraw()
	if not editable or not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	var id := at(Vector2i(event.position/cell))
	if not id.is_empty():
		selected.emit(id)
		if in_camp and (event.ctrl_pressed or event.double_click):
			shortcut.emit(id,not event.ctrl_pressed)
		else:
			sound.emit("click")

func _get_drag_data(position_value: Vector2) -> Variant:
	if not editable:
		return null
	var start := Vector2i(position_value/cell)
	var id := at(start)
	for item in items:
		if item.id!=id:
			continue
		var preview := Label.new()
		preview.text = str(item.name)+"  [R]"
		preview.add_theme_font_override("font",font)
		preview.add_theme_color_override("font_shadow_color",Color.BLACK)
		preview.mouse_filter = MOUSE_FILTER_IGNORE
		var holder := Control.new()
		holder.add_child(preview)
		preview.position = Vector2(12,-34)
		set_drag_preview(holder)
		selected.emit(id)
		sound.emit("pickup")
		return {"kind":"gear","id":id,"origin":section,"item":item.duplicate(),
			"anchor":start-Vector2i(int(item.x),int(item.y)),"rotated":false}
	return null

func _can_drop_data(position_value: Vector2,data: Variant) -> bool:
	if not editable or not data is Dictionary or data.get("kind")!="gear":
		return false
	if data.origin!=section and not in_camp:
		return false
	drop_point = Vector2i(position_value/cell)-data.anchor
	drop_item = data.item
	drop_valid = Inventory.fits(items,drop_item,drop_point,bounds,data.id if data.origin==section else "")
	queue_redraw()
	return drop_valid

func _drop_data(position_value: Vector2,data: Variant) -> void:
	if _can_drop_data(position_value,data):
		placed.emit(data,drop_point)

func _draw() -> void:
	for y in range(bounds.y):
		for x in range(bounds.x):
			draw_rect(Rect2(Vector2(x,y)*cell,Vector2.ONE*(cell-2)),Color("192e3b") if (x+y)%2 else Color("172935"))
	for item in items:
		var rect := Rect2(Vector2(float(item.x),float(item.y))*cell+Vector2.ONE,Vector2(float(item.w),float(item.h))*cell-Vector2.ONE*4)
		var color := Color(str(catalog.rarities[int(item.rarity)].color))
		draw_rect(rect,Color(color,0.38 if item.id==hovered_id else 0.21))
		draw_rect(rect,color if item.id == selected_id else Color(color,0.45),false,2 if item.id == selected_id else 1)
		var center_value := rect.get_center()
		var radius := minf(rect.size.x,rect.size.y)*0.31
		if rect.size.y>75:
			center_value.y += 4
		if item.type == "weapon":
			var axis := Vector2(0.43,-0.9) if item.h>item.w else Vector2(0.9,-0.43)
			var side := axis.orthogonal()
			var grip := center_value-axis*radius*0.55
			draw_line(center_value-axis*radius,grip,color,4)
			draw_line(grip-side*radius*0.45,grip+side*radius*0.45,color,3)
			draw_colored_polygon(PackedVector2Array([grip-side*radius*0.16,center_value+axis*radius,grip+side*radius*0.16]),color)
			draw_line(grip,center_value+axis*radius,color.lightened(0.6),1.5)
		elif item.type == "armor":
			var shape := PackedVector2Array()
			for p in [Vector2(-1,-0.65),Vector2(-0.4,-1),Vector2(0,-0.55),Vector2(0.4,-1),Vector2(1,-0.65),Vector2(0.67,0),Vector2(0.68,0.74),Vector2(0,1),Vector2(-0.68,0.74),Vector2(-0.67,0),Vector2(-1,-0.65)]:
				shape.append(center_value+p*radius)
			draw_colored_polygon(shape,Color(color,0.45))
			draw_polyline(shape,color,2,true)
			draw_line(center_value-Vector2(0,radius*0.55),center_value+Vector2(0,radius),color,2)
		else:
			draw_arc(center_value+Vector2(0,3),radius*0.74,0,TAU,36,color,3,true)
			draw_circle(center_value-Vector2(0,radius*0.62),radius*0.32,color.lightened(0.45))
		if rect.size.x >= 70 and rect.size.y>75:
			draw_string(font,rect.position+Vector2(5,16),str(item.name).left(5),HORIZONTAL_ALIGNMENT_LEFT,rect.size.x-10,12,color)
		if item.level>0:
			draw_string(font,rect.end-Vector2(23,4),"+"+str(item.level),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
		if item.get("locked",false):
			var lock_pos := rect.position+Vector2(9,rect.size.y-9)
			draw_arc(lock_pos-Vector2(0,2),3,PI,TAU,10,Color("ffd699"),2)
			draw_rect(Rect2(lock_pos-Vector2(5,2),Vector2(10,7)),Color("ffd699"))
		if item.get("found",false):
			draw_circle(rect.position+Vector2(rect.size.x-6,6),3,Color("6fe1c5"))

	if not drop_item.is_empty():
		var footprint := Rect2(Vector2(drop_point)*cell,Vector2(float(drop_item.w),float(drop_item.h))*cell)
		var tint := Color("7de7bf") if drop_valid else Color("ee8795")
		draw_rect(footprint,Color(tint,0.25))
		draw_rect(footprint,tint,false,2)
