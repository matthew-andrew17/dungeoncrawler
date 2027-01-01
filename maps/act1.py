"""Act 1, The Doctor in the Woods: the estate grounds, three parts of Wychwood, and the lab under the hill."""
from compose import Map, V, ai, say


def keeper(t):
    return say("The Gatekeeper", t, "gatekeeper")


def tamsin(t):
    return say("Tamsin", t, "tamsin")


def vask(t):
    return say("Dr. Vask", t, "scientist")


def ashby(t):
    return say("Warden Ashby", t, "warden")


def perrin(t):
    return say("Old Perrin", t, "perrin")


def wick(t):
    return say("Wick", t, "wick")


def test_grounds():
    """Parkland, not a maze: a drive, a lake, a chapel and long lawns, with the hedges kept to the gardens."""
    m = Map("test_grounds", 156, 146, 2)
    m.box(9, 9, 138, 128)
    for cx, cy, rx, ry in [(9, 9, 18, 10), (147, 9, 16, 14), (9, 137, 14, 14), (147, 137, 18, 12), (9, 76, 6, 20), (147, 72, 6, 16),
                           (76, 137, 0.1, 0.1), (42, 9, 14, 5), (116, 8, 16, 5), (40, 138, 14, 5), (118, 138, 14, 5)]:
        m.blob(cx, cy, rx, ry, "#", 0.5, 2)
    # The black lake, and an island nobody has asked about. It fills the whole west of the park.
    m.blob(51, 66, 29, 17, "~", 0.3)
    m.blob(76, 80, 9, 9, "~", 0.25)
    m.blob(42, 65, 4, 3, "#", 0.3)
    # The drive: gatehouse to the turning circle, then the ways round the park.
    m.road([(78, 132), (78, 112), (78, 96)], 2.6, 4)
    m.road([(78, 96), (90, 86), (92, 66), (82, 50), (78, 34), (78, 14)], 2.2, 3)
    m.road([(78, 96), (98, 100), (118, 98)], 1.5)
    m.road([(92, 66), (108, 62), (124, 54)], 1.5)
    m.road([(82, 50), (66, 43), (46, 38), (31, 40)], 1.5)
    m.ground(70, 90, 17, 13, "o")
    m.dress("g_statue", 74, 92)
    m.dress("g_planter", (72, 100), (84, 100), (84, 92))
    # The lime avenue up the drive, and the statue walk to the chapel.
    m.rows_of("^", 73, 102, 1, 28, 1, 4)
    m.rows_of("^", 83, 102, 1, 28, 1, 4)
    for x in range(98, 124, 6):
        m.dress("g_statue", (x, 95), (x, 104))
    # The potting shed and kitchen garden, where Perrin is hiding.
    m.hut(98, 114, 6, 4, ("n", 2))
    m.ground(108, 110, 18, 12, "k")
    m.ground(108, 124, 18, 6, "p")
    m.fence(107, 109, 127, 109, [112, 123])
    m.dress("g_planter", (99, 117), (103, 117), (96, 111), (105, 111))
    m.dress("g_bench", 101, 110)
    # The chapel ruin and its graves, east.
    m.hut(122, 44, 8, 11, ("w", 5), roof=False, wide=3)
    m.dress("o_pew", (124, 46), (124, 48), (124, 52), (127, 46), (127, 48), (127, 52))
    m.dress("g_grave", (110, 42), (113, 42), (116, 42), (110, 46), (113, 46), (110, 50), (113, 50), (112, 68), (115, 68), (118, 68), (121, 68), (124, 68),
            (112, 72), (118, 72), (121, 72))
    m.patch(116, 46, 10, 9, "g")
    # The rose garden: the one place the hedges still have rooms.
    m.hedge([(100, 74), (128, 74), (128, 90), (100, 90), (100, 74)], [(100, 82), (114, 90), (128, 82), (114, 74)])
    m.hedge([(106, 79), (122, 79)], [(114, 79)])
    m.hedge([(106, 85), (122, 85)], [(114, 85)])
    m.ground(101, 75, 27, 15, "m")
    m.dress("g_planter", (104, 77), (124, 77), (104, 87), (124, 87), (110, 82), (118, 82))
    m.dress("g_statue", 114, 82)
    # The boathouse on the lake's far shore, locked.
    m.hut(20, 38, 7, 5, ("e", 1))
    m.lock("boathouse", (27, 39), (27, 40))
    m.dress("w_barrel", (20, 38), (20, 42))
    m.dress("w_junk", (26, 42))
    m.dress("g_bench", (33, 36), (60, 38))
    # The north lawn: four lamps round it, and the gate to the woods road.
    m.clear(62, 14, 33, 22)
    m.ground(75, 9, 7, 8, "o")
    m.ground(81, 9, 5, 4, "o")
    m.ground(75, 22, 6, 5, "o")
    m.step("lamps", 92, 24)
    m.step("lamps#1", 80, 33)
    m.step("lamps#2", 65, 24)
    m.step("lamps#3", 74, 15)
    m.step("lamps@clue", 77, 24)
    m.step("winch", 83, 10)
    m.gateway(78, 9, m.mark(m.step_marks, "winch@gate"))
    m.put(78, 10, "X")
    m.dress("g_planter", (74, 11), (82, 14))
    # The ice house, dug into the bank between the lake and the drive.
    m.gateway(84, 66, "@", "w")
    m.dress("i_block", (87, 60))
    m.dress("i_sledge", (88, 72))
    # People and things.
    m.clear(75, 127, 7, 8)
    m.put(78, 131, "S")
    m.put(101, 115, "n")
    m.step("key", 128, 49)
    m.step("handle", 22, 40)
    m.dress("t_sign", (75, 125), (86, 106))
    m.trim("n", "key", "boathouse", "handle", "lamps", "winch", reach=22)
    # Five parts, and what lies between them.
    m.region("park", "The Front Park", (60, 120), "The lawns still get mown twice a week, and nobody has asked who by.", ["lime", "lime", "lime", "oak_wide"], "", 0)
    m.region("gardens", "The Kitchen Gardens", (118, 100), "Old Perrin's side of the estate, because somebody has to water things.", ["apple", "yew"], "m", 0.5)
    m.region("lake", "The Black Lake", (70, 60), "The ground is soft all the way round, so stay on the path.", ["dead", "oak", "dead"], "u", 0.35)
    m.region("chapel", "The Chapel Ground", (112, 56), "Four hundred years of the family are buried here, and some of them stay put.", ["yew", "cypress", "yew"], "g", 0.6)
    m.region("north", "The North Lawns", (60, 20), "The family kept these for best. The gate to Wychwood is at the top.", ["cypress", "lime"], "m", 0.7)
    m.border("park", "lake", [(0, 90), (52, 90), (68, 82), (88, 83), (100, 90)], "Down the bank to the water", "bank", "g_planter")
    m.border("park", "gardens", [(100, 90), (92, 105), (92, 146)], "Through the garden hedge", "hedge", "g_planter")
    m.border("lake", "gardens", [(100, 90), (100, 74)], "Through the garden hedge", "none", sign=False)
    m.border("gardens", "chapel", [(100, 74), (128, 74)], "Out by the graves", "none", sign=False)
    m.border("gardens", "chapel", [(128, 74), (156, 70)], "Out by the graves", "hedge", "g_statue")
    m.border("lake", "chapel", [(100, 74), (98, 60), (100, 40)], "Through the lych gate", "hedge", "g_statue")
    m.border("lake", "north", [(0, 32), (34, 34), (62, 38), (100, 40)], "Up the terrace steps", "hedge", "g_planter")
    m.border("chapel", "north", [(100, 40), (156, 39)], "Up the terrace steps", "hedge", "g_planter")
    # Trees standing about in the park, each with room to be looked at.
    m.scatter("^", 0.08, (12, 12, 132, 122), 7, where=lambda x, y: m.cover[y][x] in " g")
    for a in [(66, 118, 10, 8), (52, 26, 10, 7), (96, 40, 8, 6), (126, 112, 8, 8), (86, 66, 7, 7)]:
        m.patch(*a, "m")
    for a in [(64, 108, 5, 3), (86, 74, 4, 4), (100, 62, 4, 3), (124, 96, 4, 4), (56, 22, 5, 3)]:
        m.grass(*a)
    m.chest((62, 122), (122, 118), (16, 50), (140, 60))
    m.scatter("c", 0.003, None, 8)
    m.spread((56, 98, 36, 34), 4, ["gg", "zz", "zg", "gg"], 9)
    m.spread((92, 92, 42, 40), 5, ["ggg", "vg", "zz", "gg", "vgg"], 9)
    m.spread((96, 40, 46, 34), 4, ["ss", "ssg", "vg", "zz"], 9)
    m.pack(118, 60, "h")
    m.pack(134, 48, "h")
    m.spread((101, 75, 27, 15), 2, ["ggg", "zz"], 9)
    m.spread((12, 34, 60, 16), 4, ["aa", "aaa", "gg", "ss"], 9)
    m.spread((70, 44, 28, 46), 4, ["aag", "ggs", "gg", "zgg"], 9)
    m.spread((18, 14, 44, 22), 4, ["gg", "vgg", "ss", "ggg"], 9)
    m.pack(68, 28, "gg")
    m.pack(88, 19, "vg")
    m.pack(70, 19, "h")
    m.spot("The Lime Drive", 70, 102, 18, 32)
    m.spot("Perrin's Shed", 96, 112, 10, 8)
    m.spot("The Rose Garden", 100, 74, 29, 17)
    m.spot("The Ruined Chapel", 106, 40, 28, 34)
    m.spot("The Boathouse", 17, 34, 18, 14)
    m.spot("The North Lawn", 62, 12, 34, 24)
    m.save(
        display_name="The Hollowmere Grounds", biome="grounds", depth=2, level_min=2, level_max=4,
        goal="Cross the estate and open the old gate to the Wychwood road.",
        next_map="camp", unlocks=["wychwood_edge"], sides=["ice_house"], trees=["lime", "lime", "yew", "cypress"],
        intro=[
            keeper("That's the Hollowmere Grounds out there. The family's all gone, and I don't think anybody's told the hedges. They get about on their own at night."),
            keeper("Doctor Vask went out by the far gate, onto the woods road, and it's been shut ever since. You'd need the winch handle to open it, and nobody's seen that since she left."),
            keeper("Old Perrin'll know where it went. He's the groundsman, and you'll find him east of the drive, if the hedges haven't got him. I've told him to come in, but he says somebody has to water things."),
        ],
        npc={"label": "Old Perrin, groundsman", "outfit": "perrin", "lines": [
            perrin("Mind the borders, would you? I'm not worried about the flowers. It's you I'm worried about.")],
            "after": {
                "key": [perrin("That's the one. The boathouse is round the far side of the lake, and the handle'll be hanging up inside, if the damp's left any of it.")],
                "handle": [perrin("Before you touch that winch, light the four lamps on the lawn. The order's on the old sundial in the middle, sunrise first and the night lamp last. Her ladyship had it so, and the hedges remember.")]}},
        journal="The estate grounds lie between the camp and the woods. Vask left by the far gate and it has been shut since. Old Perrin, the groundsman, knows how to open it. The hedges would rather nobody did.",
        journal_done="You lit the lawn, wound the old gate open and crossed the Grounds. The Wychwood road is open. Old Perrin has gone back to his roses.",
        steps=[
            {"id": "perrin", "kind": "talk", "stage": "The groundsman", "label": "Find Old Perrin at the potting shed, east of the drive", "dialogue": [
                perrin("The woods gate? The lady doctor went out that way in the spring, with a handcart. She had me wind it shut behind her and told me to lose the handle, so I did."),
                perrin("I lost it in the boathouse. And I put the boathouse key in the chapel, because nobody goes in the chapel any more. You'll see why."),
                perrin("She was crying, and trying not to let me see it. So I looked at the roses, and I gave her some apples for the road.")]},
            {"id": "key", "kind": "find", "stage": "The winch handle", "label": "Find the boathouse key in the ruined chapel, past the rose garden", "item": "Boathouse Key", "icon": "boathouse_key", "about": "Boathouse key. The tag reads: PLEASE DO NOT FEED THE LAKE."},
            {"id": "boathouse", "kind": "use", "lock": True, "at": "vault", "requires": ["key"], "stage": "The winch handle", "label": "Unlock the boathouse on the far shore of the Black Lake", "look": "lock"},
            {"id": "handle", "kind": "find", "requires": ["boathouse"], "stage": "The winch handle", "label": "Take the winch handle from the boathouse", "item": "Winch Handle", "icon": "windlass_handle", "about": "Winch handle. Stored beside half a rowing boat. The lake had the other half."},
            {"id": "lamps", "kind": "sequence", "stage": "The woods gate", "label": "Light the four lamps on the North Lawn, in the order on the sundial", "look": "sun_lamp", "verb": "Light",
                "parts": ["SUNRISE LAMP", "NOON LAMP", "SUNSET LAMP", "NIGHT LAMP"], "clue_look": "sundial",
                "clue": "Carved round the sundial: 'Sunrise, noon and sunset, and a light for the night.'",
                "fail": "The lamps gutter out, and every hedge on the lawn is slightly closer than it was.", "dialogue": [
                    perrin("I can see them from here! Her ladyship used to stand at that window every night until all four were lit. I'd forgotten how it looked.")]},
            {"id": "winch", "kind": "use", "requires": ["lamps"], "stage": "The woods gate", "label": "Fit the handle and wind the woods gate open", "look": "windlass", "gate": True, "verb": "WIND THE GATE", "dialogue": [
                keeper("I heard that from here! That gate's not moved since the doctor went. Come back to the fire and get warm, and then it's the woods for you.")]},
        ])


