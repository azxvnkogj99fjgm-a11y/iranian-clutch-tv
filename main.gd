extends Node2D

# ==================== CONFIG ====================
const SCREEN_MENU := 0
const SCREEN_GARAGE := 1
const SCREEN_SHOP := 2
const SCREEN_DRIVE := 3

const CARS := {
    "peykan": {"name": "پیکان",     "max_speed": 140.0, "accel": 48.0, "price": 0},
    "pride":  {"name": "پراید",     "max_speed": 160.0, "accel": 55.0, "price": 0},
    "405":    {"name": "پژو ۴۰۵",   "max_speed": 180.0, "accel": 60.0, "price": 40000},
    "pars":   {"name": "پژو پارس",  "max_speed": 195.0, "accel": 65.0, "price": 70000},
    "samand": {"name": "سمند",      "max_speed": 210.0, "accel": 68.0, "price": 100000},
    "zantia": {"name": "زانتیا",    "max_speed": 225.0, "accel": 72.0, "price": 150000},
}

const PAINTS := [
    Color(0.90, 0.85, 0.70),
    Color(0.95, 0.95, 0.95),
    Color(0.13, 0.13, 0.13),
    Color(0.70, 0.10, 0.10),
    Color(0.10, 0.30, 0.70),
    Color(0.10, 0.50, 0.20),
    Color(0.55, 0.55, 0.60),
    Color(0.85, 0.55, 0.15),
]

const GEAR_MAX := {-1: -30.0, 0: 0.0, 1: 40.0, 2: 70.0, 3: 100.0, 4: 140.0, 5: 180.0, 6: 220.0}
const GEAR_ACC := {-1:  30.0, 0: 0.0, 1: 75.0, 2: 60.0, 3: 45.0,  4: 35.0,  5: 28.0,  6: 22.0}

const IDLE_RPM := 800.0
const MAX_RPM := 7000.0
const STALL_RPM := 500.0
const ENGINE_BRAKE := 25.0
const BRAKE_DECEL := 180.0
const PIXELS_PER_KMH := 1.6
const STEER_SPEED := 2.2
const ROAD_SPACING := 800.0
const ROAD_WIDTH := 110.0

# ==================== STATE ====================
var screen := SCREEN_MENU
var money := 5000
var owned_cars := ["peykan"]
var selected_car := "peykan"
var car_paints := {"peykan": 0}

var car_pos := Vector2.ZERO
var car_rot := 0.0
var car_speed := 0.0
var engine_rpm := 0.0
var gear := 0
var engine_on := false
var stalled := false
var clutch := false
var throttle := 0.0
var brake := 0.0
var steer := 0.0

var cam := Vector2.ZERO
var buildings := []
var roads_x := []
var roads_y := []
var traffic := []
var mission_target := Vector2.ZERO
var mission_active := false
var mission_prize := 0

var menu_index := 0
var garage_index := 0

var ui_root: Control
var drive_ui: Control
var speed_lbl: Label
var gear_lbl: Label
var rpm_lbl: Label
var money_lbl: Label
var mission_lbl: Label
var status_lbl: Label
var rpm_bar: ColorRect
var toast_lbl: Label
var toast_timer := 0.0

# ==================== INIT ====================
func _ready():
    if OS.has_feature("mobile"):
        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
    RenderingServer.set_default_clear_color(Color(0.09, 0.11, 0.14))
    _load_game()
    _generate_world()
    _build_ui()
    _show_menu()

