class_name TravelRequest
extends RefCounted

const LEVEL_ID := "level_id"
const CELL := "cell"
const MODE := "mode"
const FLAGS := "flags"
const STATS := "stats"
const ELAPSED_MS := "elapsed_ms"
const HP := "hp"
const SIDE := "side"
const FROM_BACKUP := "from_backup"

const MODE_NEW := &"new"
const MODE_REPLAY := &"replay"
const MODE_NEXT := &"next"


static func is_snapshot(request: Dictionary) -> bool:
	return request.has(FLAGS)
