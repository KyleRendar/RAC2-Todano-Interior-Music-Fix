-- Todano music interior fix, 1.0.0.
-- Todano has an interior track (4) that the game never plays. This plays it inside the Sheepinator
-- factory and the rocket silo (the land mine area) and the usual track (0) outside. Each path can
-- change at its lift, at its entrance or not at all. Hold L3 and press D-pad Up to note a spot in
-- the log. Positions were measured in playthroughs of NTSC v2.00.
local TODANO = 12
local addresses = {
	ntsc = { music = 0x1A63A8, level = 0x1A79F0, hero = 0x189EA0 },
	ntsc2 = { music = 0x1A63A8, level = 0x1A79F8, hero = 0x189EA0 },
	pal = { music = 0x1A6428, level = 0x1A7A78, hero = 0x189F20 },
}
local at = addresses[openrac.version]

-- Both lifts go straight up and down. "setting" names the option that swaps a lift for an entrance.
local lifts = {
	{ name = "Sheepinator", setting = "sheepinator", x = 224.8, y = 327.9, bottom = 140.4, top = 157.5 },
	{ name = "mines", setting = "mines", x = 133.0, y = 281.0, bottom = 146.2, top = 158.4 },
}
local sheepinatorEntrance = openrac.setting("sheepinator") == "entrance"
local minesEntrance = openrac.setting("mines") == "entrance"
local sheepinatorOff = openrac.setting("sheepinator") == "off"
local minesOff = openrac.setting("mines") == "off"
-- A lift is not watched when its path uses the entrance or is switched off.
local liftOff = { sheepinator = sheepinatorEntrance or sheepinatorOff, mines = minesEntrance or minesOff }
-- Continue points inside the building (measured from respawns; they match the level's own interior
-- music zones), including the one above the hatch; jumping down from there changes it back.
-- Each is played only when its path is on: A (by the Sheepinator door) only with the factory
-- entrance cue, B and C unless the Sheepinator path is off, the hatch point unless the rocket silo
-- path is off.
local indoors = {
	{ spot = vector.create(247.9, 302.9, 161.0), on = sheepinatorEntrance },
	{ spot = vector.create(316.3, 279.9, 153.5), on = not sheepinatorOff },
	{ spot = vector.create(310.0, 382.7, 149.0), on = not sheepinatorOff },
	{ spot = vector.create(237.7, 195.0, 165.9), on = not minesOff },
}
local DOWN, UP = 2, 4 -- how far into a ride the music changes; up is further, to clear jumps

local inside = false
local cooldown, held = 0, 0
local mark = false
local previous: vector? = nil
local previous_z: number? = nil

local function heroPosition(): vector
	return vector.create(openrac.read("f32", at.hero), openrac.read("f32", at.hero + 4),
		openrac.read("f32", at.hero + 8))
end

local function text(p: vector): string
	return string.format("x=%.1f y=%.1f z=%.1f", p.x, p.y, p.z)
end

local function within(p: vector, x1: number, x2: number, y1: number, y2: number, z1: number, z2: number): boolean
	return p.x >= x1 and p.x <= x2 and p.y >= y1 and p.y <= y2 and p.z >= z1 and p.z <= z2
end

-- Areas that change the song by walking (or dropping) into them. Returns true for inside,
-- false for outside, nil elsewhere.
local function area(p: vector): (boolean?, string)
	-- The courtyard, always: reached by the hatch or from the mines. Its x=225.8 edge stays clear of
	-- the barbed wire by the land mines. The second box reaches above the hatch, so gliding out cannot
	-- pass over the first; it starts further out because the hatch ledge (z=166.3) reaches y=212.6.
	if within(p, 225.8, 256.5, 212, 240.5, 153, 163) or within(p, 225.8, 256.5, 213.2, 240.5, 163, 175) then
		return false, "courtyard"
	end
	if sheepinatorEntrance then
		-- Two lines with a gap between them, so circling in the doorway does not flip the song.
		if within(p, 232, 268, 294.5, 306, 154, 169) then return true, "Sheepinator entrance" end
		if within(p, 232, 268, 272, 285, 154, 169) then return false, "Sheepinator door" end
	end
	-- Only as wide as the gate: a courtyard corner by the barbed wire (y=216 to 218) reaches x=222.9 (so the gate starts at y=223).
	if minesEntrance and within(p, 205, 224, 223, 235.5, 153, 166) then return true, "land mine entrance" end
	return nil, ""
end

-- The game can play a transition clip while changing track: ask for the track and the clip number
-- (-1 is none) and its music system does the rest. The clips on offer were picked by ear.
local choice = openrac.setting("transition")
-- Where the level music list sits in memory (the base sector, then the entries) and the base
-- sectors of the levels the clips come from. Read from US v1.01, US v2.00 and PAL games; that is every
-- version OpenRAC runs, any other would change song without a clip.
local discs = {
	ntsc = { list = 0x15083C, todano = 1576813, notak = 1435462, boldan = 1606428, yeedil = 1766043 },
	ntsc2 = { list = 0x15083C, todano = 1584116, notak = 1435419, boldan = 1613730, yeedil = 1773382 },
	pal = { list = 0x1508BC, todano = 1402766, notak = 1219781, boldan = 1439288, yeedil = 1629337 },
}
local disc = discs[openrac.version]
-- The empty entry 9, pointed at the borrowed clip below.
local clip = if disc then 9 else -1

