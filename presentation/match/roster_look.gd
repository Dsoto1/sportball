extends RefCounted
## Permanent on-field identity, independent of club, batting order and RNG.
## Indexes match the shape profiles in HeadSculpt and cuts in PlayerHair.

enum Face { OVAL, SQUARE, HEART, BROAD, LONG, ROUND, ANGULAR }
enum Cut { FADE, SWEEP, COILS, FLOW, PONY, BRAID, LOCS, PUFF, TWISTS }
enum Beard { NONE, SHADOW, CHEVRON, BOXED, GOATEE, FULL }
enum Mark { CLEAR, PAINT, FRECKLES, TAPE, SLASH }
const COLORS := ["211923", "4a271e", "8b4324", "d99543", "522639", "222a45", "76513a", "b9a599", "451f18"]
const IRIS := ["95521f", "366a69", "4375a6", "533424", "6b7336"]
# Shape, hair, facial hair, hair color, detail. Named players take
# precedence over the generated combinations used by the rest of the roster.
const SIGNATURES := {
	"rwg_calloway": [Face.HEART, Cut.PONY, Beard.NONE, 2, Mark.PAINT],
	"rwg_brightwater": [Face.ANGULAR, Cut.SWEEP, Beard.SHADOW, 0, Mark.CLEAR],
	"rwg_paskett": [Face.ROUND, Cut.COILS, Beard.NONE, 8, Mark.FRECKLES],
	"rwg_hollerith": [Face.LONG, Cut.FADE, Beard.CHEVRON, 7, Mark.CLEAR],
	"nhg_vandermeer": [Face.BROAD, Cut.BRAID, Beard.NONE, 4, Mark.PAINT],
	"nhg_who": [Face.SQUARE, Cut.LOCS, Beard.GOATEE, 5, Mark.SLASH],
	"nhg_tomorrow": [Face.ANGULAR, Cut.FLOW, Beard.NONE, 3, Mark.CLEAR],
	"nhg_i_dont_care": [Face.ROUND, Cut.PUFF, Beard.NONE, 5, Mark.TAPE],
	"bhb_carraway": [Face.SQUARE, Cut.FADE, Beard.CHEVRON, 7, Mark.CLEAR],
	"twg_pemberton": [Face.ROUND, Cut.COILS, Beard.NONE, 3, Mark.FRECKLES],
	"cmc_duquesne": [Face.ANGULAR, Cut.SWEEP, Beard.SHADOW, 0, Mark.SLASH],
	"cmc_wildfire": [Face.LONG, Cut.FLOW, Beard.GOATEE, 2, Mark.CLEAR],
	"fgy_crumley": [Face.BROAD, Cut.FLOW, Beard.FULL, 7, Mark.PAINT],
	"afn_radcliffe": [Face.LONG, Cut.SWEEP, Beard.SHADOW, 6, Mark.TAPE],
	"mtl_guzman": [Face.HEART, Cut.TWISTS, Beard.NONE, 1, Mark.PAINT],
	"ibc_eastwick": [Face.SQUARE, Cut.FADE, Beard.BOXED, 0, Mark.CLEAR],
	"ccs_ridley": [Face.OVAL, Cut.PUFF, Beard.NONE, 0, Mark.FRECKLES],
	"vbs_jaramillo": [Face.ANGULAR, Cut.LOCS, Beard.GOATEE, 8, Mark.SLASH],
	"sbk_farrow": [Face.LONG, Cut.SWEEP, Beard.CHEVRON, 1, Mark.CLEAR],
	"trk_saltonstall": [Face.ROUND, Cut.PONY, Beard.NONE, 5, Mark.FRECKLES],
	"ska_moreau": [Face.OVAL, Cut.COILS, Beard.NONE, 1, Mark.CLEAR],
	"sdl_gallagher": [Face.SQUARE, Cut.FADE, Beard.SHADOW, 2, Mark.PAINT],
	"epv_sinclair": [Face.HEART, Cut.FLOW, Beard.NONE, 4, Mark.FRECKLES],
	"cds_hadley": [Face.ANGULAR, Cut.TWISTS, Beard.NONE, 2, Mark.PAINT],
}

var shape: int
var cut: int
var beard: int
var hair: Color
var iris: Color
var mark: int
var character: Vector3 # brow thickness, eye opening and mouth asymmetry
var phase: float


func _init(id: String) -> void:
	var pick: Array = SIGNATURES.get(id, [])
	if pick.is_empty():
		# Independent prefixes keep neighboring names from sharing every feature.
		pick = [hash("face/" + id) % Face.size(), hash("cut/" + id) % Cut.size(),
			Beard.NONE, hash("shade/" + id) % COLORS.size(), hash("mark/" + id) % Mark.size()]
		if hash(id + "beard") % 100 < 35 and pick[1] not in [Cut.TWISTS, Cut.PONY, Cut.PUFF, Cut.BRAID]:
			pick[2] = 1 + hash("beard/" + id) % (Beard.size() - 1)
	shape = pick[0]
	cut = pick[1]
	beard = pick[2]
	hair = Color(COLORS[pick[3]])
	mark = pick[4]
	iris = Color(IRIS[hash(id + "eyes") % IRIS.size()])
	phase = float(hash("blink/" + id) % 1000) / 1000.0
	character = Vector3(0.70 + (hash(id + "brow") % 7) * 0.085,
			0.90 + (hash(id + "lids") % 5) * 0.05, (int(hash(id + "grin") % 9) - 4) * 0.25)