def wychwood_edge():
    """Open oak wood: glades, a stream to ford and the coalers' clearing. You can always see the next thing."""
    m = Map("wychwood_edge", 156, 146, 5)
    m.box(9, 9, 138, 128)
    for cx, cy, rx, ry in [(9, 9, 20, 14), (147, 9, 18, 16), (9, 137, 20, 16), (147, 137, 20, 14), (9, 70, 7, 22), (147, 66, 8, 20),
                           (54, 8, 16, 6), (108, 8, 12, 6), (48, 138, 18, 6), (112, 138, 14, 6)]:
        m.blob(cx, cy, rx, ry, "#", 0.55, 2)
    # Solid wood north-west of the stream and behind the stones: the road out goes straight into it.
    m.box(4, 4, 38, 62, "#")
    m.box(40, 4, 60, 28, "#")
    m.blob(38, 44, 10, 20, "#", 0.4, 2)
    m.blob(72, 26, 28, 8, "#", 0.4, 2)
    # The stream, east to west across the middle, with two fords.
    m.road([(76, 132), (72, 114), (60, 104)], 1.6, 3)
    m.road([(60, 104), (66, 88), (80, 74), (84, 62), (80, 50), (78, 36)], 1.6, 3)
    m.road([(60, 104), (40, 100), (26, 88)], 1.1, 2.4)
    m.road([(72, 114), (96, 108), (120, 106)], 1.1, 2.4)
    m.road([(120, 106), (128, 84), (124, 60), (126, 34)], 1.1, 2.4)
    m.road([(126, 34), (106, 44), (82, 52)], 1.1, 2.4)
    m.water([(4, 70), (24, 72), (44, 66), (62, 70), (84, 66), (104, 62), (122, 68), (152, 60)], 2.0)
    # The coalers' clearing: tents round a fire, and their kilns gone cold.
    m.clear(46, 92, 28, 24)
    m.patch(60, 103, 14, 10, "a", 0.3)
    m.dress("t_tent", (52, 96), (50, 102), (54, 110))
    m.dress("t_fire", 58, 106)
    m.dress("y_logs", (56, 95), (70, 100), (69, 108), (48, 107))
    m.dress("y_stump", (61, 108), (56, 108))
    m.dress("t_bed", 51, 105)
    m.put(58, 101, "n")
    m.step("kilns", 64, 96)
    m.step("kilns#1", 70, 104)
    m.step("kilns#2", 64, 112)
    m.dress("y_kiln", (66, 95), (72, 103), (66, 113))
    # The stream bend, where Tamsin dropped her tinderbox.
    m.step("tinder", 27, 78)
    m.dress("y_stone", (24, 80), (30, 79))
    m.dress("y_logs", (22, 84))
    # The broken cart on Vask's trail, east.
    m.clear(119, 27, 12, 10)
    m.dress("f_cart", 126, 30)
    m.dress("k_sacks", (128, 32), (123, 29))
    m.step("docket", 124, 32)
    m.dress("k_barrel", 121, 35)
    # A warden's snare camp with the wheel propping up a kennel.
    m.clear(114, 100, 14, 12)
    m.dress("y_kennel", (117, 102), (121, 102), (125, 104))
    m.dress("t_tent", 117, 109)
    m.dress("t_fire", 121, 108)
    m.step("wheel", 124, 108)
    # The standing stones on the north road.
    m.clear(66, 40, 26, 22)
    m.dress("y_stone", (70, 46), (74, 42), (82, 42), (87, 47), (88, 54), (69, 53), (74, 58), (86, 58))
    m.step("stones", 72, 50)
    m.step("stones#1", 79, 44)
    m.step("stones#2", 85, 51)
    m.gateway(78, 34)
    m.clear(73, 126, 8, 8)
    m.put(76, 130, "S")
    m.dress("t_sign", (79, 124), (76, 78))
    m.trim("n", "tinder", "kilns", "wheel", "docket", "stones")
    # Four parts of the wood. The stream does most of the dividing.
    m.region("coalers", "The Coalers' Wood", (40, 110), "Tamsin's people were burning charcoal here before anybody drew a map.", ["oak", "oak_wide", "oak"], "l", 0.5)
    m.region("snares", "The Snare Wood", (120, 110), "The Board's men hunt this side of the wood, so mind your feet.", ["dead", "pine", "dead", "oak"], "u", 0.35)
    m.region("stones", "The Ringing Heath", (78, 48), "It's open ground up here, and the stones ring if you tread near them.", ["pine", "dead"], "m", 0.6)
    m.region("cart", "The Autumn Rides", (116, 50), "Carts come through this way, and the doctor's was the last of them.", ["oak_autumn"], "l", 0.8)
    stream = [(0, 70), (24, 72), (44, 66), (62, 70), (84, 66), (98, 63), (104, 62), (122, 68), (156, 59)]
    m.border("coalers", "stones", stream[:6], "Over the ford", "none", "y_stone")
    m.border("snares", "cart", stream[5:], "Over the stream", "none", "y_stone")
    m.border("coalers", "snares", [(98, 63), (95, 84), (100, 106), (96, 146)], "Past the Board's snare line", "bank", "y_stump")
    m.border("stones", "cart", [(98, 63), (98, 40), (94, 0)], "Down off the heath", "bank", "y_logs")
    m.thickets(12, 3, 6)
    m.groves(26, (6, 11))
    for i in range(26):
        x, y = m.rng.randrange(14, 142), m.rng.randrange(14, 132)
        m.patch(x, y, m.rng.randrange(5, 11), m.rng.randrange(4, 9), m.rng.choice("llgm"))
    m.scatter("y_stump", 0.02, None, 14)
    for a in [(90, 100, 5, 4), (108, 26, 5, 4), (128, 92, 5, 4), (60, 58, 4, 3), (96, 74, 4, 3)]:
        m.grass(*a)
    m.scatter("c", 0.003, None, 9)
    m.chest((30, 108), (130, 118), (134, 22), (58, 46))
    m.spread((78, 70, 60, 56), 9, ["gg", "aa", "ggg", "ss", "vgg", "ggs", "zz", "aa", "ggg"], 10)
    m.spread((12, 74, 40, 50), 5, ["ggg", "ss", "aa", "gg", "zs"], 9)
    m.pack(110, 114, "h")
    m.pack(44, 86, "h")
    m.spread((98, 14, 42, 52), 8, ["vgg", "aa", "zz", "ggs", "a", "vg", "aag", "ss"], 9)
    m.spread((48, 36, 50, 34), 6, ["gg", "sss", "aa", "vgg", "zz", "ssg"], 9)
    m.pack(76, 53, "vgg")
    m.pack(58, 62, "h")
    m.spot("The Coalers' Clearing", 44, 90, 32, 28)
    m.spot("The Stream Bend", 14, 70, 26, 20)
    m.spot("The Snare Camp", 112, 98, 18, 16)
    m.spot("The Broken Cart", 114, 24, 20, 16)
    m.spot("The Ringing Stones", 64, 36, 30, 28)
    m.save(
        display_name="The Edge of Wychwood", biome="wychwood", depth=3, level_min=3, level_max=5,
        goal="Find the charcoal-burners, and pick up Doctor Vask's trail.",
        next_map="camp", unlocks=["deep_wychwood"], trees=["oak", "oak_wide", "oak", "oak_autumn", "pine"],
        intro=[
            keeper("This is where the wood starts. I've kept the gate for thirty years, and I've never once gone further in than you can hear the camp."),
            keeper("There's charcoal-burners camped just inside, or there used to be. Ask for Tamsin. If the doctor bought so much as a loaf in those woods, Tamsin'll know about it."),
            keeper("And if you hear dogs, they aren't ours. They belong to the Board. There's a Warden Ashby in there, and he's looking for the same woman you are."),
        ],
        npc={"label": "Tamsin, charcoal-burner", "outfit": "charcoal", "giver": "tamsin", "lines": [
            tamsin("The smoke's the only thing that keeps the wasps off. You'll live if you stand downwind of it, but you'll end up smelling like me.")],
            "after": {
                "tinder": [tamsin("That's my tinderbox! Light the north kiln first. The wind's coming down off the hill, so each one draws from the one before it.")],
                "kilns": [tamsin("Her cart went over somewhere north-east of here, past the ford. I heard it go, and I heard her apologise to it.")],
                "docket": [tamsin("She went north, then, past the ringing stones. They ring if you tread on them, and the brambles draw back off the road for as long as they're ringing. So don't dawdle.")]}},
        journal="The edge of Wychwood. The charcoal-burners knew Vask, and the Board's hounds are here ahead of you. Win Tamsin's trust, find out which way the doctor went, and follow.",
        journal_done="The Coalers are burning again, and Vask's docket says she went north past the stones with a load for a hill. Warden Ashby is camped across her trail.",
        steps=[
            {"id": "tamsin", "kind": "talk", "who": "Tamsin, charcoal-burner", "stage": "The Coalers' camp", "label": "Find Tamsin at the charcoal-burners' clearing, up the track", "dialogue": [
                tamsin("I might know a lady doctor. But a man in a grey coat came round asking me the same thing, and when I said I didn't, he set his dogs on us."),
                tamsin("Do us a good turn, and we'll see. The wasps get in when our kilns are out, and I dropped the tinderbox running from those dogs. It'll be by the stream bend, west of here.")]},
            {"id": "tinder", "kind": "find", "requires": ["tamsin"], "stage": "The Coalers' camp", "label": "Find Tamsin's tinderbox at the stream bend, west of the camp", "item": "Tinderbox", "icon": "tinderbox", "about": "Tinderbox, dry. The dog beside it had been less careful."},
            {"id": "kilns", "kind": "sequence", "requires": ["tinder"], "stage": "The Coalers' camp", "label": "Light the Coalers' three kilns, starting upwind", "look": "brazier", "verb": "Light",
                "parts": ["NORTH KILN", "MIDDLE KILN", "SOUTH KILN"], "clue": "The wind is off the hill, from the north. Each kiln draws from the one before it.",
                "fail": "The kiln chokes on its own smoke, and takes the others with it.", "dialogue": [
                    tamsin("There, now it smells like home. All right, I do know her. She came through in the spring and bought charcoal off us, and then she broke a wheel off her cart."),
                    tamsin("The cart's still out there, north-east of here. You'd have to get the wheel back off Ashby's lot, though. They're using it to prop up a kennel.")]},
            {"id": "wheel", "kind": "find", "stage": "The doctor's trail", "label": "Take the cart wheel back from the Board's snare camp in the Snare Wood, east of the Coalers", "item": "Cart Wheel", "icon": "cart_wheel", "about": "Cart wheel. Until recently, the structural part of a kennel."},
            {"id": "docket", "kind": "read", "requires": ["wheel"], "stage": "The doctor's trail", "label": "Put the wheel on Vask's broken cart, north-east, and read what's left aboard",
                "prop": {"kind": "ledger", "title": "DELIVERY DOCKET, O. VASK", "text": "To the hill, by hand: 2 fuses, ceramic. 1 spool. 1 bottle cough mixture (for Tamsin's boy, do NOT forget again). 6 sacks charcoal. If found: please push. Past the ringing stones, keep on north until it stops being a wood."},
                "dialogue": [tamsin("She wrote down my boy's medicine. She'd all that to carry, and the dogs behind her, and she still wrote that down."),
                    tamsin("It'll be the Hollow Hill she means. That's north, past the ringing stones. You'd best be quick, because Ashby can read as well as you can.")]},
            {"id": "stones", "kind": "timed", "stage": "The north road", "label": "Tread on all three ringing stones before the note dies", "look": "plate", "parts": ["LOW STONE", "TALL STONE", "SPLIT STONE"], "time": 9, "dialogue": [
                tamsin("I can hear them from here! Come and find me by the fire at the gatehouse. I'm bringing the little ones out of the woods until that man's gone.")]},
        ])


