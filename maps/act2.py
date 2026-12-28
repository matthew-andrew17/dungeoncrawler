"""Act 2, Follow the Water: Lowfield village and the four places round it."""
from compose import Map, N, ai, say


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
        display_name="Thresh's Farm", biome="lowfield", depth=6, level_min=9, level_max=11,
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
            {"id": "handle", "kind": "find", "requires": ["hob"], "stage": "A day's work", "label": "Find the pump handle in the cowshed, across the yard", "look": "key", "item": "an iron pump handle", "dialogue": [
                ai("One pump handle, iron, lightly chewed. The cowshed is otherwise empty. The cow is downstairs.")]},
            {"id": "pump", "kind": "use", "requires": ["handle"], "stage": "A day's work", "label": "Fit the handle and work the yard pump", "look": "valve", "verb": "WORK THE PUMP", "dialogue": [
                say("Hob", "Nothing. Not a cupful. That well's fed off the river, and it's never been dry. Not in my gran's time.", "cousin"),
                ai("The River Marrow is down four feet and falling. I would know. I can feel it arriving.")]},
            {"id": "ledger", "kind": "find", "requires": ["pump"], "stage": "A day's work", "label": "Fetch Mabel's seed ledger from the big barn", "look": "note", "item": "Mabel's seed ledger", "dialogue": [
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
                "prop": {"kind": "deed", "title": "PLAN OF PROPOSED SUBSIDENCE, PARISH OF LOWFIELD", "text": "Hole 1: top field, 3rd inst. Hole 2: orchard, 11th inst. Hole 3: Barn 7 (vacant, one cow), 19th inst. Hole 4: Mill Hill, on completion of the works. NOTE: stakes to be placed the day before. Dungeon follows the water. Water follows the stakes. Kindly do not discuss with the farmer."},
                "dialogue": [mabel("'One cow.' She had a name. She had a ribbon from the county show."),
                    ai("The holes run in a line to Mill Hill. So somebody has been telling me where to grow, and I have been doing it. I was not copied in.")]},
            {"id": "soft", "kind": "push", "stage": "The road to Mill Hill", "label": "Shove two haystacks onto the soft ground so the hill lane holds", "look": "f_haystack", "parts": ["haystack", "other haystack"], "dialogue": [
                mabel("That'll hold. My father did that to a bog once. Lost the bog."),
                ai("Structural straw. I have approved it. I approve most things that annoy the Board.")]},
        ])


MAPS = [thresh_farm]