func _generate_world():
    var rng := RandomNumberGenerator.new()
    rng.seed = 4242
    for i in range(-3, 4):
        roads_x.append(i * ROAD_SPACING)
        roads_y.append(i * ROAD_SPACING)
    for ix in range(-3, 3):
        for iy in range(-3, 3):
            var cx := (ix * ROAD_SPACING) + ROAD_SPACING * 0.5
            var cy := (iy * ROAD_SPACING) + ROAD_SPACING * 0.5
            for k in range(3):
                var bx := cx + rng.randf_range(-ROAD_SPACING * 0.35, ROAD_SPACING * 0.35)
                var by := cy + rng.randf_range(-ROAD_SPACING * 0.35, ROAD_SPACING * 0.35)
                buildings.append({
                    "pos": Vector2(bx, by),
                    "size": Vector2(rng.randf_range(70, 130), rng.randf_range(70, 130)),
                    "color": Color(
                        rng.randf_range(0.25, 0.45),
                        rng.randf_range(0.22, 0.38),
                        rng.randf_range(0.20, 0.35)
                    ),
                    "win": rng.randi_range(0, 3),
                })
    for i in range(28):
        var road_x = roads_x[rng.randi_range(0, roads_x.size() - 1)]
        var side = rng.randf_range(-25, 25)
        traffic.append({
            "pos": Vector2(road_x + side, rng.randf_range(-2400, 2400)),
            "dir": Vector2(0, 1) if side > 0 else Vector2(0, -1),
            "speed": rng.randf_range(30, 55),
            "color": PAINTS[rng.randi_range(0, PAINTS.size() - 1)],
        })
    for i in range(20):
        var road_y = roads_y[rng.randi_range(0, roads_y.size() - 1)]
        var side = rng.randf_range(-25, 25)
        traffic.append({
            "pos": Vector2(rng.randf_range(-2400, 2400), road_y + side),
            "dir": Vector2(1, 0) if side > 0 else Vector2(-1, 0),
            "speed": rng.randf_range(30, 55),
            "color": PAINTS[rng.randi_range(0, PAINTS.size() - 1)],
        })

func _build_ui():
    var cl := CanvasLayer.new()
    cl.layer = 10
    add_child(cl)
    ui_root = Control.new()
    ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    cl.add_child(ui_root)
    toast_lbl = _mk_label(ui_root, "", 36, Color(1, 1, 0.4), Vector2(0, 60))
    toast_lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _mk_label(parent, text, size, col, pos):
    var l := Label.new()
    l.text = text
    l.position = pos
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", col)
    l.add_theme_color_override("font_shadow_color", Color.BLACK)
    l.add_theme_constant_override("shadow_offset_x", 3)
    l.add_theme_constant_override("shadow_offset_y", 3)
    parent.add_child(l)
    return l

func _clear_ui():
    if drive_ui:
        drive_ui.queue_free()
        drive_ui = null
    for c in ui_root.get_children():
        if c != toast_lbl:
            c.queue_free()

func _fmt(n: int) -> String:
    var s := str(n)
    var out := ""
    var c := 0
    for i in range(s.length() - 1, -1, -1):
        out = s[i] + out
        c += 1
        if c % 3 == 0 and i > 0:
            out = "," + out
    return out

func _toast(msg: String, col := Color(1, 1, 0.4)):
    toast_lbl.text = msg
    toast_lbl.add_theme_color_override("font_color", col)
    toast_timer = 2.5

func _save_game():
    var f := FileAccess.open("user://clutchtv.save", FileAccess.WRITE)
    if f:
        var data := {
            "money": money, "owned_cars": owned_cars,
            "selected_car": selected_car, "car_paints": car_paints,
        }
        f.store_string(JSON.stringify(data))
        f.close()

func _load_game():
    if not FileAccess.file_exists("user://clutchtv.save"):
        return
    var f := FileAccess.open("user://clutchtv.save", FileAccess.READ)
    if f:
        var d = JSON.parse_string(f.get_as_text())
        f.close()
        if d is Dictionary:
            money = int(d.get("money", 5000))
            owned_cars = d.get("owned_cars", ["peykan"])
            selected_car = d.get("selected_car", "peykan")
            car_paints = d.get("car_paints", {"peykan": 0})