def deep_wychwood():
    """Older, darker wood. Ashby's outposts lie round the road to his camp; each one gives you something to use on him."""
    m = Map("deep_wychwood", 150, 146, 4)
    m.box(9, 9, 132, 128)
    for cx, cy, rx, ry in [(9, 9, 22, 18), (141, 9, 22, 14), (9, 137, 18, 18), (141, 137, 18, 16), (9, 74, 8, 24), (141, 78, 8, 20),
                           (44, 138, 16, 7), (104, 138, 18, 6)]:
        m.blob(cx, cy, rx, ry, "#", 0.55, 2)
    # Ashby's camp: a palisade across the road north, with the way on behind it.
    m.box(48, 6, 54, 34, "#")
    m.ring(60, 17, 30, 19, [("s", 13), ("n", 13)], 2)
    m.box(68, 8, 14, 6)
    m.gateway(75, 8)
    m.put(75, 23, "B")
    m.dress("t_tent", (62, 19), (66, 18), (84, 18), (87, 20))
    m.dress("y_kennel", (61, 28), (61, 31), (88, 28), (88, 31))
    m.dress("t_fire", (70, 19), (80, 19))
    m.dress("y_logs", (64, 34), (86, 34))
    m.step("map", 72, 10)
    # Roads.
    m.road([(74, 132), (72, 116), (80, 100), (76, 80), (74, 58), (74, 42)], 1.8, 3.4)
    m.road([(80, 100), (102, 96), (120, 102)], 1.1, 2.4)
    m.road([(76, 80), (52, 82), (30, 90)], 1.1, 2.4)
    m.road([(74, 58), (98, 60), (122, 54)], 1.1, 2.4)
    m.road([(74, 58), (48, 54), (26, 46)], 1.1, 2.4)
    m.road([(120, 102), (128, 78), (122, 54)], 0.9, 2.2)
    m.road([(30, 90), (22, 68), (26, 46)], 0.9, 2.2)
    m.water([(4, 118), (28, 112), (50, 106), (66, 108), (84, 112), (106, 118), (124, 122), (148, 120)], 2.0)
    m.blob(46, 68, 8, 5, "~", 0.4)
    # The lock-up, where Wick is.
    m.clear(112, 96, 18, 13)
    m.hut(118, 98, 6, 4, ("s", 2))
    m.put(120, 99, "n")
    m.dress("y_kennel", (113, 98), (113, 102))
    m.dress("t_fire", 115, 106)
    m.dress("y_logs", (127, 104), (128, 100))
    # The smokehouse and the look-out.
    m.clear(22, 84, 16, 13)
    m.hut(26, 86, 6, 5, ("s", 2))
    m.step("ham", 28, 87)
    m.dress("k_barrel", (31, 90), (26, 90))
    m.dress("t_fire", 24, 94)
    m.dress("y_logs", 35, 88)
    m.clear(17, 38, 18, 14)
    m.dress("t_tent", (21, 41), (26, 40))
    m.dress("y_stump", (24, 45), (28, 44))
    m.step("horn", 22, 45)
    m.dress("y_stone", (18, 48), (32, 41))
    # The kennels, east of his gate.
    m.clear(113, 46, 19, 15)
    m.dress("y_kennel", (116, 48), (120, 47), (124, 47), (128, 48), (129, 52), (129, 56))
    m.step("kennels", 121, 52)
    m.dress("t_sign", (78, 45), (70, 124))
    m.clear(70, 126, 9, 8)
    m.put(74, 130, "S")
    m.trim("n", "ham", "horn", "kennels", "B", "map", reach=20)
    # Four parts: the bank you arrive on, a side road each way, and Ashby's own ground across the north.
    m.region("bank", "The Near Bank", (60, 124), "This is the last ground that Warden Ashby doesn't patrol.", ["oak", "oak_wide"], "m", 0.5)
    m.region("pool", "The Drowned Oaks", (36, 100), "Ashby keeps his smokehouse down here, where the damp won't bother anybody else.", ["dead", "oak_wide", "dead"], "u", 0.5)
    m.region("kennel", "The Kennel Wood", (100, 74), "The hounds are kept on this side, and so are the prisoners.", ["pine", "pine_tall", "pine"], "l", 0.7)
    m.region("warden", "The Warden's Ground", (40, 40), "Ashby had it cleared so that he could see anybody coming.", ["pine_tall", "dead"], "a", 0.3)
    stream = [(0, 118), (28, 112), (50, 106), (66, 108), (84, 112), (106, 118), (124, 122), (150, 120)]
    m.border("bank", "pool", stream[:4], "Over the stream", "none", "y_stone")
    m.border("bank", "kennel", stream[3:], "Over the ford", "none", "y_stone")
    m.border("pool", "kennel", [(66, 108), (68, 90), (65, 70), (64, 54)], "Across the ridge", "bank", "y_stump")
    m.border("pool", "warden", [(0, 62), (24, 61), (44, 60), (64, 54)], "Past the Board's notices", "bank", "y_logs")
    m.border("kennel", "warden", [(64, 54), (88, 50), (106, 43), (112, 39), (150, 38)], "Past the Board's notices", "bank", "y_logs")
    m.thickets(14, 3, 6.5)
    m.groves(34, (6, 11), None, 7)
    for i in range(28):
        x, y = m.rng.randrange(14, 136), m.rng.randrange(40, 132)
        m.patch(x, y, m.rng.randrange(5, 11), m.rng.randrange(4, 9), m.rng.choice("lllg"))
    m.scatter("y_stump", 0.02, None, 15)
    for a in [(94, 82, 5, 4), (56, 94, 5, 3), (104, 74, 4, 4), (40, 126, 5, 4), (96, 50, 4, 3)]:
        m.grass(*a)
    m.scatter("c", 0.003, None, 9)
    m.chest((44, 122), (116, 124), (132, 40), (16, 34))
    m.pack(114, 104, "vgg")
    m.pack(24, 92, "gg")
    m.pack(30, 48, "vgg")
    m.pack(117, 57, "vggg")
    m.spread((84, 104, 52, 28), 4, ["zz", "aa", "ss", "ggg", "a"], 10)
    m.spread((14, 98, 50, 34), 4, ["zz", "sss", "aa", "gg", "zs"], 10)
    m.spread((40, 62, 34, 38), 4, ["ggg", "zz", "aa", "ss"], 10)
    m.spread((82, 62, 46, 34), 5, ["ss", "vgg", "zzs", "aa", "ggg"], 10)
    m.spread((14, 26, 44, 52), 6, ["aa", "ggg", "ss", "zz", "vgg", "aa"], 10)
    m.spread((86, 42, 48, 30), 2, ["sss", "zz"], 9)
    m.pack(60, 48, "ggg")
    m.pack(88, 48, "vgg")
    m.pack(100, 88, "h")
    m.pack(44, 44, "h")
    m.spot("The Lock-Up", 110, 94, 22, 17)
    m.spot("The Smokehouse", 20, 82, 20, 17)
    m.spot("The Look-Out", 15, 36, 22, 18)
    m.spot("The Kennels", 111, 44, 23, 19)
    m.spot("Warden Ashby's Camp", 60, 17, 30, 19)
    m.spot("Behind the Camp", 68, 8, 14, 6)
    m.save(
        display_name="The Heart of Wychwood", biome="wychwood", gate_style="deep_wood", depth=4, level_min=5, level_max=7,
        goal="Get Warden Ashby off Doctor Vask's trail.", darkness=0.26,
        next_map="camp", unlocks=["hollow_hill"], trees=["oak_wide", "pine", "pine_tall", "oak", "dead"],
        intro=[
            tamsin("It's all old trees past the stones. My gran never let us play up here. She said they were listening, and we weren't to tell them our names."),
            ashby("I have a warrant for Ottoline Vask and for her machine. This is the only road north, my camp is on it, and I can wait as long as I like. The Board pays me by the day."),
            tamsin("He's got my Wick in there. He's locked him in a shed, east of the road. Would you find him first? He's no good on his own."),
        ],
        npc={"label": "Wick, a charcoal-burner", "outfit": "wick", "lines": [
            wick("I'm not going out there till it's quiet. I've been in this shed for a week, and I've got quite good at it.")],
            "after": {"kennels": [wick("I heard them go! That's every dog in the wood, off home for its dinner. Get up there now, while he's still shouting for them.")]}},
        journal="Warden Ashby has a warrant for Vask and her machine, and his camp is across her trail. Free Tamsin's man Wick, turn Ashby's hounds against him, and then go through his gate.",
        journal_done="Ashby is off the case. His search map had one place he hadn't looked, ringed in red: the Hollow Hill, north of his camp.",
        steps=[
            {"id": "wick", "kind": "talk", "stage": "The man in the shed", "label": "Find Tamsin's man Wick in the Board's lock-up, east of the road", "dialogue": [
                wick("You're not one of his, are you? They never knock. Did Tamsin send you? He's been asking me about that doctor all week, and I don't even know her."),
                wick("You won't get in by his gate, not with that pack loose behind it. But they're only hungry. He whistles at them, and he thinks that's the same as feeding them."),
                wick("He keeps a ham in the smokehouse, out west, and there's a hunting horn at the look-out past the pool. Blow the horn, leave the ham at the kennels, and they'll be off.")]},
            {"id": "ham", "kind": "find", "stage": "Call off the pack", "label": "Take the ham from the smokehouse, west of the road", "item": "Cured Ham", "icon": "cured_ham", "about": "Cured ham. WARDEN'S OWN. The dogs were never told about it."},
            {"id": "horn", "kind": "find", "stage": "Call off the pack", "label": "Take the hunting horn from the look-out, north-west past the pool", "item": "Hunting Horn", "icon": "hunting_horn", "about": "Hunting horn, calls engraved down the side. DINNER shows no sign of use."},
            {"id": "kennels", "kind": "use", "requires": ["ham", "horn"], "stage": "Call off the pack", "label": "Blow DINNER at the kennels, north-east, and leave the ham there", "look": "lever", "verb": "BLOW THE HORN", "dialogue": [
                ashby("Who blew that? That's a Board horn, and those are the Board's dogs! Come back here! Heel! HEEL!"),
                wick("And they've left his gate wide open! There's nobody in there with him now. I don't think there ever was, really.")]},
            {"id": "ashby", "kind": "boss", "stage": "Serve the Warden", "label": "Stop Warden Ashby in his camp on the north road", "dialogue": [
                ashby("You've no idea what she's built, or what they'll send for it. You should have dealt with me. I was... the polite one."),
                wick("Is that him finished? His map's on the table behind the camp. He used to stand over it half the night, talking to it.")]},
            {"id": "map", "kind": "read", "stage": "What Ashby knew", "label": "Read Ashby's search map, behind his camp",
                "prop": {"kind": "report", "title": "SEARCH OF WYCHWOOD, SHEET 9", "text": "Stream: nothing. Heath: rings. Coalers: rude. HOLLOW HILL: not searched. Men report humming, warm grass, and a door 'that was not there when we looked at it'. Dogs refuse. Will go up myself on Friday. If Vask is anywhere, she is under that."},
                "dialogue": [wick("The Hollow Hill. He was going up there on Friday, he told me so every day. I think he was frightened of it, and he hadn't got anybody to say it to but me."),
                    wick("Well, he won't be going now. Come back to the fire. Tamsin will want to hear about this, and I want to see Tamsin.")]},
        ])


