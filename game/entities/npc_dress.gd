class_name NpcDress
extends RefCounted
## What a story character wears that a contestant can't: hats, beards, scarves, dungarees, a nightcap. They stand on
## the contestant rig (StoryNpc.OUTFITS) and each piece is a few pixels over it, in the colours of their painted
## portrait (art/portrait_art.py), so the person on the floor and the face in the dialogue box are the same one.

## Every piece an outfit's `dress` can name, back to front: piece -> its colour in the outfit.
const PIECES: Array[StringName] = [&"stripes", &"dungarees", &"apron", &"hood", &"lanyard", &"key", &"scarf", &"wild", &"spikes",
	&"fringe", &"bun", &"glasses", &"goggles", &"moustache", &"long_beard", &"pipe", &"wool_hat", &"head_scarf", &"wide_hat",
	&"tricorn", &"nightcap", &"toque", &"lamp", &"plaits", &"flat_cap", &"custodian", &"eyeshade", &"whiskers", &"pillbox",
	&"puffs", &"wrap", &"beard"]


## hair and torso are the rig's landmarks on this frame (ActorSprite.rig_landmarks), in frame pixels facing right.
static func draw(on: ActorSprite, dress: Dictionary, hair: Rect2i, torso: Rect2i, front: bool) -> void:
	for piece in PIECES:
		if not dress.has(piece):
			continue
		var c: Color = dress[piece]
		if torso.size != Vector2i.ZERO:
			_on_body(on, piece, c, torso, front)
		if hair.size != Vector2i.ZERO:
			_on_head(on, piece, c, hair, front)


static func _on_body(on: ActorSprite, piece: StringName, c: Color, r: Rect2i, front: bool) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	var cx := x + w / 2
	var dark := c.darkened(0.3)
	match piece:
		&"stripes":
			for i in range(1, w - 1, 2):
				on._px(Rect2i(x + i, y + 1, 1, h - 1), c)
		&"dungarees":
			on._px(Rect2i(x + 2, y + h - 3, w - 4, 4), c)
			on._px(Rect2i(x + 4, y, 1, h - 3), c)
			on._px(Rect2i(x + w - 5, y, 1, h - 3), c)
			if front:
				on._px(Rect2i(x + 4, y + 3, w - 8, h - 5), c)
				on._px(Rect2i(cx - 1, y + 5, 3, 1), dark)
				on._px(Rect2i(x + 4, y + 3, 1, 1), Color("e8d080"))
				on._px(Rect2i(x + w - 5, y + 3, 1, 1), Color("e8d080"))
		&"apron":
			if front:
				on._px(Rect2i(x + 2, y + 2, w - 4, h + 1), c)
				on._px(Rect2i(x + 2, y + h - 3, w - 4, 1), dark)
			else:
				on._px(Rect2i(x + 1, y + h - 3, w - 2, 1), c)
		&"hood":
			on._px(Rect2i(x + 3, y - 1, w - 6, 2), c)
			if not front:
				on._px(Rect2i(x + 4, y + 1, w - 8, 3), dark)
		&"lanyard":
			if front:
				on._px(Rect2i(cx - 2, y, 1, 3), c)
				on._px(Rect2i(cx + 2, y, 1, 3), c)
				on._px(Rect2i(cx - 1, y + 3, 3, 1), c)
				on._px(Rect2i(cx - 1, y + 4, 3, 3), Color("f4f2ea"))
				on._px(Rect2i(cx, y + 5, 1, 1), Color("3a3a44"))
		&"key":
			if front:
				on._px(Rect2i(cx, y + 3, 2, 2), c)
				on._px(Rect2i(cx, y + 5, 1, 3), dark)
		&"scarf":
			on._px(Rect2i(x + 3, y - 1, w - 6, 2), c)
			on._px(Rect2i(x + 4, y + 1, w - 8, 1), dark)
			on._px(Rect2i(x + 4 if front else x + w - 6, y + 2, 2, 4), c)
			on._px(Rect2i(x + 4 if front else x + w - 6, y + 5, 2, 1), dark)


