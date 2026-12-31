extends RefCounted
## The postcard and route overlay must read in the same direction.
# Orthographic azimuth and elevation in degrees. Keep the road ends and gates
# readable at map scale without changing geometry or stretching a thumbnail.
const VIEWS := {
	1: [45, 43], 2: [45, 39], 3: [135, 40], 4: [45, 40],
	5: [45, 43], 6: [315, 39], 7: [40, 39], 8: [43, 39],
	100: [339, 37], 101: [225, 39], 102: [45, 37], 103: [45, 41],
	104: [202, 35], 105: [27, 39], 106: [33, 36], 107: [202, 35],
	108: [53, 36], 109: [33, 36], 110: [45, 39],
	201: [135, 40], 202: [339, 35], 203: [45, 42], 204: [200, 36],
	205: [45, 36], 206: [42, 34], 207: [22, 33],
}