def hollow_hill():
    """The way from the woods to the lab: a bare hill that hums, and a doctor who won't open the door until you've been useful."""
    m = Map("hollow_hill", 140, 136, 6)
    m.rim = 14
    m.box(9, 9, 122, 118)
    for cx, cy, rx, ry in [(9, 9, 16, 16), (131, 9, 16, 16), (9, 127, 20, 16), (131, 127, 20, 16), (9, 66, 7, 18), (131, 70, 7, 18),
                           (40, 128, 14, 6), (100, 128, 14, 6)]:
        m.blob(cx, cy, rx, ry, "#", 0.55, 2)
    # The hill itself: a great round bank, with the door in its south face.
    m.blob(70, 28, 26, 12, "#", 0.18)
    for y in range(14, 44):
        for x in range(40, 100):
            if m.at(x, y) == "#":
                m.hold.add((x, y))
    m.clear(58, 41, 25, 14)
    m.box(68, 36, 5, 6)
    for y in range(34, 42):
        for x in (66, 67, 73, 74):
            m.g[y][x] = "#"
            m.hold.add((x, y))
    m.box(66, 34, 9, 2, "#")
    m.ground(68, 36, 5, 6, "o")
    m.lock("door", (68, 40), (69, 40), (70, 40), (71, 40), (72, 40))
    m.gateway(70, 36)
    # Roads.
    m.road([(70, 122), (68, 106), (74, 90), (70, 70), (70, 48)], 1.6, 3.2)
    m.road([(74, 90), (96, 92), (112, 84)], 1.0, 2.4)
    m.road([(70, 70), (46, 74), (26, 84)], 1.0, 2.4)
    m.road([(70, 58), (96, 54), (114, 42)], 1.0, 2.4)
    m.road([(70, 58), (44, 52), (24, 40)], 1.0, 2.4)
    m.patch(70, 48, 26, 12, "g", 0.4)
    m.patch(70, 44, 30, 18, "m", 0.4)
    # The handcart, abandoned with one of the fuses still in it.
    m.clear(106, 79, 13, 11)
    m.dress("f_cart", (113, 82))
    m.dress("k_sacks", (115, 84), (110, 81))
    m.step("cart", 111, 85)
    m.step("mixture", 115, 87)
    # A fallen watch-post, and a dig where somebody found a cable.
    m.clear(20, 79, 14, 12)
    m.dress("y_logs", (23, 81), (30, 88))
    m.dress("c_trestle", (22, 86))
    m.dress("w_pipe", (26, 82), (28, 82))
    m.step("fuse", 27, 86)
    m.clear(17, 34, 15, 13)
    m.dress("w_pipe", (20, 37), (22, 37), (24, 37))
    m.dress("c_drum", (28, 38))
    m.step("fuse2", 23, 41)
    # The junction posts along the buried cable.
    m.clear(106, 36, 18, 14)
    m.dress("w_pipe", (109, 46), (113, 46), (117, 46))
    m.step("posts", 109, 40)
    m.step("posts#1", 115, 38)
    m.step("posts#2", 120, 43)
    m.dress("l_turbine", 121, 38)
    # Her signal lamp and the mirrors, on the lawn in front of the door.
    m.step("signal@lamp", 60, 53)
    m.step("signal", 60, 44)
    m.step("signal#1", 80, 44)
    m.step("signal@eye", 80, 52)
    m.put(75, 43, "n")
    m.clear(66, 116, 9, 9)
    m.put(70, 121, "S")
    m.dress("t_sign", 74, 114)
    m.trim("cart", "mixture", "fuse", "fuse2", "posts", "signal", "n", "door", reach=21)
    # Four parts: the last trees, a slope each side of the track, and the hill.
    m.region("wood", "The Last of the Wood", (50, 112), "The trees give up a little way north of here.", ["oak", "oak_wide", "pine"], "g", 0.4)
    m.region("west", "The Watch Slope", (36, 88), "The Board put a watch-post here, until the hill leaned on it.", ["pine_tall", "pine"], "g", 0.5)
    m.region("east", "The Carter's Bank", (90, 80), "It's too steep for a handcart, as the doctor found out.", ["oak_autumn", "oak"], "l", 0.7)
    m.region("hill", "The Humming Hill", (50, 50), "The grass is warm, because something underneath it is running.", ["pine", "dead"], "m", 0.75)
    m.border("wood", "west", [(0, 101), (40, 98), (66, 99)], "Out from the trees", "bank", "y_stump")
    m.border("wood", "east", [(66, 99), (90, 102), (140, 98)], "Out from the trees", "bank", "y_stump")
    m.border("west", "east", [(66, 99), (64, 82), (60, 62)], "Over the crest of the track", "bank", "y_stone")
    m.border("west", "hill", [(0, 63), (30, 60), (60, 62)], "Up onto the warm grass", "bank", "y_stone")
    m.border("east", "hill", [(60, 62), (90, 64), (140, 60)], "Up onto the warm grass", "bank", "y_stone")
    m.thickets(15, 3, 6, (12, 56, 116, 68))
    m.groves(18, (6, 10), (10, 56, 120, 70))
    m.scatter("^", 0.1, (10, 10, 120, 46), 7)
    for i in range(22):
        m.patch(m.rng.randrange(14, 126), m.rng.randrange(58, 122), m.rng.randrange(5, 10), m.rng.randrange(4, 8), m.rng.choice("llgm"))
    m.scatter("y_stone", 0.01, (12, 30, 116, 50), 13)
    m.scatter("y_stump", 0.02, (12, 80, 116, 44), 14)
    for a in [(92, 74, 5, 3), (48, 88, 5, 4), (96, 108, 5, 4), (40, 62, 4, 3)]:
        m.grass(*a)
    m.scatter("c", 0.003, None, 9)
    m.chest((44, 110), (100, 110), (124, 30), (16, 50))
    m.pack(107, 88, "ggg")
    m.pack(31, 82, "zz")
    m.pack(28, 44, "aa")
    m.pack(118, 48, "vgg")
    m.spread((80, 92, 46, 30), 5, ["aa", "ss", "ggg", "zz", "vg"], 10)
    m.spread((14, 92, 48, 30), 5, ["ss", "zz", "ggg", "aa", "zs"], 10)
    m.spread((78, 58, 46, 32), 4, ["zz", "sss", "aa", "vgg"], 10)
    m.spread((14, 52, 48, 34), 4, ["sss", "ggg", "aa", "zz"], 10)
    m.spread((92, 20, 36, 36), 3, ["ggg", "ss", "vgg"], 9)
    m.spread((12, 22, 40, 36), 3, ["zz", "vgg", "ss"], 9)
    m.pack(96, 70, "h")
    m.pack(42, 40, "h")
    m.spot("The Handcart", 104, 77, 17, 15)
    m.spot("The Old Dig", 15, 32, 19, 17)
    m.spot("The Fallen Watch-Post", 18, 77, 18, 16)
    m.spot("The Junction Posts", 104, 34, 22, 18)
    m.spot("The Door in the Hill", 56, 36, 29, 20)
    m.save(
        display_name="The Hollow Hill", biome="wychwood", gate_style="hill", depth=4, level_min=6, level_max=7,
        goal="Finish the doctor's delivery, and get her to open the door in the hill.",
        next_map="vask_lab", unlocks=["vask_lab"], trees=["pine", "pine_tall", "oak", "oak_autumn"], darkness=0.12,
        intro=[
            tamsin("This is the Hollow Hill. Put your hand on the grass. It's warm, even in the winter. We used to bring the babies up here when it snowed."),
            tamsin("Her handcart's down the bank, east of the track. She never got that last load inside. If you want her to open the door, I'd turn up with her shopping."),
        ],
        npc={"label": "A brass speaking tube", "sprite": "p_gauges", "lines": [
            say("The tube", "Not today, thank you.", "tube")]},
        journal="The Hollow Hill hums, and there is a door in it. Vask's last delivery never got inside. Finish it, put the lights on for her, and she may answer.",
        journal_done="Vask let you in. Under the Hollow Hill is a Board research annexe, closed on paper, with the doctor in the back of it and the Board's people already through the front.",
        steps=[
            {"id": "cart", "kind": "read", "stage": "The last delivery", "label": "Find Vask's handcart, east of the track",
                "prop": {"kind": "letter", "title": "NOTE PINNED TO A HANDCART", "text": "Whoever finds this: I had to run for it. The hill has lost its power and I cannot open the door from inside. TWO FUSES, ceramic: one fell off by the watch-post, one is at the dig where the cable comes up. The posts wake in the order the current runs. Knock with a light, not a fist. O.V."},
                "dialogue": [tamsin("She's been sat in there in the dark all this time? She'd only to ask, and any one of us would have come. She never did know how to ask.")]},
            {"id": "mixture", "kind": "find", "stage": "The last delivery", "label": "Pick up the bottle rolling about under the cart", "item": "Cough Mixture", "icon": "cough_mixture", "about": "Cough mixture, one bottle, for Tamsin's boy. Three reminders attached, all in her own hand."},
            {"id": "fuse", "kind": "find", "stage": "Power to the hill", "label": "Find a ceramic fuse at the fallen watch-post, west", "item": "Ceramic Fuse", "icon": "ceramic_fuse", "about": "Ceramic fuse. Chewed, rejected, still working."},
            {"id": "fuse2", "kind": "find", "stage": "Power to the hill", "label": "Find the other fuse at the old dig, north-west", "item": "Ceramic Fuse", "icon": "ceramic_fuse", "about": "Ceramic fuse. The Board's diggers found the cable beside it and wrote it down as a root."},
            {"id": "posts", "kind": "sequence", "requires": ["fuse", "fuse2"], "stage": "Power to the hill", "label": "Fit the fuses and wake the junction posts, north-east, in the order the current runs", "look": "lever", "verb": "Throw",
                "parts": ["GENERATOR POST", "CABLE POST", "DOOR POST"], "clue": "The current runs from the generator, along the cable, to the door.",
                "fail": "There's a bang and a smell of burning, and every post goes dark again.", "dialogue": [
                    tamsin("It's humming again! It used to hum like that all night, and you could hear it from our beds. I never knew I'd missed it.")]},
            {"id": "signal", "kind": "beam", "stage": "Knock with a light", "label": "Turn the mirrors to shine the doctor's lamp on the eye beside the door", "look": "projector", "parts": ["mirror", "mirror"], "target": "DOOR EYE", "dialogue": [
                vask("All right, all right, I can see you! Do stop waving that about, they'll see it from the road. Come over to the tube, and speak up.")]},
            {"id": "tube", "kind": "talk", "who": "A brass speaking tube", "stage": "Knock with a light", "requires": ["signal"], "label": "Answer Doctor Vask at the speaking tube", "dialogue": [
                vask("You're the one from my Vat! And you're walking about, that's marvellous. The last one was mostly elbows. Is that the cough mixture? Oh, well done."),
                vask("Now listen. The Board found my front door an hour ago. I mean the real one, not this one. They're inside, putting labels on everything, and I've shut myself in the back."),
                vask("I'll let you in this way. Come and find me, would you? And if you see anything of mine that isn't nailed down, bring it with you.")]},
            {"id": "door", "kind": "use", "lock": True, "at": "vault", "requires": ["tube"], "stage": "Knock with a light", "label": "Go in by the door in the hill", "look": "lock"},
        ])


