class_name GlobalRankingEntry
extends PanelContainer

const MEDALS: Array[Texture2D] = [
	preload("res://Sprites/HUD/Ranking/medalha_ouro.tres"),
	preload("res://Sprites/HUD/Ranking/medalha_prata.tres"),
	preload("res://Sprites/HUD/Ranking/medalha_bronze.tres"),
]
const PODIUM_COLORS := [Color("#ffdb88"), Color("#cbdaf5"), Color("#ecaf97")]
const TEXT_COLOR := Color("#f9e9dd")
const SCORE_COLOR := Color("#a7e9df")
const POSITION_COLOR := Color("#c2b2cb")
const EMPTY_COLOR := Color("#9585a6")
const SCORE_FONT_SIZE := 16

@onready var _position: Label = %Position
@onready var _medal: TextureRect = %Medal
@onready var _nickname: Label = %Nickname
@onready var _score: Label = %Score


func present(rank: int, entry: Dictionary) -> void:
	var filled := not entry.is_empty()
	var podium := filled and rank <= MEDALS.size()
	theme_type_variation = &""
	if filled and rank == 1:
		theme_type_variation = &"RankingRecord"
	elif rank % 2 == 0:
		theme_type_variation = &"RankingAlternate"

	_medal.texture = MEDALS[rank - 1] if podium else null
	_position.text = "%02d" % rank
	var position_color := POSITION_COLOR if filled else EMPTY_COLOR
	_position.add_theme_color_override(&"font_color", PODIUM_COLORS[rank - 1] if podium else position_color)
	_nickname.text = entry.initials if filled else "---"
	_nickname.add_theme_color_override(&"font_color", TEXT_COLOR if filled else EMPTY_COLOR)
	_score.text = "%06d" % entry.score if filled else "------"
	_score.add_theme_color_override(&"font_color", _score_color(rank, filled))
	_fit_score()


func _ready() -> void:
	_score.resized.connect(_fit_score)


func _score_color(rank: int, filled: bool) -> Color:
	if not filled:
		return EMPTY_COLOR
	return PODIUM_COLORS[0] if rank == 1 else SCORE_COLOR


func _fit_score() -> void:
	if _score.size.x <= 0.0:
		return
	var font := _score.get_theme_font(&"font")
	var font_size := SCORE_FONT_SIZE
	while font_size > 1 and font.get_string_size(_score.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > _score.size.x:
		font_size -= 1
	_score.add_theme_font_size_override(&"font_size", font_size)