# ==================== MENU SCREENS ====================
func _show_menu():
    screen = SCREEN_MENU
    _clear_ui()
    var title := _mk_label(ui_root, "🚗 کلاچ TV", 96, Color(1, 1, 0.4), Vector2.ZERO)
    title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    title.offset_top = 40
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    var sub := _mk_label(ui_root, "شبیه‌ساز رانندگی ایرانی با دنده دستی", 30, Color(0.75, 0.85, 1), Vector2.ZERO)
    sub.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    sub.offset_top = 160
    sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    var items := [
        "🏁 رانندگی آزاد",
        "📦 ماموریت پیک",
        "🚗 گاراژ و ماشین‌ها",
        "🛒 فروشگاه",
        "💰 موجودی: %s تومان" % _fmt(money),
        "🚪 خروج",
    ]
    for i in range(items.size()):
        var is_sel := i == menu_index
        var text := ("▸ " if is_sel else "   ") + items[i]
        var col := Color(1, 1, 0.4) if is_sel else Color(1, 1, 1)
        if i == 4: col = Color(0.6, 1, 0.6)
        _mk_label(ui_root, text, 42, col, Vector2(220, 300 + i * 62))
    var help := _mk_label(ui_root, "🎮 D-PAD / ↑↓: انتخاب    OK / A: تأیید", 22, Color(0.65, 0.65, 0.65), Vector2.ZERO)
    help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    help.offset_top = -100
    help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _show_garage():
    screen = SCREEN_GARAGE
    _clear_ui()
    var title := _mk_label(ui_root, "🚗 گاراژ", 64, Color(1, 1, 0.4), Vector2.ZERO)
    title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    title.offset_top = 30
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _mk_label(ui_root, "💰 %s تومان" % _fmt(money), 32, Color(0.6, 1, 0.6), Vector2(60, 120))
    var keys := CARS.keys()
    for i in range(keys.size()):
        var key = keys[i]
        var c = CARS[key]
        var owned: bool = key in owned_cars
        var is_cur: bool = key == selected_car
        var is_sel: bool = i == garage_index
        var prefix := "▸ " if is_sel else "  "
        var mark := "✓ " if is_cur else ("🔒 " if not owned else "  ")
        var info := "%s%s%s — %d km/h" % [prefix, mark, c.name, int(c.max_speed)]
        if not owned:
            info += "  |  %s تومان" % _fmt(c.price)
        var col := Color(1, 1, 0.4) if is_sel else (Color(1, 1, 1) if owned else Color(0.55, 0.55, 0.55))
        _mk_label(ui_root, info, 38, col, Vector2(80, 200 + i * 58))
    var cur_key = keys[garage_index]
    if cur_key in owned_cars:
        var pidx: int = car_paints.get(cur_key, 0)
        _mk_label(ui_root, "🎨 رنگ بدنه:", 28, Color(1, 1, 1), Vector2(80, 580))
        var paint_rect := ColorRect.new()
        paint_rect.position = Vector2(280, 580)
        paint_rect.size = Vector2(60, 40)
        paint_rect.color = PAINTS[pidx]
        ui_root.add_child(paint_rect)
        _mk_label(ui_root, "◀ ▶ تغییر رنگ (X)", 22, Color(0.7, 0.7, 0.7), Vector2(360, 590))
    var help := _mk_label(ui_root, "OK / A: انتخاب یا خرید    X: تغییر رنگ    B / ESC: بازگشت", 22, Color(0.65, 0.65, 0.65), Vector2.ZERO)
    help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    help.offset_top = -70
    help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _show_shop():
    screen = SCREEN_SHOP
    _clear_ui()
    var title := _mk_label(ui_root, "🛒 فروشگاه", 64, Color(1, 1, 0.4), Vector2.ZERO)
    title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    title.offset_top = 30
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _mk_label(ui_root, "💰 موجودی: %s تومان" % _fmt(money), 32, Color(0.6, 1, 0.6), Vector2(80, 140))
    _mk_label(ui_root, "🚧 این بخش در به‌روزرسانی بعدی فعال می‌شود:", 30, Color(0.9, 0.9, 0.5), Vector2(80, 220))
    _mk_label(ui_root, "   • ارتقای موتور", 28, Color(0.9, 0.9, 0.9), Vector2(100, 270))
    _mk_label(ui_root, "   • لاستیک اسپرت", 28, Color(0.9, 0.9, 0.9), Vector2(100, 310))
    _mk_label(ui_root, "   • پنوماتیک و ارتفاع", 28, Color(0.9, 0.9, 0.9), Vector2(100, 350))
    _mk_label(ui_root, "   • برچسب بدنه", 28, Color(0.9, 0.9, 0.9), Vector2(100, 390))
    var help := _mk_label(ui_root, "B / ESC: بازگشت", 22, Color(0.65, 0.65, 0.65), Vector2.ZERO)
    help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    help.offset_top = -70
    help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _start_drive(with_mission := false):
    screen = SCREEN_DRIVE
    _clear_ui()
    car_pos = Vector2.ZERO
    car_rot = 0.0
    car_speed = 0.0
    engine_rpm = 0.0
    gear = 0
    engine_on = false
    stalled = false
    cam = Vector2.ZERO
    mission_active = false
    _build_drive_ui()
    if with_mission:
        _start_mission()