def vask_lab():
    """A Board annexe the size it always should have been: offices, stores, the river, the vat hall and her back room."""
    m = Map("vask_lab", 122, 112, 3)
    def room(x, y, w, h):
        m.box(x, y, w, h)
    # Front: reception, the open office and the stores, with a corridor below them.
    room(6, 6, 18, 14)
    room(28, 6, 40, 20)
    room(72, 6, 42, 20)
    room(84, 30, 30, 5)
    for x, y, w, h in [(24, 12, 4, 3), (68, 14, 4, 3), (92, 26, 3, 4), (102, 35, 3, 4)]:
        room(x, y, w, h)
    # The river gallery: in at the east end, over the one bridge at the west end.
    room(50, 39, 64, 19)
    m.box(50, 45, 64, 6, "~")
    m.box(58, 45, 3, 6, "=")
    # Behind it: breakers, the vat hall, the library, and the doctor.
    room(6, 62, 26, 18)
    room(36, 62, 48, 26)
    room(88, 62, 26, 18)
    room(6, 86, 26, 20)
    room(88, 86, 26, 20)
    room(36, 94, 48, 12)
    for x, y, w, h in [(58, 58, 3, 4), (32, 70, 4, 3), (84, 70, 4, 3), (18, 80, 3, 6), (32, 98, 4, 3), (58, 88, 3, 6), (100, 80, 3, 6)]:
        room(x, y, w, h)
    m.lock("backroom", (100, 82), (101, 82), (102, 82))
    m.lock("stores", (68, 14), (68, 15), (68, 16))
    # Reception.
    m.put(9, 9, "S")
    for c in [(15, 8), (15, 10), (20, 17)]:
        m.put(*c, "d")
    for c in [(6, 6), (23, 6), (6, 19)]:
        m.put(*c, "p")
    m.dress("a_cabinet", (10, 6), (11, 6), (12, 6))
    m.put(22, 6, "w")
    # The open office.
    for y in (10, 16, 21):
        for x in (33, 34, 41, 42, 49, 50, 57, 58):
            m.put(x, y, "d")
    m.dress("a_cabinet", *[(x, 6) for x in range(30, 66, 2)])
    m.put(67, 6, "x")
    m.put(28, 25, "p")
    m.put(67, 25, "p")
    m.step("card", 53, 13)
    # The stores: racks in rows.
    for y in (10, 14, 19, 23):
        m.dress("b_server", *[(x, y) for x in list(range(76, 84, 2)) + list(range(88, 98, 2)) + list(range(102, 111, 2))])
    m.dress("s_trolley", (73, 8), (99, 12))
    m.step("spool", 111, 8)
    m.scatter("c", 0.5, (72, 6, 42, 20), 6)
    # The gallery's pipes and pumps.
    m.dress("w_pipe", *[(x, 39) for x in range(53, 112, 5) if x != 103])
    m.dress("l_turbine", *[(x, y) for x in (70, 82, 108) for y in (42, 54)])
    # Breakers.
    m.dress("l_console", (8, 62), (12, 62), (28, 62), (24, 62))
    m.dress("b_server", (6, 66), (6, 70), (6, 74), (31, 66), (31, 76))
    m.step("breakers", 10, 72)
    m.step("breakers#1", 18, 66)
    m.step("breakers#2", 26, 72)
    # The vat hall.
    for y in (65, 71, 77, 84):
        m.dress("l_vat", *[(x, y) for x in (40, 45, 50, 66, 71, 76)])
    m.dress("l_console", (56, 63), (62, 63))
    m.step("flask", 81, 85)
    # Papers and books.
    m.dress("m_bookcase", *[(x, 86) for x in range(7, 31, 2) if x not in (17, 19)])
    m.dress("m_bookcase", *[(x, 94) for x in (8, 10, 12, 14, 22, 24, 26, 28)])
    m.dress("a_papers", (9, 99), (27, 103), (13, 104))
    m.dress("l_bench", (17, 100), (20, 100))
    m.step("coil", 8, 103)
    m.dress("t_bed", (38, 95), (42, 95), (46, 95), (72, 95), (76, 95), (80, 95))
    m.dress("a_cabinet", (52, 94), (54, 94), (64, 94), (66, 94))
    # The way to her door, and her back room.
    m.dress("l_bench", (90, 63), (94, 63), (108, 63), (112, 63))
    m.dress("b_server", (89, 72), (113, 72), (89, 77), (113, 77))
    m.dress("m_bookcase", *[(x, 86) for x in (89, 91, 93, 95, 97)])
    m.dress("l_vat", (110, 88), (112, 92))
    m.dress("l_bench", (92, 92), (95, 92))
    m.dress("a_papers", (90, 97), (105, 104))
    m.dress("t_bed", 89, 104)
    m.dress("l_console", (106, 87), (109, 87))
    m.put(97, 97, "n")
    m.gateway(102, 86)
    m.chest((112, 24), (30, 104), (82, 104), (7, 64))
    # Whoever came with the labels.
    m.spread((29, 7, 38, 18), 4, ["ggg", "gsg", "vgg", "gg"], 8)
    m.spread((73, 7, 40, 18), 4, ["gga", "vgg", "gs", "ggh"], 8)
    m.spread((86, 30, 28, 5), 1, ["gsg"], 14)
    m.spread((52, 40, 60, 5), 3, ["vgg", "ggg", "gss"], 11)
    m.spread((52, 51, 60, 6), 4, ["gag", "ggh", "vgg", "ggs"], 10)
    m.pack(24, 76, "agg")
    m.spread((37, 63, 46, 24), 5, ["ggg", "vgg", "ggs", "hgg", "aag"], 8)
    m.spread((7, 88, 24, 17), 2, ["vgs", "ggg"], 8)
    m.spread((38, 96, 44, 9), 3, ["ggg", "gsa", "vgg"], 9)
    m.spread((90, 64, 22, 14), 2, ["vag", "ggs"], 8)
    m.place("Reception", 6, 6, 18, 14)
    m.place("The Open Office", 28, 6, 40, 20)
    m.place("The Stores", 72, 6, 42, 20)
    m.place("The River Gallery", 50, 39, 64, 19)
    m.place("The Breaker Room", 6, 62, 26, 18)
    m.place("The Vat Hall", 36, 62, 48, 26)
    m.place("The Reading Room", 6, 86, 26, 20)
    m.place("The Night Ward", 36, 94, 48, 12)
    m.place("Vask's Back Room", 88, 86, 26, 20)
    m.save(
        display_name="Vask's Hidden Lab", biome="cubicle_farm", music="vask_lab", depth=5, level_min=6, level_max=8,
        goal="Get through the Board's inventory and reach Doctor Vask in the back room.",
        next_map="camp", unlocks=["lowfield"], river_flow=V((1, 0)), river_water=True,
        intro=[
            vask("Can you hear me? I'm on the intercom! This was one of the Board's laboratories. They closed it years ago, and I'm afraid I never gave them the key back."),
            vask("Can you hear me? I'm on the intercom! I'm behind the bulkhead at the far end, and it won't open until the breakers are back on. They keep switching things off to label them."),
            vask("There are people in here with clipboards, throwing my work away. It's eleven years of it. Please be quick, and do mind the wet floor."),
        ],
        npc={"label": "Dr. Ottoline Vask", "outfit": "scientist", "giver": "vask", "lines": [
            vask("The Engine works, you know. It always did. It just costs more than the Board likes to spend on people. Go on, get back to the camp, and I'll keep the lights on for you.")]},
        journal="A Board annexe under the Hollow Hill. The Board's people are labelling everything in it. Save the parts of the Continuity Engine they haven't boxed, get the power on, and reach Vask in the back.",
        journal_done="You reached Vask and saved what the Engine needs. Its power comes off the River Marrow, the river is dropping, and what the river loses the Dungeon gains. It is growing towards Ashgate. Next: follow the water to Lowfield.",
        steps=[
            {"id": "card", "kind": "find", "stage": "Staff only", "label": "Find a Board keycard in the open office", "item": "Board Keycard", "icon": "board_keycard", "about": "Board keycard, K. Pell, Disposals. K. Pell has been disposed of."},
            {"id": "stores", "kind": "use", "lock": True, "at": "vault", "requires": ["card"], "stage": "Staff only", "label": "Open the stores with the keycard", "look": "lock"},
            {"id": "spool", "kind": "find", "requires": ["stores"], "stage": "Save the Engine", "label": "Save the memory spool from the stores", "item": "Memory Spool", "icon": "memory_spool", "dialogue": [
                vask("Oh, you've got the spool! That's you, that is. Well, it's how you're spelled. Do try to keep it dry.")]},
            {"id": "flask", "kind": "find", "stage": "Save the Engine", "label": "Save the gel flask from the vat hall, across the river gallery", "item": "Gel Flask", "icon": "gel_flask", "dialogue": [
                vask("That's the last of the good gel, so be careful with it. And don't sniff it. I know everybody says that, but I'm saying it because of Gerald.")]},
            {"id": "coil", "kind": "find", "stage": "Save the Engine", "label": "Save the continuity coil from the reading room", "item": "Continuity Coil", "icon": "continuity_coil", "dialogue": [
                vask("That's the coil! They've put a label on it that says 'bedspring'. I wound every turn of that by hand, you know. It took me a whole winter.")]},
            {"id": "breakers", "kind": "sequence", "stage": "The back room", "label": "Put the power back on in the breaker room, west", "look": "lever", "verb": "Throw", "parts": ["RIVER BREAKER", "HALL BREAKER", "DOOR BREAKER"],
                "clue": "The power comes in off the river, goes through the hall and ends at her door.", "fail": "Every light in the annexe goes out, and then thinks better of it.", "dialogue": [
                    vask("That's done it! I've got lights! I've got a kettle! Come round to the east side, the bulkhead's free.")]},
            {"id": "backroom", "kind": "use", "lock": True, "at": "vault", "requires": ["breakers"], "stage": "The back room", "label": "Open the bulkhead to Vask's back room, east", "look": "lock"},
            {"id": "vask", "kind": "talk", "who": "Dr. Ottoline Vask", "requires": ["backroom"], "stage": "The back room", "label": "Give Doctor Vask the Engine's parts", "dialogue": [
                vask("You've got all of it! That's the Engine saved, then. As long as this lab has power it'll go on bringing you back, and that's the trouble. The power comes off the River Marrow."),
                vask("The river's dropping, you see. All that water is going down into the Dungeon, and it's making it grow. It's growing towards Ashgate, and that's a city. It's got a library."),
                vask("Rivers don't do that by themselves, so somebody must be sending it down there. Follow it up to Lowfield and find out who. I'll stay here and mind the lights.")]},
        ])


