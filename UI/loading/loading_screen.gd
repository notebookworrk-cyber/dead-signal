extends Control
## Full-screen loading overlay shown by the main menu while the district loads.
## The menu calls update_progress() here before and after the blocking scene load.

@onready var _fill: ColorRect = $Center/Bar/Track/Fill
@onready var _progress_label: Label = $Center/Bar/Percent
@onready var _tip_label: Label = $Center/Tip

const TIPS: Array[String] = [
	"TIP: Hold E to interact with terminals. Your drone can scan through walls.",
	"TIP: Gunshots attract infected within 26 metres. Stealth is often wiser.",
	"TIP: Medkits restore 45 condition but do not respawn. Use them wisely.",
	"TIP: The drone's scan pulse reveals signals through solid geometry.",
	"TIP: Deploy the drone with F. Recall it before the battery empties.",
	"TIP: Streetlights activate only when district power is restored.",
	"TIP: Infected flinch from a single hit. Use the window to reposition.",
	"TIP: Your field log (Tab) records every terminal and signal recovered.",
	"TIP: The breaker sequence is 3-1-2-4. A wrong order trips the panel.",
	"TIP: Storms mask your movement and cut visibility.",
	"TIP: Melee swing (V) has 1.7 m reach and 34 damage. Good indoors.",
]

var _tip_index := 0
var _tip_timer := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tip_label.text = TIPS[0]
	set_process(true)

func _process(delta: float) -> void:
	_tip_timer += delta
	if _tip_timer >= 4.5:
		_tip_timer = 0.0
		_tip_index = (_tip_index + 1) % TIPS.size()
		_tip_label.text = TIPS[_tip_index]

func update_progress(progress: float) -> void:
	var clamped := clampf(progress, 0.0, 1.0)
	_fill.size.x = 420.0 * clamped
	_progress_label.text = "%d%%" % roundi(clamped * 100.0)
	if clamped >= 1.0:
		_progress_label.text = "READY"