func _build_drive_ui():
    drive_ui = Control.new()
    drive_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    ui_root.add_child(drive_ui)
    speed_lbl = _mk_label(drive_ui, "0 km/h", 80, Color(1, 1, 1), Vector2(40, 30))
    gear_lbl  = _mk_label(drive_ui, "دنده: خلاص", 54, Color(1, 1, 0.4), Vector2(40, 130))
    rpm_lbl   = _mk_label(drive_ui, "RPM: 0", 30, Color(0.8, 0.9, 1), Vector2(40, 200))
    rpm_bar = ColorRect.new()
    rpm_bar.position = Vector2(40, 240)
    rpm_bar.size = Vector2(360, 22)
    rpm_bar.color = Color(0.2, 0.8, 0.2)
    drive_ui.add_child(rpm_bar)
    status_lbl = _mk_label(drive_ui, "", 40, Color(1, 0.4, 0.4), Vector2(40, 285))
    mission_lbl = _mk_label(drive_ui, "", 30, Color(0.6, 1, 0.6), Vector2(40, 345))
    money_lbl  = _mk_label(drive_ui, "💰 %s تومان" % _fmt(money), 30, Color(1, 1, 0.6), Vector2(40, 390))
    var help := _mk_label(drive_ui, "🎮 A=گاز  B=ترمز  X=کلاچ  LB/RB=دنده  START=استارت\n🎮 D-PAD=رانندگی  BACK=منو    ⌨ ↑↓←→ E/Q Shift Enter M", 18, Color(0.65, 0.65, 0.65), Vector2.ZERO)
    help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    help.offset_left = 40
    help.offset_top = -80

# ==================== INPUT ====================
func _input(event):
    if event is InputEventKey and event.pressed and not event.echo:
        _handle_key(event.keycode)
    elif event is InputEventJoypadButton and event.pressed:
        _handle_pad(event.button_index)

func _handle_key(k: int):
    match screen:
        SCREEN_MENU:
            if k in [KEY_UP, KEY_W]: menu_index = max(0, menu_index - 1); _show_menu()
            elif k in [KEY_DOWN, KEY_S]: menu_index = min(5, menu_index + 1); _show_menu()
            elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]: _menu_select()
            elif k == KEY_ESCAPE: get_tree().quit()
        SCREEN_GARAGE:
            if k in [KEY_UP, KEY_W]: garage_index = max(0, garage_index - 1); _show_garage()
            elif k in [KEY_DOWN, KEY_S]: garage_index = min(CARS.size() - 1, garage_index + 1); _show_garage()
            elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]: _garage_select()
            elif k == KEY_X: _cycle_paint()
            elif k in [KEY_ESCAPE, KEY_BACKSPACE]: _show_menu()
        SCREEN_SHOP:
            if k in [KEY_ESCAPE, KEY_BACKSPACE]: _show_menu()
        SCREEN_DRIVE:
            if k in [KEY_E, KEY_PAGEUP]: _shift_up()
            elif k in [KEY_Q, KEY_PAGEDOWN]: _shift_down()
            elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
                if not engine_on: _start_engine()
                else: _shift_up()
            elif k == KEY_ESCAPE: _show_menu()
            elif k == KEY_M: _start_mission()

func _handle_pad(b: int):
    match screen:
        SCREEN_MENU:
            if b == JOY_BUTTON_DPAD_UP: menu_index = max(0, menu_index - 1); _show_menu()
            elif b == JOY_BUTTON_DPAD_DOWN: menu_index = min(5, menu_index + 1); _show_menu()
            elif b in [JOY_BUTTON_A, JOY_BUTTON_START]: _menu_select()
        SCREEN_GARAGE:
            if b == JOY_BUTTON_DPAD_UP: garage_index = max(0, garage_index - 1); _show_garage()
            elif b == JOY_BUTTON_DPAD_DOWN: garage_index = min(CARS.size() - 1, garage_index + 1); _show_garage()
            elif b == JOY_BUTTON_A: _garage_select()
            elif b == JOY_BUTTON_X: _cycle_paint()
            elif b == JOY_BUTTON_B: _show_menu()
        SCREEN_SHOP:
            if b == JOY_BUTTON_B: _show_menu()
        SCREEN_DRIVE:
            if b == JOY_BUTTON_START and not engine_on: _start_engine()
            elif b in [JOY_BUTTON_Y, JOY_BUTTON_RIGHT_SHOULDER]: _shift_up()
            elif b == JOY_BUTTON_LEFT_SHOULDER: _shift_down()
            elif b == JOY_BUTTON_BACK: _show_menu()

