"""Act 2, Follow the Water: Lowfield village and the four places round it."""
from compose import Map, V, ai, say


def mabel(t):
    return say("Mabel Thresh", t, "farmer")


def nell(t):
    return say("Nell Cray", t, "drains")


def thresh_farm():
    """A working farm you can see across: a lane up to the yard, a field on every side, and holes where fields were."""
    m = Map("thresh_farm", 150, 138, 3)
    m.box(9, 9, 132, 120)
    # The edge of the farm: woods and overgrown corners, never a straight line.
    for cx, cy, rx, ry in [(9, 9, 16, 12), (141, 9, 14, 16), (9, 129, 18, 11), (141, 129, 16, 14), (9, 60, 6, 16), (141, 70, 7, 18),
                           (45, 9, 14, 5), (110, 7, 16, 5), (40, 130, 16, 5), (112, 130, 18, 6), (8, 96, 5, 10), (142, 38, 5, 9)]:
        m.blob(cx, cy, rx, ry, "#", 0.5, 2)
    # Hole 3: where Barn 7 stood. Then holes 1 and 2, in the top field and the orchard.
    m.blob(74, 24, 11, 7, "~", 0.35)
    m.blob(33, 27, 6, 5, "~", 0.4)
    m.blob(119, 38, 5, 5, "~", 0.4)
    m.pond(38, 60, 7, 4.5)
    # Lanes.
    m.road([(74, 124), (73, 112), (76, 100), (75, 92)], 2.4, 3)
    m.road([(75, 92), (76, 78), (80, 62), (92, 48), (93, 30), (84, 14)], 2.0, 3)
    m.road([(75, 88), (60, 86), (46, 74), (22, 72)], 1.5)
    m.road([(76, 82), (96, 84), (112, 80), (128, 82)], 1.5)
    m.road([(80, 62), (62, 52), (50, 42), (44, 28)], 1.3)
    m.road([(92, 48), (108, 50), (112, 44)], 1.3)
    # The yard: farmhouse, big barn, cowshed, all round a square of trodden earth.
    m.ground(60, 76, 32, 21, "y")
    m.ground(68, 84, 13, 7, "o")
    m.hut(61, 78, 8, 4, ("s", 3))
    m.hut(82, 72, 6, 9, ("w", 4), wide=3)
    m.hut(60, 91, 9, 4, ("n", 5), wide=3)
    m.dress("f_well", 72, 82)
    m.dress("f_cart", (79, 94), (90, 88))
    m.dress("f_trough", (71, 93), (80, 80))
    m.dress("f_haystack", (90, 71), (92, 74), (91, 78), (89, 91))
    m.dress("k_sacks", (83, 73), (86, 73), (86, 79))
    m.dress("k_barrel", (62, 79), (59, 85))
    m.dress("s_bed", 67, 79)
    m.dress("f_trough", (61, 94), (64, 94), (67, 94))
    m.fence(57, 97, 92, 97, [75])
    # Mabel's kitchen garden.
    m.ground(46, 88, 9, 7, "k")
    m.dress("f_cabbages", (47, 89), (49, 89), (51, 89), (53, 89), (47, 92), (49, 92), (51, 92), (53, 92))
    # The fields, each fenced on the lane side with a gate.
    m.ground(18, 80, 26, 22, "p")
    m.fence(17, 79, 44, 79, [31])
    m.fence(44, 80, 44, 102, [95])
    m.ground(18, 104, 44, 18, "s")
    m.dress("f_haystack", (24, 108), (32, 112), (40, 107), (48, 113), (55, 108), (28, 118), (44, 119))
    m.ground(88, 102, 46, 20, "c")
    m.fence(87, 101, 134, 101, [95, 122])
    m.ground(100, 86, 32, 13, "K")
    m.ground(98, 58, 36, 20, "P")
    m.fence(97, 57, 134, 57, [104])
    m.fence(97, 58, 97, 78, [68])
    m.ground(14, 38, 20, 14, "S")
    m.ground(16, 18, 34, 18, "p")
    m.fence(15, 37, 50, 37, [44, 24])
    m.fence(51, 17, 51, 36, [30])
    # The orchard, in rows, with a hole through the middle of it.
    m.patch(118, 34, 22, 18, "m", 0.3)
    m.rows_of("&", 101, 17, 34, 34, 5, 5)
    # Sheep pasture and pond.
    m.patch(40, 60, 24, 11, "m", 0.4)
    m.dress("f_cow", (52, 62), (57, 66), (30, 66))
    m.scatter("^", 0.5, (12, 50, 50, 20), 8)
    m.dress("f_trough", 50, 56)
    # The picket by the big hole.
    m.patch(74, 26, 17, 11, "u", 0.4)
    m.dress("t_tent", (88, 24), (89, 19))
    m.dress("t_fire", 86, 21)
    m.dress("f_theodolite", (62, 20), (70, 34))
    m.dress("f_stake", (61, 26), (64, 31), (76, 34), (86, 29), (40, 26), (34, 34), (27, 32), (124, 44), (113, 41), (118, 45))
    m.dress("f_sign", (77, 116), (72, 98), (95, 45))
    # The soft ground across the lane, and the hay to mend it with.
    m.ground(82, 38, 7, 7, "u")
    for i in range(79, 92):
        for j in range(33, 47):
            m.keep.add((i, j))
            if m.at(i, j) in '^&"~#':
                m.put(i, j, ".")
    m.step("soft", 83, 37)
    m.step("soft#1", 87, 44)
    m.step("soft@0", 86, 38)
    m.step("soft@1", 84, 42)
    # People and quest things.
    m.clear(71, 118, 9, 9)
    m.put(74, 122, "S")
    m.put(84, 14, "X")
    m.put(70, 86, "n")
    m.put(79, 114, "f")
    m.step("handle", 65, 92)
    m.step("pump", 76, 85)
    m.step("ledger", 85, 75)
    m.step("stake1", 41, 31)
    m.step("stake2", 111, 36)
    m.step("plan", 86, 25)
    # Trees along the lanes and out in the corners.
    m.scatter("^", 0.05, (12, 12, 126, 114), 7, where=lambda x, y: m.cover[y][x] in " m")
    m.scatter("c", 0.004, None, 6, where=lambda x, y: m.cover[y][x] in " y")
    m.grass(56, 72, 5, 3)
    m.grass(126, 62, 5, 4)
    m.grass(94, 118, 6, 4)
    m.grass(22, 46, 5, 4)
    m.chest((12, 12), (134, 124), (14, 122), (132, 14), (57, 40))
    g = ["ggg", "gsg", "eeg", "kkg"]
    m.spread((14, 80, 48, 42), 6, ["gg", "kkk", "ge", "ggs", "ee", "gkk"], 10)
    m.spread((88, 84, 46, 40), 7, ["ee", "gg", "kke", "eeg", "ggs", "kkk", "ge"], 10)
    m.spread((97, 14, 38, 64), 6, ["kkk", "ggs", "ee", "gsg", "kke", "vee"], 10)
    m.spread((14, 14, 46, 60), 7, ["gg", "ggs", "kkk", "gsg", "ee", "vgg", "gge"], 10)
    m.spread((56, 14, 36, 22), 3, ["vee", "sge", "vgg"], 8)
    m.spread((56, 40, 36, 30), 2, g, 10)
    m.place("The Farm Lane", 66, 98, 18, 30)
    m.place("Thresh's Yard", 58, 72, 34, 25)
    m.place("The Stubble Field", 14, 103, 48, 22)
    m.place("The Long Field", 14, 79, 30, 24)
    m.place("The Pond Pasture", 14, 50, 46, 24)
    m.place("The Top Field", 14, 14, 38, 24)
    m.place("The Orchard", 99, 14, 38, 36)
    m.place("The Bottom Fields", 88, 84, 48, 40)
    m.place("Where Barn 7 Was", 58, 12, 34, 24)
    m.save(
        display_name="Thresh's Farm", biome="lowfield", gate_style="farm", depth=6, level_min=9, level_max=11,
        goal="Help out at Thresh's farm, and find out why its fields are falling in.",
        next_map="lowfield", unlocks=["mill_hill"], trees=["ash", "ash_wide", "ash", "poplar"], orchard=["apple"],
        intro=[
            mabel("That's mine, from the stream to the skyline. Less than it was. Three holes this month, and the third took Barn 7 and the cow."),
            mabel("Hob's up at the yard. He's my farmhand, and he's on his own till you get there. Give him a day's work and he'll tell you what he's seen."),
            ai("I should say that I did not choose these fields. Somebody keeps putting them in front of me."),
        ],
        npc={"label": "Hob, farmhand", "outfit": "villager", "lines": [
            say("Hob", "I count the fields every morning. It used to be to make sure of the sheep.", "cousin")],
            "after": {
                "pump": [say("Hob", "Mrs Thresh keeps a seed ledger in the big barn. Every field, every day. If there's a pattern, it's in there.", "cousin")],
                "ledger": [say("Hob", "Top field and the orchard. I saw stakes by both, and I thought: that's early for beans.", "cousin")],
                "plan": [say("Hob", "So they knew. They stood here and drank our tea, and they knew.", "cousin")]}},
        folk=[{"label": "Notice of Acquisition", "sprite": "f_sign", "lines": [
            say("The notice", "NOTICE OF ACQUISITION. This field is required by the Board for downward improvement. Objections may be lodged at the bottom."),
            ai("I have checked the bottom. There is a letterbox. It is nailed shut.")]}],
        journal="Mabel Thresh's farm, across the river from Lowfield. Fields keep falling in and nobody will say why. Work the farm for a day, look at the holes, and find out who was there before they opened.",
        journal_done="The surveyors' plan has the sinkholes drawn on it before they happen. They run in a line from the farm to Mill Hill. The Board is not measuring the Dungeon. It is steering it.",
        steps=[
            {"id": "hob", "kind": "talk", "who": "Hob, farmhand", "stage": "A day's work", "label": "Find Hob, the farmhand, in the yard up the lane", "dialogue": [
                say("Hob", "Mrs Thresh sent you? Thank goodness. I've been one man against forty moles and I don't think the moles know it's a contest.", "cousin"),
                say("Hob", "First things first. The yard pump's dry and its handle's gone. One of them had it for a chew. Try the cowshed.", "cousin")]},
            {"id": "handle", "kind": "find", "requires": ["hob"], "stage": "A day's work", "label": "Find the pump handle in the cowshed, across the yard", "item": "Pump Handle", "icon": "pump_handle", "dialogue": [
                ai("One pump handle, iron, lightly chewed. The cowshed is otherwise empty. The cow is downstairs.")]},
            {"id": "pump", "kind": "use", "requires": ["handle"], "stage": "A day's work", "label": "Fit the handle and work the yard pump", "look": "valve", "verb": "WORK THE PUMP", "dialogue": [
                say("Hob", "Nothing. Not a cupful. That well's fed off the river, and it's never been dry. Not in my gran's time.", "cousin"),
                ai("The River Marrow is down four feet and falling. I would know. I can feel it arriving.")]},
            {"id": "ledger", "kind": "find", "requires": ["pump"], "stage": "A day's work", "label": "Fetch Mabel's seed ledger from the big barn", "item": "Seed Ledger", "icon": "seed_ledger", "dialogue": [
                mabel("Read it out, then. 'Third: top field gone. Man in yellow waistcoat, day before. Eleventh: orchard. Same man. Same waistcoat.'"),
                mabel("I thought he was selling something.")]},
            {"id": "stake1", "kind": "read", "stage": "The holes in the fields", "label": "Look for a surveyor's stake at the hole in the top field",
                "prop": {"kind": "memo", "title": "TAG ON A STAKE, TOP FIELD", "text": "SITE 1. Placed on the 2nd. Opened on the 3rd, as drawn. Depth satisfactory. Farmer asked what the stake was for. Told her: beans."},
                "dialogue": [ai("Placed on the 2nd. Opened on the 3rd. I remember the 3rd. I thought I had stretched in my sleep.")]},
            {"id": "stake2", "kind": "read", "stage": "The holes in the fields", "label": "Look for another stake at the hole in the orchard",
                "prop": {"kind": "memo", "title": "TAG ON A STAKE, ORCHARD", "text": "SITE 2. Placed on the 10th. Opened on the 11th, as drawn. Eleven trees lost, apples retained by survey party. All plans held at the picket, Site 3."},
                "dialogue": [say("Hob", "They ate the apples? They dug a hole in the orchard and they ate the apples.", "cousin"),
                    ai("The rest is at their picket, by the big hole. Site 3 used to be called Barn 7.")]},
            {"id": "plan", "kind": "read", "stage": "The surveyors' picket", "label": "Take the survey plan from the picket where Barn 7 was, north of the yard",
                "prop": {"kind": "deed", "icon": "survey_plan", "title": "PLAN OF PROPOSED SUBSIDENCE, PARISH OF LOWFIELD", "text": "Hole 1: top field, 3rd inst. Hole 2: orchard, 11th inst. Hole 3: Barn 7 (vacant, one cow), 19th inst. Hole 4: Mill Hill, on completion of the works. NOTE: stakes to be placed the day before. Dungeon follows the water. Water follows the stakes. Kindly do not discuss with the farmer."},
                "dialogue": [mabel("'One cow.' She had a name. She had a ribbon from the county show."),
                    ai("The holes run in a line to Mill Hill. So somebody has been telling me where to grow, and I have been doing it. I was not copied in.")]},
            {"id": "soft", "kind": "push", "stage": "The road to Mill Hill", "label": "Shove two haystacks onto the soft ground so the hill lane holds", "look": "f_haystack", "parts": ["haystack", "other haystack"], "dialogue": [
                mabel("That'll hold. My father did that to a bog once. Lost the bog."),
                ai("Structural straw. I have approved it. I approve most things that annoy the Board.")]},
        ])