def service_shaft():
    """Out of the lab and up through the sewers: a shaft with side rooms, longer than it was and no kinder."""
    m = Map("service_shaft", 104, 84, 2)
    def room(x, y, w, h):
        m.box(x, y, w, h)
    room(5, 5, 16, 12)
    room(21, 9, 9, 3)
    room(30, 5, 24, 16)
    m.box(38, 10, 8, 5, "~")
    room(54, 11, 10, 3)
    room(64, 5, 24, 14)
    room(74, 19, 3, 9)
    room(62, 28, 34, 16)
    m.box(70, 33, 14, 5, "~")
    room(52, 34, 10, 3)
    room(28, 27, 24, 18)
    room(18, 34, 10, 3)
    room(5, 28, 13, 16)
    room(10, 44, 3, 8)
    room(5, 52, 28, 18)
    m.box(14, 58, 9, 5, "~")
    room(33, 59, 11, 3)
    room(44, 52, 22, 18)
    room(66, 60, 10, 3)
    room(76, 52, 22, 24)
    m.put(8, 9, "S")
    m.gateway(86, 52)
    m.dress("w_pipe", (7, 5), (14, 5), (32, 5), (48, 5), (66, 5), (80, 5), (64, 28), (78, 28), (90, 28), (30, 27), (48, 27), (6, 28), (46, 52), (60, 52), (78, 52), (92, 52))
    m.dress("w_barrel", (19, 15), (52, 19), (86, 7), (86, 17), (94, 42), (29, 43), (6, 42), (31, 68), (64, 68), (96, 74), (77, 74))
    m.dress("w_junk", (31, 19), (65, 17), (50, 43), (16, 30), (7, 68), (46, 67), (96, 54))
    m.dress("w_mushroom", (17, 7), (63, 42), (40, 29), (15, 42), (30, 53), (45, 54), (80, 74))
    m.scatter("c", 0.05, None, 7)
    m.chest((86, 6), (6, 43), (64, 53))
    m.pack(33, 17, "gg")
    m.pack(50, 8, "rr")
    m.pack(70, 9, "gsg")
    m.pack(82, 14, "rrr")
    m.pack(66, 40, "gg")
    m.pack(90, 34, "sg")
    m.pack(36, 34, "rrr")
    m.pack(46, 38, "gsg")
    m.pack(10, 35, "gg")
    m.pack(9, 64, "rrg")
    m.pack(26, 65, "gs")
    m.pack(52, 58, "ggg")
    m.pack(60, 65, "rr")
    m.pack(84, 58, "gsg")
    m.pack(86, 67, "gg")
    m.place("The Tavern's Drains", 30, 5, 24, 16)
    m.place("The Rat Run", 62, 28, 34, 16)
    m.place("The Mushroom Cellar", 28, 27, 24, 18)
    m.place("The Settling Tank", 5, 52, 28, 18)
    m.place("The Foot of the Ladder", 76, 52, 22, 24)
    m.save(
        display_name="The Service Shaft", biome="sewers", depth=1, level_min=1, level_max=2, next_map="overflow_drain",
        goal="Climb out through the drains.",
        intro=[vask("I've left this tape at the bottom of the shaft, in case you're following me. It's where the tavern drains to, so I should hold your nose."),
            vask("I got my cart up here one piece at a time, and I sang to keep my nerve up. There are things living in the walls. I don't think they cared for the singing.")],
        journal="The shaft runs up towards the overflow drain. The residents are not on the plans. Neither are you. Climb.",
        journal_done="You climbed the service shaft. Everything in it now has a grievance.")