func _menu_select():
    match menu_index:
        0: _start_drive(false)
        1: _start_drive(true)
        2: _show_garage()
        3: _show_shop()
        5: _save_game(); get_tree().quit()

func _garage_select():
    var keys := CARS.keys()
    var key = keys[garage_index]
    var c = CARS[key]
    if key in owned_cars:
        selected_car = key
        _save_game()
        _toast("✅ %s انتخاب شد" % c.name, Color(0.6, 1, 0.6))
        _show_garage()
    elif money >= c.price:
        money -= c.price
        owned_cars.append(key)
        selected_car = key
        if not car_paints.has(key): car_paints[key] = 0
        _save_game()
        _toast("🎉 %s خریدی! -%s تومان" % [c.name, _fmt(c.price)], Color(0.6, 1, 0.6))
        _show_garage()
    else:
        _toast("❌ پول کافی نیست (%s تومان کم داری)" % _fmt(c.price - money), Color(1, 0.4, 0.4))

func _cycle_paint():
    var keys := CARS.keys()
    var key = keys[garage_index]
    if key not in owned_cars: return
    var cur: int = car_paints.get(key, 0)
    cur = (cur + 1) % PAINTS.size()
    car_paints[key] = cur
    _save_game()
    _show_garage()

# ==================== DRIVING ====================
func _start_engine():
    engine_on = true
    stalled = false
    engine_rpm = IDLE_RPM
    gear = 0
    car_speed = 0.0

func _shift_up():
    if engine_on and gear < 6: gear += 1

func _shift_down():
    if engine_on and gear > -1: gear -= 1

func _start_mission():
    if mission_active: return
    var rng := RandomNumberGenerator.new()
    rng.randomize()
    mission_target = Vector2(rng.randf_range(-2200, 2200), rng.randf_range(-2200, 2200))
    mission_prize = rng.randi_range(600, 2500)
    mission_active = true
    _toast("📦 ماموریت شروع شد! به علامت سبز برو", Color(0.6, 1, 0.6))

func _read_input():
    steer = 0.0
    if Input.is_key_pressed(KEY_LEFT)  or Input.is_key_pressed(KEY_A): steer -= 1.0
    if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): steer += 1.0
    var jx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
    if abs(jx) > 0.2: steer = jx
    if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT):  steer = -1.0
    if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT): steer =  1.0
    throttle = 0.0
    if Input.is_key_pressed(KEY_UP)   or Input.is_key_pressed(KEY_W): throttle = 1.0
    if Input.is_joy_button_pressed(0, JOY_BUTTON_A): throttle = 1.0
    if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP): throttle = 1.0
    var rt := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
    if rt > 0.2: throttle = max(throttle, rt)
    brake = 0.0
    if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S): brake = 1.0
    if Input.is_joy_button_pressed(0, JOY_BUTTON_B): brake = 1.0
    if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN): brake = 1.0
    var lt := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
    if lt > 0.2: brake = max(brake, lt)
    clutch = Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_CTRL) \
             or Input.is_joy_button_pressed(0, JOY_BUTTON_X)

func _process(delta):
    if toast_timer > 0:
        toast_timer -= delta
        if toast_timer <= 0:
            toast_lbl.text = ""
    if screen != SCREEN_DRIVE:
        return
    _read_input()
    _update_physics(delta)
    _update_traffic(delta)
    _update_mission()
    cam = cam.lerp(car_pos, 1.0 - exp(-5.0 * delta))
    _update_drive_ui()
    queue_redraw()