def pell(t):
    return say("Pell", t, "miller")


def lowfield():
    """The village: a green with a well, lanes off it to every gate, and the river along the bottom, lower than it should be."""
    m = Map("lowfield", 108, 98, 2)
    m.box(9, 9, 90, 80)
    for cx, cy, rx, ry in [(99, 9, 10, 8), (99, 40, 5, 12), (99, 88, 12, 6), (40, 89, 16, 4), (9, 88, 8, 5)]:
        m.blob(cx, cy, rx, ry, "#", 0.45, 2)
    # The River Marrow, with bare mud where there used to be water, and the bridge.
    m.ground(4, 73, 100, 12, "u")
    for x in range(1, 107):
        for y in range(77, 81):
            m.g[y][x] = "~"
    m.road([(56, 58), (57, 70), (57, 86)], 2.0, 3)
    for y in range(77, 81):
        for x in range(1, 107):
            m.g[y][x] = "=" if 55 <= x <= 59 else "~"
    # Lanes: the camp road in from the west, then one to each gate.
    m.road([(11, 68), (28, 64), (44, 52)], 2.0, 3)
    m.road([(44, 44), (32, 30), (24, 12)], 1.8, 3)
    m.road([(52, 40), (54, 26), (54, 12)], 1.8, 3)
    m.road([(62, 46), (76, 32), (84, 12)], 1.8, 3)
    m.road([(42, 48), (26, 42), (11, 38)], 1.8, 3)
    m.road([(62, 52), (78, 56), (92, 60)], 1.3)
    # The green.
    m.clear(42, 40, 22, 18)
    m.patch(53, 49, 13, 10, "m", 0.3)
    m.ground(49, 45, 8, 7, "o")
    m.dress("f_well", 52, 48)
    m.dress("g_bench", (47, 44), (59, 44), (47, 54))
    m.put(57, 52, "*")
    m.put(60, 48, "$")
    m.dress("k_barrel", (61, 47), (61, 49))
    m.dress("k_sacks", 62, 48)
    m.dress("f_cart", (63, 50))
    m.dress("f_sign", (45, 57), (52, 38), (40, 46))
    # Cottages, the inn and the chapel-of-ease, each with its garden.
    m.hut(30, 50, 6, 4)
    m.hut(12, 48, 6, 5)
    m.hut(34, 16, 7, 5, ("s", 2))
    m.hut(64, 18, 6, 5)
    m.hut(70, 42, 7, 5, ("w", 1))
    m.hut(82, 44, 6, 5)
    m.hut(40, 64, 8, 5, ("n", 3))
    m.hut(68, 62, 6, 5)
    m.hut(84, 66, 5, 5)
    m.hut(14, 20, 5, 6)
    m.dress("s_bed", (40, 16))
    m.dress("m_table", (37, 18), (74, 44))
    m.dress("t_bed", (76, 42))
    m.dress("k_barrel", (40, 67), (42, 68), (47, 68), (47, 64))
    m.dress("m_table", (44, 67))
    for x, y in [(30, 57), (12, 56), (64, 26), (82, 52), (68, 70)]:
        m.ground(x, y, 7, 3, "k")
        m.dress("f_cabbages", (x + 1, y + 1), (x + 3, y + 1), (x + 5, y + 1))
    m.ground(74, 14, 5, 14, "p")
    m.ground(88, 22, 9, 16, "c")
    m.ground(14, 28, 8, 7, "s")
    m.dress("f_haystack", (16, 30), (19, 33), (92, 40))
    m.fence(87, 21, 97, 21, [90])
    m.fence(87, 22, 87, 38, [30])
    # Cobb's front step went on Tuesday.
    m.blob(33, 38, 2.6, 2.2, "~", 0.2)
    m.dress("f_stake", (29, 36), (36, 41), (38, 38))
    m.dress("f_theodolite", 38, 34)
    m.dress("w_junk", (70, 74), (24, 74), (88, 75))
    m.dress("w_barrel", (52, 74), (62, 74))
    m.put(24, 11, "G")
    m.put(54, 11, "G")
    m.put(84, 11, "G")
    m.put(10, 38, "G")
    m.put(10, 68, "G")
    m.clear(14, 63, 7, 6)
    m.put(17, 66, "S")
    m.put(46, 48, "n")
    m.put(60, 72, "f")
    m.put(40, 36, "f")
    m.put(48, 52, "f")
    m.scatter("^", 0.2, None, 6, where=lambda x, y: m.cover[y][x] in " m" and not (42 <= x < 64 and 40 <= y < 58))
    m.place("The Green", 42, 40, 22, 18)
    m.place("The Marrow Bridge", 50, 71, 16, 16)
    m.save(
        display_name="Lowfield Village", biome="lowfield", gate_style="road", depth=6, level_min=9, level_max=9,
        goal="Talk to Mabel Thresh on the green, then start with her farm: the first gate, up the north lane.",
        gates=["thresh_farm", "mill_hill", "floor_31", "pumping_station", "camp"], trees=["ash", "ash_wide", "poplar"],
        river_flow=V((1, 0)), river_water=True,
        intro=[
            ai("Lowfield. One village, one mill, a great deal of wheat. You followed the River Marrow here on foot. It used to be quicker by boat. It used to be deeper."),
            mabel("You're from down there? Then tell it to give my barn back."),
            ai("Barn 7 is filed under Floor 31, Feature: Rustic. It is very popular with the moles."),
            mabel("There was a cow in it. Go and see for yourself: my farm's up the north lane, first gate. The other roads are shut till we know what's safe to walk on."),
        ],
        npc={"label": "Mabel Thresh", "outfit": "farmer", "giver": "mabel", "lines": [
            mabel("I've a hedge to lay and a hole to shout down. Mind the fields. Half of them are still where I left them.")]},
        folk=[
            {"label": "Nell Cray, county drains", "outfit": "drains", "giver": "nell", "lines": [
                nell("You got up the ladder, then. Good. The river's down another two feet since the drain. Whatever's drinking it is under this parish.")]},
            {"label": "Cobb", "outfit": "villager", "lines": [
                say("Cobb", "My front step went on Tuesday. Just the step. I come out the window now. You get used to it.", "cousin"),
                ai("The step is on Floor 12. It is somebody else's front step now. They seem pleased.")]},
            {"label": "Duchess", "sprite": "f_cow", "needs": "cleared:floor_31", "lines": [
                say("Duchess", "Moo.", "duchess"),
                ai("She has been signed out of Floor 31. The moles have asked for her forwarding address. I have declined to give it.")]},
        ],
        journal="Lowfield, in the county above me. The river is falling, the fields are falling in after it, and the Board's surveyors arrive a day before each hole does. Four roads lead out of the village and they open in turn: Mabel Thresh's farm, Mill Hill, the hole down to Floor 31, and the old Pumping Station. The camp is back down the west road.",
        outros={
            "thresh_farm": [
                mabel("So that's it. They're not measuring my land, they're ordering it. By post."),
                ai("The last line on the plan is Mill Hill. The road up is open. Mill Hill has the best view in the county and, for now, a county to view.")],
            "mill_hill": [
                mabel("I saw it go from here. The whole top of the hill sat down. And there's a light at the bottom of it."),
                ai("That is Floor 31. I leave a lamp on."),
                nell("I've put a ladder down it, by the east lane. If that's where the river's going, that's where we'll find out how.")],
            "floor_31": [
                mabel("Duchess! Look at the state of you! Who's been polishing your hooves?"),
                nell("That brass plate she was stood on. Pumping Station Number One. It's up the west lane, and it's been shut since I was a girl. Or so it says on the door.")],
            "pumping_station": [
                nell("Hear that? That's a river. That's a river going the right way! It's over the stones already!"),
                mabel("It'll want to be a good deal wetter than that before I say thank you."),
                ai("The Dungeon has stopped growing. I checked twice. It is very quiet in here. There is, however, an announcement coming from the city. They have fitted a horn to the clock tower."),
                say("Chair Calloway", "People of Ashgate. This is the Chair of the Board. For your own safety, the city will be evacuated by Friday. Please leave your keys in the doors, and your doors in the houses.", "executive"),
                ai("It had already drunk enough for one more floor. Chair Calloway has decided what to put on it. It is Ashgate. The Ashgate road is not open yet. You have come as far as there is, for now.")],
        })


