extends RefCounted
## The original 13 wild IDs are also hunt proof. Append by explicit identity.
const SITES = {
	"wild_13":["hart",Vector3(-30,0,-44)],
	"wild_14":["hart",Vector3(29,0,-60)],
	"wild_15":["scarab",Vector3(-30,0,-2)],
	"wild_16":["scarab",Vector3(-27,0,-5)],
	"wild_17":["shrike",Vector3(27,0,7)],
	"wild_18":["shrike",Vector3(31,0,9)]
}
const TYPES = {
	"hart":{"name":"Cairn Hart","hp":310,"reach":3.9,"speed":1.75,"warning":1.45,
		"cue":"Antler sweep · retreat","damage":32,"drops":{"hide":5,"crystal":2},"gold":40},
	"scarab":{"name":"Ironroot Scarab","hp":105,"reach":2.45,"speed":2.15,"warning":1.05,
		"cue":"Pincers · sidestep","damage":19,"drops":{"iron_ore":3,"steel_ingot":1},"gold":12},
	"shrike":{"name":"River Shrike","hp":76,"reach":5.7,"speed":3.2,"warning":1.2,
		"cue":"Sky strike · keep moving","damage":16,"drops":{"raw_meat":2,"arrow":8},"gold":10}
}