static func _on_head(on: ActorSprite, piece: StringName, c: Color, r: Rect2i, front: bool) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var cx := x + w / 2
	var dark := c.darkened(0.3)
	var light := c.lightened(0.25)
	match piece:
		&"wild":
			# Hair that has met electricity.
			for p: Vector2i in [Vector2i(-2, 1), Vector2i(-1, -1), Vector2i(1, -2), Vector2i(3, -3), Vector2i(6, -2), Vector2i(8, -1), Vector2i(9, 1)]:
				on._px(Rect2i(x + p.x, y + p.y, 2, 3), c)
			on._px(Rect2i(x - 2, y + 3, 2, 4), dark)
		&"spikes":
			for i in 4:
				on._px(Rect2i(x + 1 + i * 2, y - 1 - i % 2, 1, 2), c)
			on._px(Rect2i(x + 1, y, w - 2, 1), light)
		&"fringe":
			on._px(Rect2i(x, y, w, 3), c)
			on._px(Rect2i(x - 1, y + 2, 2, 4), dark)
			on._px(Rect2i(x + 1, y, w - 2, 1), light)
			if front:
				for i in range(2, w, 2):
					on._px(Rect2i(x + i, y + 3, 1, 1), c)
		&"bun":
			on._px(Rect2i(x + 3, y - 3, 4, 3), c)
			on._px(Rect2i(x + 4, y - 4, 2, 1), light)
			on._px(Rect2i(x + 3, y, 4, 1), dark)
			on._px(Rect2i(x + 1, y - 1, 2, 1), Color("f0b83a"))
			on._px(Rect2i(x + 7, y - 3, 1, 1), Color("f0b83a"))
			on._px(Rect2i(x + 8, y - 4, 1, 1), Color("f0b83a"))
		&"glasses":
			if front:
				on._px(Rect2i(x + 3, y + 4, 6, 1), c)
		&"goggles":
			on._px(Rect2i(x, y + 1, w, 2), Color("8a5a2a"))
			if front:
				on._px(Rect2i(x + 3, y + 1, 2, 2), c)
				on._px(Rect2i(x + 7, y + 1, 2, 2), c)
				on._px(Rect2i(x + 3, y + 1, 1, 1), Color.WHITE)
				on._px(Rect2i(x + 7, y + 1, 1, 1), Color.WHITE)
		&"moustache":
			if front:
				on._px(Rect2i(x + 4, y + 7, 5, 1), c)
				on._px(Rect2i(x + 3, y + 8, 1, 1), dark)
				on._px(Rect2i(x + 9, y + 8, 1, 1), dark)
		&"long_beard":
			if front:
				on._px(Rect2i(x + 3, y + 7, 7, 3), c)
				on._px(Rect2i(x + 4, y + 10, 5, 3), c)
				on._px(Rect2i(x + 5, y + 13, 3, 2), dark)
				on._px(Rect2i(x + 5, y + 8, 3, 1), dark)
		&"pipe":
			if front:
				on._px(Rect2i(x + w - 1, y + 7, 3, 1), c)
				on._px(Rect2i(x + w + 1, y + 6, 2, 2), dark)
		&"wool_hat":
			on._px(Rect2i(x + 1, y - 2, w - 2, 1), light)
			on._px(Rect2i(x, y - 1, w, 3), c)
			on._px(Rect2i(x - 1, y + 2, w + 2, 2), dark)
			for i in range(0, w + 2, 2):
				on._px(Rect2i(x - 1 + i, y + 2, 1, 2), c)
		&"head_scarf":
			on._px(Rect2i(x + 1, y - 1, w - 2, 1), light)
			on._px(Rect2i(x, y, w, 3), c)
			on._px(Rect2i(x - 2, y + 2, 2, 2), dark)
			on._px(Rect2i(x - 3, y + 4, 2, 2), c)
			for i in range(2, w - 1, 3):
				on._px(Rect2i(x + i, y + 1, 1, 1), Color("f0ead0"))
		&"wide_hat":
			on._px(Rect2i(x + 2, y - 4, w - 5, 1), light)
			on._px(Rect2i(x + 1, y - 3, w - 2, 5), c)
			on._px(Rect2i(x + 1, y + 1, w - 2, 1), Color("3a2a20"))
			on._px(Rect2i(x - 2, y + 2, w + 4, 1), c)
			on._px(Rect2i(x - 3, y + 3, w + 6, 1), dark)
			on._px(Rect2i(x + w - 3, y - 4, 1, 5), Color("e0702a"))
		&"tricorn":
			on._px(Rect2i(x + 2, y - 3, w - 4, 1), light)
			on._px(Rect2i(x, y - 2, w, 3), c)
			on._px(Rect2i(x - 3, y, 3, 1), light)
			on._px(Rect2i(x + w, y, 3, 1), light)
			on._px(Rect2i(x - 2, y + 1, w + 4, 2), dark)
		&"nightcap":
			on._px(Rect2i(x - 1, y + 1, w + 2, 2), Color("f4eee4"))
			on._px(Rect2i(x, y - 1, w, 2), c)
			on._px(Rect2i(x, y - 3, w - 3, 2), c)
			on._px(Rect2i(x - 2, y - 4, 6, 2), light)
			on._px(Rect2i(x - 4, y - 3, 2, 5), c)
			on._px(Rect2i(x - 5, y + 2, 3, 3), Color("f4eee4"))
		&"toque":
			on._px(Rect2i(x, y - 1, w, 3), c.darkened(0.12))
			on._px(Rect2i(x - 1, y - 5, w + 2, 4), c)
			on._px(Rect2i(x + 1, y - 6, w - 3, 1), c)
			on._px(Rect2i(x + 2, y - 4, 1, 3), dark)
			on._px(Rect2i(x + 6, y - 4, 1, 3), dark)
		&"plaits":
			for i in 4:
				on._px(Rect2i(x - 1 - i % 2, y + 5 + i * 2, 2, 2), c)
				on._px(Rect2i(x + w - 1 + i % 2, y + 5 + i * 2, 2, 2), c)
			on._px(Rect2i(x - 2, y + 13, 2, 1), Color("c83c34"))
			on._px(Rect2i(x + w - 1, y + 13, 2, 1), Color("c83c34"))
		&"flat_cap":
			on._px(Rect2i(x + 1, y - 2, w - 2, 1), light)
			on._px(Rect2i(x - 1, y - 1, w + 1, 3), c)
			on._px(Rect2i(x + 2 if front else x, y + 2, w, 1), dark)
			on._px(Rect2i(cx + 1, y, 1, 1), Color("f0c040"))
		&"custodian":
			on._px(Rect2i(x + 3, y - 6, w - 6, 1), light)
			on._px(Rect2i(x + 2, y - 5, w - 4, 2), c)
			on._px(Rect2i(x + 1, y - 3, w - 2, 5), c)
			on._px(Rect2i(x - 1, y + 2, w + 2, 1), dark)
			on._px(Rect2i(x + 4, y - 7, 2, 1), Color("d0d4e0"))
			if front:
				on._px(Rect2i(cx, y - 2, 2, 3), Color("e0e4f0"))
		&"eyeshade":
			on._px(Rect2i(x, y + 1, w, 1), Color("3a3a34"))
			if front:
				on._px(Rect2i(x + 1, y + 2, w, 1), c)
				on._px(Rect2i(x + 2, y + 3, w, 1), light)
		&"whiskers":
			on._px(Rect2i(x - 1, y + 5, 2, 5), c)
			on._px(Rect2i(x + w - 1, y + 5, 2, 5), c)
			on._px(Rect2i(x - 2, y + 7, 1, 3), dark)
			on._px(Rect2i(x + w + 1, y + 7, 1, 3), dark)
		&"pillbox":
			on._px(Rect2i(x + 1, y - 3, w - 2, 4), c)
			on._px(Rect2i(x + 1, y - 3, w - 2, 1), light)
			on._px(Rect2i(x + 1, y, w - 2, 1), Color("f0c860"))
			on._px(Rect2i(cx, y - 4, 1, 1), Color("f0c860"))
		&"puffs":
			for px in [x - 3, x + w - 1]:
				on._px(Rect2i(px, y - 1, 4, 4), c)
				on._px(Rect2i(px + 1, y - 2, 2, 6), c)
				on._px(Rect2i(px + 1, y - 1, 1, 1), light)
			on._px(Rect2i(x, y + 1, 1, 2), Color("f0c83c"))
			on._px(Rect2i(x + w - 1, y + 1, 1, 2), Color("f0c83c"))
		&"wrap":
			on._px(Rect2i(x + 2, y - 5, w - 4, 2), light)
			on._px(Rect2i(x, y - 3, w, 5), c)
			on._px(Rect2i(x + 1, y - 1, w - 3, 1), dark)
			on._px(Rect2i(x + 2, y + 1, w - 3, 1), dark)
			for i in range(1, w, 3):
				on._px(Rect2i(x + i, y - 2, 1, 1), Color("3a7a78"))
		&"beard":
			if front:
				on._px(Rect2i(x + 3, y + 7, 7, 1), c)
				on._px(Rect2i(x + 3, y + 8, 7, 2), c)
				on._px(Rect2i(x + 5, y + 8, 3, 1), dark)
		&"lamp":
			if front:
				on._px(Rect2i(cx, y - 1, 3, 3), Color("fff8d8"))
				on._px(Rect2i(cx, y + 1, 3, 1), c)