-- Todano's own clip 8 is silent and its puzzles use it, so it is left alone. Entry 9 is empty: a
-- clip's list entry only says where it is on the disc (an offset from the level's base sector), so
-- point entry 9 at a clip from another level. Only written when Todano's list is the expected one;
-- reloading a level restores it. The clips sit at the same place in every level's list on both discs:
-- Notak and Boldan clip 8 at 5715 and 6915 (size 151440), Yeedil clips 22 and 24 at 11697 and 11771
-- (size 151280).
local function borrowClip()
	if not disc then return end
	local entry9 = disc.list + 4 + 9 * 8
	if openrac.read("i32", disc.list) ~= disc.todano or openrac.read("i32", entry9) ~= 0 then return end
	local sector = if choice == "boldan" then disc.boldan + 6915
		elseif choice == "yeedil22" then disc.yeedil + 11697
		elseif choice == "yeedil24" then disc.yeedil + 11771
		else disc.notak + 5715
	local size = if choice == "yeedil22" or choice == "yeedil24" then 151280 else 151440
	openrac.write("i32", entry9, sector - disc.todano)
	openrac.write("i32", entry9 + 4, size)
	openrac.log(`transition 9 now points at the borrowed clip ({choice})`)
end
local plain = false -- set after a respawn or teleport: change back without the clip

local function request(track: number)
	if openrac.read("i16", at.music + 0x4E) == 0 and openrac.read("i16", at.music + 0x96) == 0 then
		openrac.write("i16", at.music + 0x48, track)
	else
		openrac.write("i16", at.music + 0x3C, track)
		openrac.write("i16", at.music + 0x3E, if plain then -1 else clip)
	end
end

-- Hold L3 and press D-pad Up to note a spot in the log.
openrac.on_pad(function(port: number, report: buffer)
	if port ~= 0 then return end
	local down = bit32.band(bit32.bnot(buffer.readu16(report, 0)), 0xFFFF)
	if bit32.band(down, 0x0002) ~= 0 and bit32.band(down, 0x0010) ~= 0 and bit32.band(held, 0x0010) == 0 then
		mark = true
	end
	held = down
end)

-- The teleporter asks for the outside track with transition 8, which is silent on Todano. Just after
-- a jump, call that off as it starts and ask again with the chosen clip.
local swapFrames = 0

local function swapTeleportClip()
	if clip < 0 or swapFrames <= 0 then return end
	swapFrames -= 1
	local m = at.music
	local fade = openrac.read("i16", m + 0x2C)
	if openrac.read("i16", m + 0x3C) ~= 0 or openrac.read("i16", m + 0x3E) ~= 8 or fade > 2 then return end
	local handle = openrac.read("u32", m + 0x8C)
	if handle == 0xFFFFFFFF then return end -- still loading: try again next frame
	if handle ~= 0 then openrac.write("i16", m + 0x96, 5) end -- stop the silent clip
	openrac.write("i16", m + 0x2C, 0)
	openrac.write("i16", m + 0x3E, clip)
	openrac.write("i32", m + 0x38, 1)
	swapFrames = 0
	openrac.log(`teleport transition 8 swapped for {clip} (fade was {fade})`)
end

openrac.on_frame(function()
	if openrac.read("i32", at.level) ~= TODANO then
		inside, previous, cooldown, mark = false, nil, 0, false
		previous_z = nil
		return
	end
	local p = heroPosition()
	if p.x == 0 and p.y == 0 then return end -- the hero is not placed yet
	if mark then
		openrac.log(`MARK at {text(p)}, music {openrac.read("i16", at.music + 0x48)}`)
		mark = false
	end

	-- A sudden jump is a respawn or teleport: decide again from where the hero lands. Keep this small:
	-- dying near the hatch can put the hero back less than 20 units away.
	if previous and vector.magnitude(p - previous) > 8 then
		openrac.log(`jumped to {text(p)}`)
		inside = false
		for _, point in indoors do
			if point.on and vector.magnitude(p - point.spot) < 6 then inside = true end
		end
		plain, cooldown = true, 0
		previous_z = nil
		swapFrames = 60
	end
	previous = p
	borrowClip()
	swapTeleportClip()

	local now, where = area(p)
	if now ~= nil and now ~= inside then
		inside = now
		openrac.log(`{if inside then "inside" else "outside"} ({where}) at {text(p)}`)
	end

	-- On a lift: change as it passes DOWN or UP units from the end it left. Standing at an end settles
	-- it too, which also puts things right after a jump at the bottom.
	local last = previous_z
	previous_z = p.z
	for _, lift in lifts do
		if not liftOff[lift.setting] and (p.x - lift.x) ^ 2 + (p.y - lift.y) ^ 2 < 5 ^ 2 and p.z > lift.bottom - 2 and p.z < lift.top + 8 then
			local now = inside
			local down, up = lift.top - DOWN, lift.bottom + UP
			if last and last >= down and p.z < down then now = true
			elseif last and last <= up and p.z > up then now = false
			elseif math.abs(p.z - lift.bottom) < 0.5 then now = true
			elseif math.abs(p.z - lift.top) < 0.5 then now = false
			end
			if now ~= inside then
				inside = now
				openrac.log(`{if inside then "inside" else "outside"} ({lift.name} lift) at {text(p)}`)
			end
		end
	end

	if plain and openrac.read("i16", at.music + 0x48) == (if inside then 4 else 0) then plain = false end
	if cooldown > 0 then
		cooldown -= 1
		return
	end
	-- Only swap between the two ambient tracks, so challenge and puzzle music still play.
	local wanted = if inside then 4 else 0
	local current = openrac.read("i16", at.music + 0x48)
	if (current == 0 or current == 4) and current ~= wanted and openrac.read("i16", at.music + 0x3C) == -1 then
		request(wanted)
		plain = false
		openrac.log(`asked for track {wanted} at {text(p)}`)
		cooldown = 120
	end
end)
