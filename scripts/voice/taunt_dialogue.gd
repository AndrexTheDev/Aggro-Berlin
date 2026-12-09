class_name TauntDialogue
extends RefCounted
## Authored, mild Berlin-flavoured taunts and replies. Seeds make tests and
## repeatable playback deterministic; no GTA text/audio/animation is reused.

const PLAYER_LINES := [
	"Ey, lass den Quatsch.",
	"Wat guckst du so?",
	"Mach mal halblang, du Pfeife.",
	"Such dir 'nen anderen Kiez.",
	"Dit war jetzt nicht besonders schlau.",
	"Komm runter, bevor es peinlich wird.",
	"Du hast wohl zu viel Zeit, wa?",
	"Lass gut sein und geh weiter.",
]

const CIVILIAN_REPLIES := [
	"Hast du heute keinen besseren Spruch?",
	"Lass mich in Ruhe.",
	"Ganz schön große Klappe für so wenig Inhalt.",
	"Ich geh lieber weiter.",
]

const GANG_REPLIES := [
	"Pass auf, wie du hier redest.",
	"Noch so ein Spruch und du hast Ärger.",
	"Du bist hier nicht der Boss.",
	"Verzieh dich aus unserem Kiez.",
]

const POLICE_REPLIES := [
	"Beruhigen Sie sich und halten Sie Abstand.",
	"Das reicht. Gehen Sie weiter.",
	"Letzte Warnung: Abstand halten.",
]


static func player_line(seed: int) -> String:
	return _pick(PLAYER_LINES, seed, "Ey, lass den Quatsch.")


static func npc_reply(archetype: String, seed: int) -> String:
	var lines: Array = CIVILIAN_REPLIES
	if archetype == "polizei":
		lines = POLICE_REPLIES
	elif archetype == "gangster":
		lines = GANG_REPLIES
	return _pick(lines, seed, "Lass mich in Ruhe.")


static func _pick(lines: Array, seed: int, fallback: String) -> String:
	if lines.is_empty():
		return fallback
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(seed) + 1
	return str(lines[rng.randi_range(0, lines.size() - 1)])