def mill_hill():
    """A real hill's worth of ground: stubble at the bottom, the mill halfway, the survey camp above it, the engine on top."""
    m = Map("mill_hill", 148, 142, 4)
    m.box(9, 9, 130, 124)
    for cx, cy, rx, ry in [(9, 9, 22, 20), (139, 9, 20, 22), (9, 133, 16, 12), (139, 133, 18, 14), (9, 80, 5, 14), (139, 84, 6, 16),
                           (44, 134, 14, 5), (110, 134, 12, 5)]:
        m.blob(cx, cy, rx, ry, "#", 0.5, 2)
    # The hilltop, walled, and the drop behind it.
    m.box(46, 5, 56, 38, "#")
    m.ring(56, 18, 36, 21, [("s", 16), ("n", 16)], 2)
    m.box(66, 8, 16, 7)
    m.blob(70, 11, 2.4, 1.6, "~", 0.1)
    m.put(78, 10, "X")
    m.put(74, 25, "B")
    m.step("shaft", 74, 11)
    m.ground(56, 18, 36, 21, "s")
    m.dress("f_haystack", (58, 20), (89, 20), (58, 36), (89, 36))
    # The road winds up it.
    m.road([(74, 128), (72, 116), (54, 108), (42, 96), (52, 84), (76, 80)], 2.0, 3)
    m.road([(76, 80), (100, 78), (108, 66), (96, 56), (76, 52), (74, 42)], 2.0, 3)
    m.road([(72, 116), (96, 112), (118, 116)], 1.2, 2.4)
    m.road([(42, 96), (26, 100), (18, 114)], 1.0, 2.2)
    m.road([(52, 84), (34, 72), (28, 56)], 1.2, 2.4)
    m.road([(108, 66), (124, 58), (128, 44)], 1.0, 2.2)
    # Banks: the steps of the hill. Walk round them, or through the gaps where the road goes.
    m.hedge([(16, 88), (36, 88)], [(26, 88)])
    m.hedge([(60, 90), (128, 90)], [(82, 90), (112, 90)])
    m.hedge([(38, 62), (90, 62)], [(48, 62), (72, 62)])
    m.hedge([(114, 76), (130, 76)], [(122, 76)])
    # The windmill and its yard.
    m.clear(54, 68, 18, 12)
    m.box(60, 70, 3, 3, "#")
    m.g[71][61] = "o"
    for y in range(70, 73):
        for x in range(60, 63):
            m.hold.add((x, y))
    m.ground(54, 68, 18, 12, "y")
    m.dress("k_sacks", (57, 70), (58, 73), (66, 70))
    m.dress("f_cart", (69, 72))
    m.put(64, 75, "n")
    m.step("brake", 60, 75)
    # Pell's cottage, under the mill.
    m.hut(24, 48, 7, 5, ("e", 1))
    m.step("lever", 26, 50)
    m.dress("s_bed", 24, 52)
    m.dress("m_table", 28, 48)
    m.ground(34, 48, 8, 8, "k")
    m.dress("f_cabbages", (35, 49), (37, 49), (39, 49), (35, 53), (37, 53), (39, 53))
    # Sail pins, where the wind and the surveyors left them.
    m.step("pin", 116, 112)
    m.dress("f_cart", (119, 110))
    m.dress("f_haystack", (112, 108), (121, 118), (108, 118), (100, 122))
    m.ground(92, 104, 40, 24, "s")
    m.step("pin2", 20, 112)
    m.dress("f_trough", (23, 110), (17, 109))
    m.ground(14, 104, 22, 18, "P")
    # The Board's survey camp, by the last bend.
    m.clear(112, 40, 22, 18)
    m.ground(114, 42, 18, 14, "y")
    m.dress("t_tent", (115, 43), (120, 42), (125, 43), (130, 46))
    m.dress("t_fire", 122, 48)
    m.dress("f_theodolite", (116, 53), (130, 53))
    m.dress("k_barrel", (127, 50), (128, 49))
    m.step("orders", 124, 52)
    m.step("clutch", 118, 48)
    m.dress("f_stake", (74, 96), (90, 86), (104, 70), (86, 50), (66, 48), (110, 96), (46, 78), (34, 82))
    m.dress("f_theodolite", (96, 84), (50, 100))
    m.dress("f_sign", (78, 124), (80, 44))
    m.clear(70, 122, 9, 9)
    m.put(74, 127, "S")
    for a in [(40, 116, 16, 8), (100, 100, 14, 6), (30, 38, 12, 8), (118, 26, 10, 7), (86, 70, 12, 6)]:
        m.patch(*a, "m")
    m.ground(84, 94, 24, 8, "c")
    m.scatter("^", 0.1, None, 7, where=lambda x, y: m.cover[y][x] in " m")
    for a in [(56, 116, 5, 3), (90, 74, 5, 3), (24, 78, 4, 3), (110, 86, 4, 3)]:
        m.grass(*a)
    m.scatter("c", 0.003, None, 9)
    m.chest((14, 122), (130, 126), (130, 28), (20, 32), (128, 84))
    m.spread((84, 98, 48, 32), 5, ["eee", "kkk", "ge", "eek", "gg"], 10)
    m.spread((14, 94, 50, 36), 5, ["gg", "kkk", "eeg", "ggs", "ee"], 10)
    m.spread((60, 91, 70, 8), 3, ["vee", "eek", "gge"], 10)
    m.spread((60, 76, 70, 13), 4, ["eee", "vgg", "kke", "ge"], 10)
    m.spread((14, 64, 38, 24), 4, ["ggs", "ee", "kkk", "vgg"], 10)
    m.pack(24, 58, "gg")
    m.spread((72, 63, 28, 12), 2, ["eek", "gsg"], 9)
    m.pack(126, 53, "vee")
    m.pack(114, 57, "vee")
    m.spread((42, 45, 62, 16), 4, ["eee", "vke", "gge", "hee"], 10)
    m.spread((108, 60, 26, 14), 2, ["ee", "kke"], 9)
    m.spread((108, 16, 24, 22), 2, ["vgg", "kkk"], 9)
    m.spread((16, 24, 26, 22), 2, ["gsg", "eeg"], 9)
    m.place("The Bottom Stubble", 90, 102, 44, 28)
    m.place("The Windmill", 52, 66, 22, 15)
    m.place("Pell's Cottage", 20, 44, 24, 16)
    m.place("The Survey Camp", 111, 38, 24, 21)
    m.place("The Hilltop", 56, 18, 36, 21)
    m.place("The Drop", 66, 8, 16, 7)
    m.save(
        display_name="Mill Hill", biome="lowfield", gate_style="mill", depth=6, level_min=10, level_max=12,
        goal="Stop the mill, then stop the Board's Threshing Engine at the top of the hill.",
        next_map="lowfield", unlocks=["floor_31"], hazard_look="bale", landmark="windmill", boss="threshing_engine",
        trees=["ash", "ash_wide", "poplar", "ash"],
        intro=[
            ai("Mill Hill, the highest ground in the parish. The Board's survey camp is on it, because from here you can see everything they intend to own."),
            ai("The parish threshing engine is up there too. The Board borrowed it. It has been cutting boundary stakes and it has developed a taste. The miller is by the windmill. He is not coming down."),
        ],
        npc={"label": "Pell, the miller", "outfit": "miller", "lines": [
            pell("They ran a belt off my mill to drive that engine. So as long as there's wind there's an engine. And there's always wind. It's a hill.")],
            "after": {
                "pin2": [pell("Both pins! Now the brake handle. It's in my cottage, down the bank to the west. I'd fetch it, but the bank's got moles in.")],
                "brake": [pell("Listen to that. Nothing. I'd forgotten nothing. Now get their belt off, up at the camp, before the wind works out what we've done.")],
                "clutch": [pell("Ha! Go on, then! Up the top! Mind the front end! Mind the back end!")]}},
        journal="The Board has a survey camp on Mill Hill and the parish threshing engine at the top of it, driven off Pell's windmill. Help Pell stop the sails, take the Board's belt off, and then deal with the engine.",
        journal_done="The Threshing Engine is scrap, and the hill has opened under it. That is the big circle on the plan: a hole down to Floor 31, where the parish has been going. Bring a rope. Bring a bell.",
        steps=[
            {"id": "pell", "kind": "talk", "stage": "Stop the mill", "label": "Find Pell the miller at the windmill, halfway up", "dialogue": [
                pell("Stop the engine? It's running off my mill! They put a belt on the shaft in March and never asked. While the sails turn, so does that thing."),
                pell("I'd stop the sails if I could. The pins shook out of the brake in the big wind. One went in the stubble at the bottom, east. One's in my ploughed bit, west.")]},
            {"id": "pin", "kind": "find", "requires": ["pell"], "stage": "Stop the mill", "label": "Find a sail pin in the stubble, bottom of the hill, east", "item": "Sail Pin", "icon": "sail_pin", "dialogue": [
                ai("One sail pin, oak, as long as your arm. It has been used as a perch and, briefly, as a crow.")]},
            {"id": "pin2", "kind": "find", "requires": ["pell"], "stage": "Stop the mill", "label": "Find the other sail pin in Pell's ploughed field, west", "item": "Sail Pin", "icon": "sail_pin", "dialogue": [
                ai("The second pin. The moles had stood it upright and were gathered round it. I did not ask.")]},
            {"id": "lever", "kind": "find", "requires": ["pell"], "stage": "Stop the mill", "label": "Fetch the brake handle from Pell's cottage, west of the mill", "item": "Miller's Brake", "icon": "millers_brake", "dialogue": [
                pell("On the table, was it? I looked there. I looked there for a week.")]},
            {"id": "brake", "kind": "use", "requires": ["pin", "pin2", "lever"], "stage": "Stop the mill", "label": "Pin the brake and stop the sails", "look": "lever", "verb": "THROW THE BRAKE", "dialogue": [
                pell("She's stopping! Sixty years and I've never once made her stop on purpose!"),
                ai("The windmill is no longer milling wind. The Engine at the top is now running on what it has already eaten.")]},
            {"id": "orders", "kind": "read", "stage": "The Board's belt", "label": "Read the orders at the survey camp, near the top of the hill",
                "prop": {"kind": "memo", "title": "SURVEY PARTY, MILL HILL: STANDING ORDERS", "text": "1. Keep the Engine fed. If it runs out of stakes, step back. 2. The hill must be OPEN by the 30th. Pumping Station confirms water is ready. 3. If the miller asks, it is a survey. 4. Do not name the Engine. Somebody has named the Engine. Please stop feeding it hats."},
                "dialogue": [ai("'Pumping Station confirms water is ready.' So there is a tap. I had been picturing rain.")]},
            {"id": "clutch", "kind": "use", "requires": ["orders"], "stage": "The Board's belt", "label": "Throw the clutch to take the Board's belt off the Engine", "look": "lever", "verb": "THROW THE CLUTCH", "dialogue": [
                ai("Belt disengaged. The Threshing Engine is now running on eleven miles of stakes, a gate and a surveyor's hat. The way to the hilltop is open.")]},
            {"id": "engine", "kind": "boss", "stage": "The Threshing Engine", "label": "Break the Threshing Engine on the hilltop", "dialogue": [
                pell("You've done it! You've... is the hill meant to be doing that?"),
                ai("The hill is opening. This was on the plan for the 30th. You are ahead of schedule. The Board will be so pleased.")]},
            {"id": "shaft", "kind": "read", "stage": "What's under the hill", "label": "Look over the edge, behind where the Engine stood",
                "prop": {"kind": "report", "title": "PLATE RIVETED TO THE ROCK, TEN FEET DOWN", "text": "FLOOR 31. FEATURE: RUSTIC. Eleven acres, two barns, one pond, one cow. All fixtures to be left as found. Water by arrangement with P.S. No. 1. Mind the drop. PROPERTY OF THE BOARD, INCLUDING THE DROP."},
                "dialogue": [mabel("One cow. ONE COW. She's alive down there! Never mind the river, get my cow!"),
                    ai("That is my handwriting on the first line. It is not my handwriting on the last.")]},
        ])