func _update_physics(delta):
    var car = CARS[selected_car]
    var max_speed: float = car.max_speed
    var accel: float = car.accel
    if not engine_on or stalled:
        engine_rpm = move_toward(engine_rpm, 0.0, 5000.0 * delta)
    elif clutch or gear == 0:
        var target := IDLE_RPM + throttle * (MAX_RPM - IDLE_RPM)
        engine_rpm = move_toward(engine_rpm, target, 4500.0 * delta)
    else:
        var gmax: float = min(abs(GEAR_MAX[gear]), max_speed)
        var fraction: float = clamp(abs(car_speed) / max(0.1, gmax), 0.0, 1.0)
        engine_rpm = IDLE_RPM + fraction * (MAX_RPM - IDLE_RPM)
        if engine_rpm < STALL_RPM and throttle < 0.1 and abs(car_speed) < 5.0:
            stalled = true
            engine_on = false
            gear = 0
            engine_rpm = 0.0
    if not engine_on or stalled:
        car_speed = move_toward(car_speed, 0.0, BRAKE_DECEL * delta)
    elif clutch or gear == 0:
        if brake > 0:
            car_speed = move_toward(car_speed, 0.0, BRAKE_DECEL * delta)
        else:
            car_speed = move_toward(car_speed, 0.0, ENGINE_BRAKE * delta)
    else:
        var gmax: float = min(abs(GEAR_MAX[gear]), max_speed) * (1.0 if gear > 0 else -1.0)
        var gacc: float = GEAR_ACC[gear] * (accel / 60.0)
        if brake > 0:
            car_speed = move_toward(car_speed, 0.0, BRAKE_DECEL * delta)
        elif throttle > 0:
            car_speed = move_toward(car_speed, gmax, gacc * delta)
        else:
            car_speed = move_toward(car_speed, 0.0, ENGINE_BRAKE * delta)
    var fwd := Vector2.RIGHT.rotated(car_rot)
    car_pos += fwd * car_speed * PIXELS_PER_KMH * delta
    var sf: float = clamp(abs(car_speed) / 15.0, 0.0, 1.0)
    var dir: float = 1.0 if car_speed >= 0 else -1.0
    car_rot += steer * STEER_SPEED * sf * delta * dir

func _update_traffic(delta):
    for t in traffic:
        t.pos += t.dir * t.speed * 3.0 * delta
        if t.pos.x > 2400: t.pos.x = -2400
        if t.pos.x < -2400: t.pos.x = 2400
        if t.pos.y > 2400: t.pos.y = -2400
        if t.pos.y < -2400: t.pos.y = 2400

func _update_mission():
    if mission_active and car_pos.distance_to(mission_target) < 120.0:
        money += mission_prize
        _save_game()
        _toast("✅ ماموریت انجام شد! +%s تومان" % _fmt(mission_prize), Color(0.6, 1, 0.6))
        mission_active = false

func _update_drive_ui():
    speed_lbl.text = "%d km/h" % int(abs(car_speed))
    var g := "خلاص"
    if gear == -1: g = "عقب"
    elif gear > 0: g = str(gear)
    gear_lbl.text = "دنده: " + g
    rpm_lbl.text = "RPM: %d" % int(engine_rpm)
    var ratio: float = engine_rpm / MAX_RPM
    rpm_bar.size.x = 360.0 * ratio
    if   ratio > 0.85: rpm_bar.color = Color(0.9, 0.2, 0.2)
    elif ratio > 0.60: rpm_bar.color = Color(0.9, 0.7, 0.2)
    else:              rpm_bar.color = Color(0.2, 0.8, 0.2)
    if stalled:
        status_lbl.text = "⚠ موتور خاموش شد! Enter/START"
        status_lbl.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
    elif not engine_on:
        status_lbl.text = "▶ موتور روشن نیست — Enter/START"
        status_lbl.add_theme_color_override("font_color", Color(1, 1, 0))
    elif clutch:
        status_lbl.text = "کلاچ گرفته"
        status_lbl.add_theme_color_override("font_color", Color(1, 1, 0))
    else:
        status_lbl.text = ""
    if mission_active:
        var dist: int = int(car_pos.distance_to(mission_target))
        mission_lbl.text = "📦 ماموریت: %d متر — جایزه: %s تومان" % [dist, _fmt(mission_prize)]
    else:
        mission_lbl.text = "برای شروع ماموریت M را بزن"
    money_lbl.text = "💰 %s تومان" % _fmt(money)

# ==================== RENDERING ====================
func _draw():
    if screen != SCREEN_DRIVE: return
    _draw_roads()
    _draw_buildings()
    _draw_traffic()
    _draw_mission_marker()
    _draw_car()