def clem(t):
    return say("Clem", t, "clem")


def ice_house():
    """A side place off the Grounds: four cold rooms in a ring, and an under-cook who was only sent out for ice."""
    m = Map("ice_house", 84, 64, 5)
    m.box(12, 40, 15, 13)                  # the door to the park
    m.box(18, 31, 4, 9)
    m.box(10, 14, 20, 17)                  # the straw room
    m.box(30, 20, 9, 4)
    m.box(39, 10, 24, 18)                  # the cutting floor
    m.box(50, 28, 4, 8)
    m.box(36, 36, 36, 16)                  # the long vault
    m.box(68, 11, 10, 14)                  # the foot of the kitchen passage
    m.box(71, 25, 4, 11)
    m.box(27, 43, 9, 4)
    m.put(15, 46, "S")
    m.gateway(12, 46, "X", "w")
    # The ways in and out of each room, left clear; everything else stands along the walls or in rows.
    m.dress("i_ice", (24, 40), (26, 40), (26, 42), (26, 50), (26, 52), (24, 52))
    m.dress("i_ice", (10, 14), (12, 14), (14, 14), (10, 16), (26, 14), (28, 14), (28, 16))
    m.dress("k_sacks", (10, 27), (10, 29), (12, 30))
    m.dress("k_barrel", (28, 28), (28, 30), (26, 30))
    m.dress("candles", (17, 17), (23, 17), (60, 12), (69, 12))
    m.dress("i_swan", 20, 16)
    m.dress("i_ice", (39, 10), (41, 10), (43, 10), (45, 10), (39, 12), (39, 26), (41, 27), (61, 26), (59, 27), (62, 24))
    m.dress("i_sledge", (57, 12), (57, 15))
    for x in (40, 46, 58, 64):             # the vault: ice laid down in rows, a winter to a row
        m.dress("i_ice", (x, 39), (x + 2, 39), (x, 41), (x + 2, 41), (x, 47), (x + 2, 47), (x, 49), (x + 2, 49))
    m.dress("k_shelf", (70, 11), (72, 11))
    m.dress("k_tub", (76, 23))
    m.put(20, 20, "f")
    for i, (x, y) in enumerate([(46, 15), (45, 19), (48, 23)]):
        m.step("blocks" + ("#%d" % i if i else ""), x, y)
    for i, (x, y) in enumerate([(54, 14), (54, 17), (54, 20)]):
        m.step("blocks@%d" % i, x, y)
    m.step("note", 75, 14)
    m.pack(24, 44, "gg")
    m.pack(43, 23, "aa")
    m.pack(59, 20, "gs")
    m.pack(53, 38, "gsg")
    m.pack(44, 44, "aag")
    m.pack(61, 44, "ggs")
    m.pack(69, 50, "sg")
    m.pack(51, 31, "a")
    m.pack(67, 38, "gg")
    m.pack(38, 50, "sg")
    m.pack(70, 21, "gg")
    m.pack(74, 20, "v")
    m.chest((70, 37))
    m.scatter("c", 0.012, None, 8)
    m.place("The Park Door", 12, 40, 15, 13)
    m.place("The Straw Room", 10, 14, 20, 17)
    m.place("The Cutting Floor", 39, 10, 24, 18)
    m.place("The Long Vault", 36, 36, 36, 16)
    m.place("The Foot of the Kitchen Passage", 68, 11, 10, 14)
    m.save(
        display_name="The Ice House", biome="kitchens", tile_art="ice_house", gate_style="icehouse", depth=2, level_min=2, level_max=4,
        side_of="test_grounds", next_map="test_grounds", darkness=0.3,
        cast={"grunt": "silverfish_swarm", "spitter": "marsh_wisp", "supervisor": "sink_lamprey", "gargoyle": "crypt_bat"},
        goal="Somebody has a candle lit in here. See who it is.",
        intro=[clem("Hello? Is that somebody? Mind the step, it's solid ice. I'm through here in the straw, if you're real.")],
        folk=[{"label": "Clem, under-cook", "outfit": "clem", "until": "cleared:ice_house",
               "lines": [clem("I won't stop working, if you don't mind. It keeps my feet from going.")],
               "after": {
                   "clem": [clem("It's just the three, and they slide all right once they've started. The marks on the floor are where the sledge goes.")],
                   "blocks": [clem("Through the long vault and round to the right, that's the passage up to the kitchen. Knock loudly. Cook's a bit deaf on that side.")],
                   "tell": [clem("You go on. I'm only going to sweep up first. You can't leave a floor like this for somebody else to find.")]}}],
        journal="An ice house under the bank by the Black Lake. The door has been shut since the summer of 1806, and somebody inside has a candle lit. It is not on your way.",
        journal_done="Clem went down for ice in the summer of 1806 and worried about being late until you told him nobody was cross. He has gone up to his supper.",
        steps=[
            {"id": "clem", "kind": "talk", "who": "Clem, under-cook", "stage": "The under-cook", "label": "Find out who is in the straw room", "dialogue": [
                clem("Oh, thank goodness. Did Cook send you? I know I've been ages. The door swung shut behind me, and it always sticks in the warm weather."),
                clem("It's for the summer party. She said to run down for three blocks and not stop to talk to anybody, so I ran. I had them all cut before I found out I can't shift them on my own."),
                clem("If you'd lend me a shoulder, I could still have them up there before the puddings. I don't think it can have been much more than an hour.")]},
            {"id": "blocks", "kind": "push", "requires": ["clem"], "stage": "Three blocks of ice", "label": "Push Clem's three blocks of ice onto the marks by the sledges", "look": "i_block",
                "parts": ["ICE BLOCK", "ICE BLOCK", "ICE BLOCK"], "dialogue": [
                    clem("That's all three! Cook said it would take two grown men, and she said it in front of everybody."),
                    clem("I'll rope them on. Would you go ahead and see if the passage is clear? It's past the long vault, and I don't like it in there when the candles are low.")]},
            {"id": "note", "kind": "read", "requires": ["blocks"], "stage": "The kitchen passage", "label": "See whether the passage up to the kitchen is clear, beyond the long vault",
                "prop": {"kind": "letter", "title": "A Note, Pushed Under the Kitchen Door",
                         "text": "Clem, never mind the ice. The old master was taken ill at the table, so there isn't a party, and the carriages have all gone home. We knocked and knocked but you can't have heard us. I've kept you a plate by the range. Come up and have it whatever time it is, and don't let anybody tell you off. Cook."}},
            {"id": "tell", "kind": "talk", "who": "Clem, under-cook", "requires": ["note"], "stage": "The kitchen passage", "label": "Take Cook's note back to Clem", "reward": "clems_ice_mitts", "dialogue": [
                clem("Would you read me the end again? Just the part about the plate."),
                clem("She kept me a plate. I thought they'd all be so cross. I've been practising what I'd say to her, and I'd got it quite good."),
                clem("I think I'll go up, then. It'll have gone cold by now, but I don't mind that. Here, you have my mitts. I shan't want them in the kitchen.")]}])


MAPS = [service_shaft, ice_house, test_grounds, wychwood_edge, deep_wychwood, hollow_hill, vask_lab]