def floor_31():
    """The parish, underground: Mabel's fields between filing drawers, in the dark, with one cow."""
    m = Map("floor_31", 146, 128, 3)
    m.box(9, 9, 128, 110)
    for cx, cy, rx, ry in [(9, 9, 16, 12), (137, 9, 14, 14), (9, 119, 16, 14), (137, 119, 16, 12), (9, 60, 5, 14), (137, 62, 5, 16)]:
        m.blob(cx, cy, rx, ry, "#", 0.35, 2)
    # Filing drawers: long straight banks of them, where the hedges would be.
    for x, y, w, h in [(44, 24, 3, 28), (44, 66, 3, 22), (96, 30, 3, 26), (96, 72, 3, 24), (60, 44, 22, 3), (62, 84, 20, 3), (14, 50, 18, 3), (112, 58, 18, 3)]:
        m.box(x, y, w, h, "#")
    m.pond(28, 34, 8, 5)
    m.blob(120, 88, 6, 4, "~", 0.4)
    m.road([(72, 114), (72, 100), (56, 92), (54, 74), (70, 64)], 1.8, 3)
    m.road([(70, 64), (90, 64), (104, 50), (108, 34)], 1.6, 3)
    m.road([(70, 64), (54, 58), (36, 60), (22, 72)], 1.3, 2.6)
    m.road([(72, 100), (92, 104), (118, 102)], 1.3, 2.6)
    m.road([(70, 64), (70, 34), (72, 20)], 1.6, 3)
    # Barn 7, put down more or less the right way up.
    m.hut(16, 72, 14, 9, ("e", 3), wide=3)
    m.ground(16, 72, 14, 9, "h")
    m.put(20, 76, "n")
    m.dress("f_trough", (18, 73), (22, 73), (26, 73))
    m.dress("f_haystack", (17, 79), (20, 79), (28, 73))
    m.dress("f_cart", (36, 72))
    # The other barn: the moles' office, with the lamp oil in it.
    m.hut(114, 98, 10, 7, ("w", 2), wide=3)
    m.step("oil", 121, 101)
    m.dress("a_cabinet", (115, 98), (117, 98), (119, 98), (121, 98))
    m.put(118, 102, "d")
    m.dress("k_barrel", (123, 104), (122, 104))
    # Fields.
    m.ground(100, 72, 34, 12, "P")
    m.ground(52, 98, 14, 14, "s")
    m.dress("f_haystack", (54, 100), (60, 106), (64, 99))
    m.ground(50, 28, 15, 14, "k")
    m.dress("f_cabbages", *[(x, y) for x in (52, 55, 58, 61) for y in (30, 34, 38)])
    m.step("bell", 60, 36)
    m.ground(102, 14, 30, 14, "c")
    m.ground(16, 86, 24, 16, "p")
    m.fence(15, 85, 40, 85, [32])
    m.fence(49, 27, 65, 27, [56])
    m.fence(101, 29, 132, 29, [108, 122])
    m.dress("f_sign", (76, 110), (36, 78), (74, 60))
    m.dress("f_well", (84, 72))
    # The moles' camp at the crossroads, and the light over it.
    m.dress("t_tent", (82, 58), (86, 58))
    m.dress("t_fire", 80, 68)
    m.dress("t_bed", (90, 58))
    m.step("lamps", 66, 70)
    m.step("lamps#1", 64, 58)
    m.step("lamps#2", 78, 62)
    # The intake: a pipe the size of a church, and its lock.
    m.clear(58, 11, 32, 14)
    m.ground(58, 11, 32, 14, "o")
    m.dress("p_pump", (62, 11), (84, 11))
    m.dress("p_gauges", (66, 11), (80, 11))
    m.step("sun@lamp", 60, 22)
    m.step("sun", 60, 14)
    m.step("sun#1", 88, 14)
    m.step("sun@eye", 88, 21)
    m.step("sun@blocker", 74, 14)
    m.put(73, 12, "X")
    m.step("plate", 28, 77)
    m.clear(68, 108, 9, 9)
    m.put(72, 113, "S")
    m.scatter("^", 0.12, None, 7, where=lambda x, y: m.cover[y][x] in " " and y > 26)
    for a in [(88, 88, 5, 3), (34, 46, 5, 3), (112, 44, 5, 4), (86, 36, 4, 4)]:
        m.grass(*a)
    m.scatter("c", 0.003, None, 9)
    m.chest((14, 110), (130, 112), (130, 34), (14, 20), (104, 92))
    m.spread((76, 88, 60, 28), 5, ["ggs", "kkk", "ggg", "ssg", "gg"], 10)
    m.spread((14, 84, 48, 30), 4, ["ggg", "kkk", "gsg", "ee"], 10)
    m.spread((99, 32, 36, 52), 6, ["ss", "ggg", "eek", "ggs", "kkk", "vgg"], 10)
    m.spread((48, 48, 48, 34), 5, ["ggg", "gsg", "ss", "ggs", "hgg"], 10)
    m.spread((14, 14, 30, 34), 4, ["ss", "ggs", "kkk", "ggg"], 10)
    m.spread((12, 54, 32, 16), 2, ["ggg", "ggs"], 9)
    m.spread((48, 25, 46, 18), 3, ["kkk", "ggg", "vss"], 9)
    m.spread((99, 14, 34, 16), 3, ["ggs", "ee", "sgs"], 9)
    m.place("The Mole Crossroads", 58, 52, 34, 20)
    m.place("The Cabbage Rows", 49, 27, 17, 16)
    m.place("Barn 7", 13, 69, 24, 15)
    m.place("The Duck Pond", 16, 24, 24, 20)
    m.place("The Moles' Office", 110, 95, 18, 14)
    m.place("The Intake", 58, 10, 32, 16)
    m.save(
        display_name="Floor 31, Feature: Rustic", biome="lowfield", gate_style="drawer", depth=7, level_min=11, level_max=12,
        goal="Bring back Mabel's cow, and find out where the river comes in.",
        next_map="lowfield", unlocks=["pumping_station"], hazard_look="bale", darkness=0.45, tile_art="floor_31", trees=["dead", "ash", "dead"],
        intro=[
            ai("Floor 31, Feature: Rustic. This is where I put it. Eleven acres, two barns, a duck pond without the duck. It is dark because nobody packed the sky."),
            ai("I did not take it to be cruel. I was given the water, and the water has to go somewhere, and then so do I. The farm was in between."),
            nell("I've held the ladder. There are lamps down there, I can see the posts. Get some oil in them, find the cow, and then find where that water's coming from."),
        ],
        npc={"label": "Duchess, a cow", "sprite": "f_cow", "lines": [
            say("Duchess", "Moo.", "duchess"), ai("She has been here nine days. She is the only resident who has not filed a complaint.")]},
        journal="The swallowed fields, filed underground. Light the lamps, find Mabel's cow in Barn 7, and then find the intake at the far end, where the River Marrow is being let in.",
        journal_done="Duchess is out, and she was standing on the answer: a brass plate, PUMPING STATION No. 1, PROPERTY OF THE BOARD. The Dungeon isn't drinking the river. It is being fed.",
        steps=[
            {"id": "oil", "kind": "find", "stage": "Let there be lamps", "label": "Find lamp oil in the moles' office, the barn to the east", "item": "Lamp Oil", "icon": "lamp_oil", "dialogue": [
                ai("One can of lamp oil. The moles had it filed under 'soup'.")]},
            {"id": "lamps", "kind": "timed", "requires": ["oil"], "stage": "Let there be lamps", "label": "Light the three lamp posts at the crossroads before the first burns down", "look": "plate", "parts": ["SOUTH POST", "WEST POST", "EAST POST"], "time": 11, "dialogue": [
                ai("The crossroads is lit. The residents have asked who authorised it. I have said 'management'. They have gone quiet.")]},
            {"id": "bell", "kind": "find", "stage": "Mabel's cow", "label": "Find Duchess's bell in the cabbage rows, north", "item": "Duchess's Cowbell", "icon": "cowbell", "dialogue": [
                ai("One cowbell, brass, engraved DUCHESS. The moles were using it to call meetings.")]},
            {"id": "duchess", "kind": "talk", "requires": ["bell"], "stage": "Mabel's cow", "label": "Take the bell to Duchess in Barn 7, west", "dialogue": [
                say("Duchess", "Moo.", "duchess"),
                ai("She recognises it. She is going home, by the way she came, which is more than most people manage here.")]},
            {"id": "plate", "kind": "read", "requires": ["duchess"], "stage": "Mabel's cow", "label": "Read the brass plate Duchess was standing on",
                "prop": {"kind": "deed", "title": "BRASS PLATE IN THE FLOOR OF BARN 7", "text": "PUMPING STATION No. 1. RIVER MARROW TO FLOORS 28-32. Reversed by order of the Chair, 1st March. Head Keeper: A. Penstock. In the event of flooding, congratulations. PROPERTY OF THE BOARD."},
                "dialogue": [nell("Reversed? You can't reverse a river! You'd need every pump in the... oh. Oh, he hasn't."),
                    ai("She has been standing on the evidence for nine days. Good girl.")]},
            {"id": "sun", "kind": "beam", "stage": "The intake", "label": "Shove the hay out of the light and turn the mirrors onto the intake's sun lock, far north", "look": "mirror", "parts": ["mirror", "mirror"], "blocker": {"name": "haystack", "look": "f_haystack"}, "target": "SUN LOCK", "dialogue": [
                ai("The intake was fitted with a sun lock, on the sound reasoning that there is no sun down here. Somebody has now brought some. It is open. I am keeping the lamp.")]},
        ])