func _draw_roads():
    for rx in roads_x:
        var p1 := Vector2(rx, -4000) - cam
        var p2 := Vector2(rx,  4000) - cam
        draw_line(p1, p2, Color(0.24, 0.24, 0.28), ROAD_WIDTH)
        draw_line(p1, p2, Color(0.9, 0.9, 0.3), 3)
    for ry in roads_y:
        var p1 := Vector2(-4000, ry) - cam
        var p2 := Vector2( 4000, ry) - cam
        draw_line(p1, p2, Color(0.24, 0.24, 0.28), ROAD_WIDTH)
        draw_line(p1, p2, Color(0.9, 0.9, 0.3), 3)

func _draw_buildings():
    for b in buildings:
        var sp: Vector2 = b.pos - cam
        if sp.length() < 1500:
            var rect := Rect2(sp - b.size / 2.0, b.size)
            draw_rect(rect, b.color)
            draw_rect(rect, Color(0.08, 0.08, 0.08), false, 2)
            var w = b.size.x / 5.0
            var h = b.size.y / 5.0
            for ix in range(1, 5):
                for iy in range(1, 5):
                    if (ix + iy) % 2 == 0 and ((ix + iy + b.win) % 3 != 0):
                        var wp := Vector2(rect.position.x + ix * w - 3, rect.position.y + iy * h - 3)
                        draw_rect(Rect2(wp, Vector2(6, 6)), Color(0.9, 0.85, 0.4, 0.7))

func _draw_traffic():
    for t in traffic:
        var sp: Vector2 = t.pos - cam
        if sp.length() < 1200:
            var fwd: Vector2 = t.dir
            var right: Vector2 = Vector2(-fwd.y, fwd.x)
            draw_colored_polygon(PackedVector2Array([
                sp - fwd * 28 - right * 14, sp + fwd * 28 - right * 14,
                sp + fwd * 28 + right * 14, sp - fwd * 28 + right * 14,
            ]), t.color)
            draw_rect(Rect2(sp - Vector2(6, 6), Vector2(12, 12)), Color(0.4, 0.6, 0.8))

func _draw_mission_marker():
    if not mission_active: return
    var sp := mission_target - cam
    if sp.length() < 2200:
        var pulse: float = 1.0 + sin(Time.get_ticks_msec() / 300.0) * 0.15
        draw_circle(sp, 45 * pulse, Color(0.2, 0.9, 0.2, 0.35))
        draw_arc(sp, 45 * pulse, 0, TAU, 32, Color(0.2, 1.0, 0.2), 4)
        draw_circle(sp, 12, Color(0.6, 1.0, 0.6))

func _draw_car():
    var sp := car_pos - cam
    var fwd := Vector2.RIGHT.rotated(car_rot)
    var right := Vector2.UP.rotated(car_rot)
    var col: Color = PAINTS[car_paints.get(selected_car, 0)]
    draw_colored_polygon(PackedVector2Array([
        sp - fwd * 34 - right * 18 + Vector2(4, 4),
        sp + fwd * 34 - right * 18 + Vector2(4, 4),
        sp + fwd * 34 + right * 18 + Vector2(4, 4),
        sp - fwd * 34 + right * 18 + Vector2(4, 4),
    ]), Color(0, 0, 0, 0.35))
    draw_colored_polygon(PackedVector2Array([
        sp - fwd * 36 - right * 18, sp + fwd * 36 - right * 18,
        sp + fwd * 36 + right * 18, sp - fwd * 36 + right * 18,
    ]), col)
    draw_colored_polygon(PackedVector2Array([
        sp + fwd * 8 - right * 13, sp + fwd * 26 - right * 13,
        sp + fwd * 26 + right * 13, sp + fwd * 8 + right * 13,
    ]), Color(0.4, 0.6, 0.85))
    for wy in [-1, 1]:
        for wx in [-1, 1]:
            var wp: Vector2 = sp + fwd * (wx * 22.0) + right * (wy * 18.0)
            draw_circle(wp, 5, Color(0.1, 0.1, 0.1))
    draw_circle(sp + fwd * 40 - right * 12, 4, Color(1, 1, 0.6, 0.9))
    draw_circle(sp + fwd * 40 + right * 12, 4, Color(1, 1, 0.6, 0.9))