def pumping_station():
    """The end of Act 2: a waterworks with a river running through the middle of it, the wrong way."""
    m = Map("pumping_station", 130, 118, 2)
    room = m.box
    # Bottom to top: the yard door, the turbine hall, the river, the pump gallery, the keeper's office, the great pump.
    room(48, 96, 34, 16)
    room(6, 90, 34, 22)
    room(90, 90, 34, 22)
    room(40, 100, 8, 3)
    room(82, 100, 8, 3)
    room(63, 88, 4, 8)
    room(6, 66, 118, 22)
    room(20, 88, 3, 2)
    room(106, 88, 3, 2)
    m.box(6, 73, 118, 7, "~")
    for x in (20, 63, 106):
        m.box(x, 73, 4, 7, "=")
    # Three mill races run up from the river between the galleries.
    room(6, 40, 34, 22)
    room(46, 40, 38, 22)
    room(90, 40, 34, 22)
    for x in (22, 64, 106):
        room(x - 1, 62, 4, 4)
    for x in (12, 53, 114):
        m.box(x, 42, 3, 20, "~")
        m.box(x, 51, 3, 3, "=")
    room(40, 48, 6, 3)
    room(84, 48, 6, 3)
    # The great pump: Penstock's hall, and the way out behind it.
    m.ring(46, 11, 38, 22, [("s", 17), ("n", 17)], 2)
    room(63, 33, 3, 7)
    room(56, 4, 18, 5)
    room(6, 12, 32, 22)
    room(92, 12, 32, 22)
    room(20, 34, 3, 6)
    room(106, 34, 3, 6)
    m.put(65, 108, "S")
    m.put(71, 5, "X")
    m.put(65, 17, "B")
    m.put(58, 103, "n")
    m.dress("p_pump", (48, 13), (48, 20), (48, 27), (81, 13), (81, 20), (81, 27))
    m.dress("p_gauges", (54, 11), (58, 11), (72, 11), (76, 11))
    m.step("pumps", 60, 5)
    m.step("contract", 66, 6)
    # Entrance, stores and boiler house.
    m.dress("p_locker", *[(x, 96) for x in (49, 51, 53, 74, 76, 78, 80)])
    m.dress("w_barrel", (48, 110), (80, 110), (81, 109))
    m.dress("w_pipe", *[(x, 90) for x in range(8, 40, 4) if x != 20])
    m.dress("l_turbine", *[(x, y) for x in (10, 18, 26, 34) for y in (96, 104)])
    m.step("grease", 36, 109)
    m.dress("p_locker", *[(x, 90) for x in range(92, 124, 4) if x != 108])
    m.dress("a_papers", (96, 98), (110, 104), (118, 96))
    m.dress("l_console", (94, 108), (100, 108))
    m.dress("t_bed", (120, 108), (116, 108))
    # The turbine hall along the river.
    m.dress("l_turbine", *[(x, y) for x in (12, 32, 44, 52, 76, 86, 96, 116) for y in (69, 83)])
    m.dress("p_gauges", *[(x, 66) for x in (10, 30, 40, 50, 78, 88, 98, 118)])
    # The three galleries: a wheel at the head of each race.
    m.step("sluices", 58, 45)
    m.step("sluices#1", 17, 45)
    m.step("sluices#2", 110, 45)
    m.dress("p_pump", (30, 42), (30, 50), (30, 58), (76, 42), (76, 56), (96, 42), (96, 50), (96, 58))
    m.dress("w_pipe", *[(x, 40) for x in (8, 26, 34, 48, 70, 80, 92, 102, 120)])
    # The records room and the workshop, either side of the hall.
    m.dress("a_cabinet", *[(x, 12) for x in range(8, 36, 2)])
    m.dress("m_bookcase", *[(x, 20) for x in range(10, 34, 3) if x not in (19, 22)])
    m.step("ledger", 11, 30)
    m.dress("a_papers", (28, 26), (16, 26))
    m.dress("l_bench", *[(x, 12) for x in range(94, 122, 5)])
    m.dress("w_junk", (96, 22), (118, 30), (100, 31))
    m.step("key", 119, 20)
    m.dress("w_barrel", (93, 33), (122, 32), (122, 13))
    m.scatter("c", 0.06, None, 9)
    m.chest((7, 110), (122, 100), (7, 14), (122, 26))
    m.spread((8, 92, 30, 18), 3, ["ggg", "gsg", "ubg"], 9)
    m.spread((92, 92, 30, 18), 3, ["ggs", "rrrr", "vgg"], 9)
    m.spread((8, 66, 112, 7), 4, ["ggg", "sgg", "rrrr", "ugg"], 11)
    m.spread((8, 81, 112, 6), 4, ["gsg", "vgg", "bg", "rrrg"], 11)
    m.spread((16, 47, 24, 15), 2, ["vgg", "gsg"], 8)
    m.spread((57, 48, 26, 14), 2, ["ubg", "ggs"], 8)
    m.spread((90, 47, 24, 15), 2, ["vsg", "ggg"], 8)
    m.spread((8, 14, 28, 19), 3, ["ggs", "hgg", "rrrr"], 8)
    m.spread((94, 14, 28, 19), 3, ["ubb", "gsg", "vgg"], 8)
    m.place("The Yard Door", 48, 96, 34, 16)
    m.place("The Boiler House", 6, 90, 34, 22)
    m.place("The Night Shift", 90, 90, 34, 22)
    m.place("The Turbine Hall", 6, 66, 118, 22)
    m.place("The Middle Race", 46, 40, 38, 22)
    m.place("The Left Race", 6, 40, 34, 22)
    m.place("The Right Race", 90, 40, 34, 22)
    m.place("The Records Room", 6, 12, 32, 22)
    m.place("The Workshop", 92, 12, 32, 22)
    m.place("The Great Pump", 46, 11, 38, 22)
    m.save(
        display_name="The Pumping Station", biome="sewers", gate_style="sluice", depth=8, level_min=12, level_max=14,
        goal="Shut the sluices, find Head Keeper Penstock, and turn the river back round.",
        next_map="lowfield", boss="mr_penstock", river_flow=V((1, 0)), river_water=True,
        intro=[
            ai("The Pumping Station. Built to keep Ashgate's cellars dry by lifting the River Marrow over them. It was turned round in the spring. It now lifts the river into me."),
            ai("I would like it noted that I did not ask for this. I am a dungeon. Nobody asks whether I would like to be bigger. They just send the water."),
        ],
        npc={"label": "Nell Cray, county drains", "outfit": "drains", "lines": [
            nell("Forty years Penstock's kept this place. Sent the county a card every Christmas. Never once mentioned he'd put the whole river in reverse.")],
            "after": {
                "key": [nell("That's the valve key. The wheels are at the head of each race, over the river. Middle, left, right. Left's the west one.")],
                "sluices": [nell("They're shut! Now he'll have to come out. He'll be at the great pump, top of the station. Watch the spanner.")]}},
        journal="The old Pumping Station. The Board has had it turned round, so the River Marrow runs down into the Dungeon and makes it grow. Free the wheels, shut the three sluices, see the Head Keeper, and turn the pumps back.",
        journal_done="The sluices are shut, the pumps are turned back and Head Keeper Penstock has retired, quite suddenly. The River Marrow is rising in its own bed. The Dungeon has stopped growing. For now. It had already had enough for one more floor.",
        steps=[
            {"id": "nell", "kind": "talk", "stage": "Seized solid", "label": "Ask Nell how to turn the station off", "dialogue": [
                nell("Three sluice wheels, one at the head of each race. But he's let them seize. They'll want grease, and they'll want the valve key."),
                nell("Grease'll be in the boiler house, west of here. The key'll be up in his workshop, top right. He never puts it back. My gran used to say so.")]},
            {"id": "grease", "kind": "find", "requires": ["nell"], "stage": "Seized solid", "label": "Find a tin of grease in the boiler house, west", "item": "Grease Tin", "icon": "grease_tin", "dialogue": [
                ai("One tin of grease. The label recommends it for pumps, hinges and Sundays.")]},
            {"id": "key", "kind": "find", "requires": ["nell"], "stage": "Seized solid", "label": "Find the valve key in the workshop, north-east", "item": "Valve Key", "icon": "valve_key", "dialogue": [
                ai("The valve key. It weighs as much as you do. Penstock wears the other one round his neck.")]},
            {"id": "sluices", "kind": "sequence", "stage": "Shut the sluices", "label": "Shut the three sluice wheels at the heads of the races, in the order of Nell's rhyme", "look": "valve", "verb": "Turn",
                "parts": ["MIDDLE WHEEL", "LEFT WHEEL", "RIGHT WHEEL"], "clue": "Middle to settle her, left to let her down, right to put her back to bed.", "fail": "The pressure throws every wheel open again. Somewhere, a gauge laughs.", "dialogue": [
                    ai("All three sluices shut. The river has stopped arriving. I feel... lighter. I do not care for it. Continue."),
                    say("Head Keeper Penstock", "WHO'S TOUCHED MY WHEELS?", "keeper")]},
            {"id": "ledger", "kind": "read", "stage": "The Head Keeper", "label": "Find out who is paying Penstock, in the records room, north-west",
                "prop": {"kind": "ledger", "title": "KEEPER'S BOOK, A. PENSTOCK", "text": "1st March: turned her round, by order. Felt wrong. 2nd March: paid by the gallon. Felt better. 9th April: bought a boat. 3rd June: river too low for boat. Wrote to Chair Calloway. Chair says there will be 'a great deal of water shortly, in Ashgate'. Asked where in Ashgate. Chair says: 'All of it.'"},
                "dialogue": [nell("All of it? That's a city! That's my sister's house!"),
                    ai("A great deal of water, and a city on top of it. I believe I am being given a present.")]},
            {"id": "penstock", "kind": "boss", "stage": "The Head Keeper", "label": "Relieve Head Keeper Penstock at the great pump, top of the station", "dialogue": [
                say("Head Keeper Penstock", "Forty years... never had... a day off...", "keeper"),
                ai("Head Keeper Penstock has taken some of the leave he was owed. The great pump is unattended.")]},
            {"id": "pumps", "kind": "use", "requires": ["penstock"], "stage": "Turn her back round", "label": "Turn the great pump back round, behind Penstock's hall", "look": "lever", "verb": "REVERSE THE PUMPS", "dialogue": [
                nell("She's turning! She's going the right way! Oh, listen to her!"),
                ai("The River Marrow has left me. I have stopped growing. It is an odd feeling, being finished.")]},
            {"id": "contract", "kind": "read", "stage": "Turn her back round", "label": "Read the Board's contract on the desk behind the pump",
                "prop": {"kind": "deed", "title": "CONTRACT FOR THE SUPPLY OF ONE (1) RIVER", "text": "Between the Board (C. Calloway, Chair) and A. Penstock. To deliver the River Marrow to the Dungeon until it has grown under the whole of ASHGATE. On completion the city becomes a floor, and the Board becomes its landlord. Residents to be given notice. Residents NOT to be given reasons."},
                "dialogue": [ai("So that is what I am for. A cellar, with a city in it."),
                    nell("Then we'd best get back to Lowfield and tell somebody. We'd best tell everybody.")]},
        ])


MAPS = [lowfield, thresh_farm, mill_hill, floor_31, pumping_station]
