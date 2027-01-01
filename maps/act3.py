"""Act 3, Last Lamps: Ashgate's Old Quarter and the four places round it, in the week the Board empties the city."""
import math

from compose import Map, V, ai, say

ROOFS = ["chimney", "dormer", "chimney_tall", "chimney", "roof_tank"]


def wren(t):
    return say("Wren Cray", t, "lamplighter")


def nell(t):
    return say("Nell Cray", t, "drains")


def abara(t):
    return say("Mrs Abara", t, "baker")


def pip(t):
    return say("Pip", t, "pip")


def tomas(t):
    return say("Tomas", t, "docker")


def quill(t):
    return say("Jessamy Quill", t, "bargewoman")


def tully(t):
    return say("Constable Tully", t, "constable")


def osric(t):
    return say("Osric Pym", t, "registrar")


def gus(t):
    return say("Gus", t, "lift_attendant")


def chair(t):
    return say("Chair Calloway", t, "executive")


def terraces(m, *blocks):
    """Blocks of houses, x, y, w, h: brick fronts under slate, with a pavement all the way round."""
    for x, y, w, h in blocks:
        m.ground(x - 2, y - 2, w + 4, h + 4, "f")
        for j in range(y, y + h):
            for i in range(x, x + w):
                if (i, j) not in m.keep:
                    m.g[j][i] = "#"
                    m.hold.add((i, j))


def moor(m, after, *cells):
    """Narrowboats that cast off west when the step `after` is done, and are gone before the next bridge or wall."""
    for x, y in cells:
        run = 0
        while run < 11 and m.g[y][x - run - 1] == "~":
            run += 1
        assert m.g[y][x] == "~" and run >= 2, (x, y, run)
        m.boats.append({"cell": V((x, y)), "after": after, "run": run})


def setts(m):
    """The streets people take are cobbled brown between the pavements: the way on can be read off the ground."""
    for r in list(m.roads):
        pts = [tuple(p) for p in r["points"]]
        for x, y in m.line(pts, r["width"] + 0.6):
            if m.inside(x, y) and m.cover[y][x] == " ":
                m.cover[y][x] = "o"


def gardens(m, n, w=9, h=8):
    """Up to `n` railed squares with limes and a bench, where the streets leave room for one: the biggest gaps first."""
    made = []

    def free(x, y):
        return m.at(x, y) == "." and (x, y) not in m.keep

    for y in range(10, m.h - h - 6, 2):
        for x in range(10, m.w - w - 6, 2):
            if len(made) == n:
                return
            if any(abs(x - a) < 26 and abs(y - b) < 22 for a, b in made):
                continue
            if not all(free(i, j) for j in range(y - 2, y + h + 2) for i in range(x - 2, x + w + 2)):
                continue
            made.append((x, y))
            m.ground(x, y, w, h, "m")
            for i in range(x, x + w):
                if abs(i - x - w // 2) > 1:
                    m.dress("v_rail_x", (i, y), (i, y + h - 1))
            for j in range(y + 1, y + h - 1):
                if abs(j - y - h // 2) > 1:
                    m.dress("v_rail_y", (x, j), (x + w - 1, j))
            for i in (x + 2, x + w - 3):
                for j in (y + 2, y + h - 3):
                    m.put(i, j, "&")
            m.dress("g_bench", (x + w // 2, y + h // 2))


def lamp_row(m, *cells):
    """Lamps where a lamplighter would want them: the corners of a square, either end of a bridge, a row along a quay."""
    for x, y in cells:
        if m.at(x, y) == ".":
            m.dress("v_lamp", x, y)


def dark_lamps(m, after, *cells):
    """Lamps the Board put out: they come on one after another when the step `after` is done (LampRow)."""
    for x, y in cells:
        m.dress("v_lamp_off", x, y)
        m.lamps.append({"cell": V((x, y)), "after": after})


def street_lamps(m, every=11, apart=6, own=(0, 0, 0, 0)):
    """Pairs of lamps down each street, one on either kerb, about `every` cells apart.

    Call it last, after the squares and quays have theirs (`lamp_row`). A pair moves up to two cells along to find room,
    and there is none within `apart` cells of another lamp. A lamp stands alone only where the other kerb is a wall,
    or is in `own` (x, y, w, h): ground that has its lamps already."""
    lit = [(x, y) for y in range(m.h) for x in range(m.w) if m.is_lamp(x, y)]

    def kerb(px, py, nx, ny):
        """The first cell off the setts, "wall" if there is none, "full" if something is in the way."""
        for step in range(4, 14):
            x, y = round(px + nx * step / 2), round(py + ny * step / 2)
            if not m.inside(x, y) or m.at(x, y) in "#~= " or (0 <= x - own[0] < own[2] and 0 <= y - own[1] < own[3]):
                return "wall"
            if m.cover[y][x] != "o":
                free = m.at(x, y) == "." and (x, y) not in m.bare and (x, y) not in m.gate_front and all(math.dist((x, y), c) >= apart for c in lit)
                return (x, y) if free else "full"
        return "wall"

    for r in m.roads:
        pts = [tuple(p) for p in r["points"]]
        length = sum(math.dist(a, b) for a, b in zip(pts, pts[1:]))
        n = max(1, round((length - 4) / every))
        for k in range(n + 1):
            for shift in (0, 1, -1, 2, -2):
                left = min(max(2 + (length - 4) * k / n + shift, 0.5), length - 0.5)
                for a, b in zip(pts, pts[1:]):
                    d = math.dist(a, b)
                    if left <= d:
                        break
                    left -= d
                ux, uy = (b[0] - a[0]) / d, (b[1] - a[1]) / d
                px, py = a[0] + ux * left, a[1] + uy * left
                if m.cover[round(py)][round(px)] != "o":
                    continue                                          # across a paved square, which has its own
                pair = [kerb(px, py, -uy, ux), kerb(px, py, uy, -ux)]
                if "full" in pair or pair == ["wall", "wall"]:
                    continue
                for at in pair:
                    if at != "wall":
                        m.dress("v_lamp", *at)
                        lit.append(at)
                break


def ashgate():
    """The Old Quarter: one square with its lamps lit, a bakery that's still open, and a street to every gate."""
    m = Map("ashgate", 108, 96, 3)
    m.box(9, 9, 90, 78)
    m.box(74, 30, 30, 60, "#")
    m.box(4, 78, 100, 14, "#")
    m.box(92, 4, 12, 30, "#")
    m.road([(11, 68), (30, 66), (46, 54)], 2.0, 3)
    m.road([(44, 44), (32, 30), (24, 12)], 1.8, 3)
    m.road([(54, 40), (54, 26), (54, 12)], 1.8, 3)
    m.road([(62, 46), (74, 28), (84, 12)], 1.8, 3)
    m.road([(42, 48), (26, 42), (11, 38)], 1.8, 3)
    m.clear(41, 39, 26, 20)
    terraces(m, (12, 14, 6, 14), (32, 13, 15, 10), (61, 13, 14, 8), (12, 46, 16, 12), (38, 65, 28, 8), (39, 27, 8, 7), (62, 26, 4, 8))
    m.ground(41, 39, 26, 20, "f")
    m.ground(47, 44, 13, 10, "o")
    # The bakery: the last oven in the Quarter.
    m.hut(24, 72, 10, 5, ("n", 4))
    m.dress("k_range", (25, 72), (32, 72))
    m.dress("k_block", (30, 75))
    m.dress("k_sacks", (25, 76), (33, 76))
    m.dress("v_fountain", 54, 48)
    m.box(49, 42, 3, 3, "#")                                     # the town clock
    m.hold |= {(x, y) for x in range(49, 52) for y in range(42, 45)}
    m.g[43][50] = "o"
    lamp_row(m, (46, 43), (60, 43), (46, 54), (60, 54), (42, 40), (65, 40), (42, 57), (65, 57))   # round the setts, and the corners
    m.dress("v_stall_red", (60, 57))
    m.dress("v_postbox", (47, 40))
    m.dress("v_notice", (53, 40), (30, 50), (57, 23))
    m.dress("v_trunks", (62, 53), (64, 52), (41, 58), (70, 70))
    m.dress("v_handcart", (42, 54), (72, 66))
    m.dress("v_barricade", (70, 60), (70, 62), (70, 64))
    m.dress("g_bench", (50, 55), (58, 43))
    m.put(59, 51, "*")
    m.put(66, 48, "$")
    m.dress("v_crates", (66, 46), (66, 50))
    for x, y, side in [(24, 9, "n"), (54, 9, "n"), (84, 9, "n"), (9, 38, "w"), (9, 68, "w")]:
        m.gateway(x, y, "G", side)
    m.clear(14, 65, 7, 6)
    m.put(17, 67, "S")
    m.put(48, 48, "n")
    m.put(32, 68, "f")
    m.put(61, 54, "f")
    m.put(63, 54, "f")
    m.put(40, 47, "f")
    m.put(42, 48, "f")
    m.put(50, 47, "f")
    m.put(56, 57, "f")
    setts(m)
    gardens(m, 3, 7, 7)
    street_lamps(m)
    m.place("Lamp Square", 41, 39, 26, 20)
    m.place("Baker's Row", 22, 60, 30, 18)
    m.save(
        display_name="Ashgate, the Old Quarter", biome="ashgate", city=True, gate_style="city", landmark="clock_tower", depth=8, level_min=13, level_max=13,
        goal="Talk to Wren Cray in Lamp Square, then help people off by water: the first gate, up Lock Street.",
        gates=["canal_quays", "market_ward", "hall_of_records", "boards_tower", "lowfield"], trees=ROOFS, orchard=["lime"], darkness=0.42,
        intro=[
            wren("Mind the kerb there. I've only got as far as this square tonight. There used to be nine of us to light Ashgate, and the other eight were put on wagons yesterday."),
            wren("The Board want us all gone by Friday, and they've shut every road but theirs. I'd go tomorrow, only there's people still finding their way home in the dark, and somebody has to light it."),
            wren("Did you say Lowfield? Then you'll have met my sister. ...No, don't tell me what she said. Is she well? That's good. That's all right, then."),
        ],
        npc={"label": "Wren Cray, lamplighter", "outfit": "lamplighter", "giver": "wren", "lines": [
            wren("I always leave one lit after everyone's gone in. My gran used to say that you never know who's last, so you leave it on for them anyway.")]},
        folk=[
            {"label": "Mrs Abara, baker", "outfit": "baker", "giver": "abara", "lines": [
                abara("I baked for four hundred this morning, because I always do. Nineteen came. So you'll take two, and you'll take one for whoever you meet.")]},
            {"label": "Pip", "outfit": "pip", "until": "cleared:market_ward", "lines": [
                pip("Dad's gone to get us a place on a wagon. He said to wait right here and not to move, so I haven't. That was on Tuesday.")]},
            {"label": "Tomas, Pip's dad", "outfit": "docker", "needs": "cleared:market_ward", "lines": [
                tomas("She was sat exactly where I'd left her. Three days! And she told me off for being late.")]},
            {"label": "Pip", "outfit": "pip", "needs": "cleared:market_ward", "lines": [
                pip("I kept Dad's bun for him the whole time. It went hard, but he ate it anyway. He says it's the best one he's ever had.")]},
            {"label": "Nell Cray, county drains", "outfit": "drains", "needs": "cleared:canal_quays", "until": "cleared:boards_tower", "lines": [
                nell("I came up on the first barge. That's her over there, doing the lamps. I'd know how she trims a wick anywhere. I'll go and say hello in a minute.")]},
            {"label": "Nell Cray", "outfit": "drains", "needs": "cleared:boards_tower", "lines": [
                nell("She's showing me how to do the far side of the square. I've dropped two mantles, and she's only sighed once.")]},
            {"label": "A lamp nobody has put out", "sprite": "v_lamp", "needs": "cleared:boards_tower", "lines": [
                wren("That one's for the Dungeon. Nell said it asked you to leave a light on once. Well, it's part of the Quarter now, isn't it?")]},
        ],
        journal="Ashgate, the city downstream, in the dark. The Board is emptying it by Friday so that it can become a floor. Wren Cray, the last lamplighter, won't leave while there's anyone still out. Four streets lead off Lamp Square and they open in turn: the Canal Quays, the Market Ward, the Hall of Records and the Boards' Tower. The road back to Lowfield is west.",
        outros={
            "canal_quays": [
                wren("I can see them from here, going under the bridge! That's sixty boats. I haven't seen a light on that water since the summer."),
                quill("Three hundred and twelve aboard, and I counted them twice. But there's forty thousand in this city, love. So where's everybody else?"),
                wren("They went from the Market Ward, on the wagons. That gate's open now. There's a young constable down there who's been trying to tell people something.")],
            "market_ward": [
                pip("Dad! You said an hour! You said it would be an hour!"),
                tomas("I know I did. I know. I'm here now. Let me look at you. Have you been here all this time?"),
                tully("Everyone from the Exchange is going down to the quays. And it's true what it says on that plinth. If there's a way to stop this, it'll be in the Hall of Records.")],
            "hall_of_records": [
                wren("He read out what? 'Nell and Wren Cray, same address'? She's been gone nine years. She never told them she'd moved?"),
                nell("I thought you'd let my room. I didn't like to ask."),
                wren("I've dusted it every Sunday, you daft thing. ...Go on. You two go and see about that charter. We'll be here.")],
            "boards_tower": [
                wren("The horns have stopped. Listen to that! You can hear people coming up the street."),
                ai("I should like to tell you something, and I can now, because it's you who's holding me. If that paper burns, I stop. It would be every floor, all at once, and I wouldn't grow again."),
                ai("I tried to ask you before, but I wasn't allowed to. You could also keep it, and I'd be yours, and I'd try very hard. I don't trust how hard I try. I took a whole farm once, trying."),
                nell("You don't have to say tonight. Nobody should have to decide a thing like that on an empty stomach."),
                wren("There's still some folk out on the quay road. Come and hold the ladder for me. We'll get them in first, and then we'll talk about it.")],
        })


def canal_quays():
    """A canal the width of a street, wharves on one bank and lamps on the other, and sixty boats sat on the mud."""
    m = Map("canal_quays", 150, 134, 5)
    m.box(9, 9, 132, 116)
    m.box(1, 60, 148, 8, "~")
    for x in (30, 72, 120):
        m.box(x, 60, 4, 8, "=")
    m.box(100, 48, 28, 12, "~")                                   # the Basin, below the lock
    m.box(112, 48, 4, 12, "=")
    m.ground(6, 55, 138, 18, "f")
    m.ground(97, 45, 34, 5, "f")
    m.road([(20, 116), (22, 100), (38, 94), (40, 78), (54, 74)], 1.6, 3)
    m.road([(54, 74), (86, 74), (104, 84), (108, 104), (126, 110)], 1.6, 3)
    m.road([(104, 84), (122, 74), (122, 60)], 1.6, 3)
    m.road([(122, 58), (134, 52), (132, 40), (114, 36), (113, 28)], 1.6, 3)
    m.road([(114, 36), (96, 34), (84, 22)], 1.6, 3)
    m.road([(84, 22), (82, 42), (76, 54), (52, 54), (32, 54)], 1.6, 3)
    m.road([(32, 54), (30, 40), (22, 28), (18, 12)], 1.6, 3)
    m.road([(54, 74), (73, 71), (74, 56)], 1.2, 2.4)
    m.road([(40, 78), (32, 70), (32, 56)], 1.2, 2.4)
    # South bank, west: Cable Street.
    terraces(m, (28, 104, 18, 12), (10, 80, 18, 12), (50, 84, 20, 14), (54, 108, 18, 12))
    # South bank, east: Coal Wharf.
    terraces(m, (86, 84, 12, 10), (120, 86, 16, 10), (84, 104, 14, 14))
    # North bank: warehouses, the lock yard, the tunnel-keeper's.
    terraces(m, (118, 14, 18, 10), (98, 14, 9, 12), (56, 14, 16, 14), (60, 36, 12, 10), (90, 42, 5, 6), (40, 36, 8, 8), (36, 12, 8, 14))
    # The lamp store.
    m.hut(80, 13, 9, 5, ("s", 3))
    m.dress("v_crates", (80, 13), (88, 13))
    m.dress("a_cabinet", (84, 13), (86, 13))
    m.step("mantles", 82, 15)
    # The relocation officers' hut on the wharf.
    m.hut(122, 112, 10, 6, ("w", 2))
    m.dress("v_desk", (128, 113))
    m.dress("v_trunks", (123, 117), (131, 117), (131, 112))
    m.step("handle", 129, 115)
    moor(m, "lamp1", (95, 62), (106, 65), (118, 62), (104, 51), (122, 52))
    moor(m, "lamp2", (62, 65), (68, 61), (86, 65), (140, 65))
    moor(m, "lamp3", (44, 62), (52, 65), (57, 61), (131, 62))
    moor(m, "boom", (13, 62), (22, 65), (27, 61))
    m.dress("v_bollard", *[(x, 69) for x in (14, 24, 44, 58, 66, 86, 96, 108, 132)])
    m.dress("v_crane", (92, 71), (112, 71), (134, 72), (62, 57))
    m.dress("v_crates", (90, 73), (110, 74), (132, 76), (102, 100), (114, 98), (116, 100), (82, 80), (134, 82), (100, 118), (112, 118), (60, 56))
    m.dress("v_handcart", (112, 90), (48, 79), (90, 98), (66, 32))
    m.dress("v_trunks", (50, 76), (57, 77), (59, 76), (47, 104), (34, 98), (14, 76), (28, 34), (74, 30))
    m.dress("v_barricade", (74, 98), (74, 101), (74, 104), (136, 28), (136, 31))
    m.dress("v_notice", (24, 110), (47, 90), (80, 90), (90, 30), (26, 46))
    m.dress("v_postbox", (47, 94))
    # Quest: the lock, three lamps along the north quay, the boom and the way under the hill.
    m.put(56, 72, "n")
    m.step("paddles", 113, 26)
    m.step("lamp1", 87, 58)
    m.step("lamp2", 59, 58)
    m.step("lamp3", 29, 58)
    # Both quays: a pair at each end of every bridge, and even gaps between them. The three to light are in the row.
    dark_lamps(m, "lamp1", (76, 58), (71, 58), (97, 58))
    dark_lamps(m, "lamp2", (46, 58))
    dark_lamps(m, "lamp3", (34, 58), (17, 58))
    lamp_row(m, (136, 58))
    lamp_row(m, *[(x, 70) for x in (17, 29, 34, 46, 59, 71, 76, 87, 97, 108, 119, 124, 136)])
    lamp_row(m, *[(x, 46) for x in (98, 111, 116, 129)])
    m.clear(14, 36, 12, 12)
    m.ground(14, 36, 12, 12, "o")
    m.step("boom", 17, 39)
    m.step("boom#1", 22, 45)
    m.step("boom@0", 21, 38)
    m.step("boom@1", 18, 44)
    m.step("manifest", 24, 20)
    m.dress("v_ledgers", (26, 20))
    m.clear(16, 111, 9, 9)
    m.put(20, 116, "S")
    m.gateway(20, 9)
    setts(m)
    gardens(m, 6)
    m.trim("n", "handle", "paddles", "mantles", "lamp1", "lamp2", "lamp3", "boom", "manifest", reach=23)
    m.region("cable", "Cable Street", (40, 99), "The families left on this side are packed, and have been since Tuesday.", ROOFS)
    m.region("wharf", "Coal Wharf", (106, 94), "The Board's officers use the wharf now, because it was dry when they came.", ROOFS)
    m.region("lock", "The Lock Yard", (130, 34), "One gate here holds back all the water the canal has got.", ROOFS)
    m.region("row", "Lamp Row", (80, 30), "Boats used to steer by these lamps, when there were boats.", ROOFS)
    m.region("tunnel", "The Tunnel Mouth", (24, 30), "The canal goes under the hill from here and comes out in the country.", ROOFS)
    m.border("cable", "wharf", [(77, 64), (77, 134)], "Through the wharf gates", "hedge")
    m.border("row", "lock", [(98, 0), (98, 64)], "Through the lock-keeper's gate", "hedge")
    m.border("tunnel", "row", [(50, 0), (50, 64)], "Past the tunnel-keeper's wall", "hedge")
    m.border("cable", "tunnel", [(0, 64), (50, 64)], "Over the canal", "none", sign=False)
    m.border("cable", "row", [(50, 64), (77, 64)], "Over the canal", "none", sign=False)
    m.border("wharf", "row", [(77, 64), (98, 64)], "Over the canal", "none", sign=False)
    m.border("wharf", "lock", [(98, 64), (150, 64)], "Over the canal", "none", sign=False)
    street_lamps(m, own=(0, 55, 150, 18))
    m.scatter("c", 0.003, None, 8)
    m.scatter("v_trunks", 0.0012, None, 12)
    m.chest((12, 100), (70, 102), (134, 100), (136, 18), (74, 14), (12, 24))
    m.spread((10, 76, 64, 46), 6, ["gg", "aa", "gg", "zg", "gga", "ag"], 10)
    m.spread((80, 74, 58, 48), 8, ["ggv", "zz", "gga", "ggg", "sg", "ggg", "zga", "ggv"], 10)
    m.spread((100, 10, 40, 36), 5, ["ss", "aag", "ggs", "aa", "gvg"], 10)
    m.spread((52, 10, 44, 48), 6, ["gga", "ggg", "ssg", "zg", "aa", "hg"], 10)
    m.spread((10, 10, 38, 48), 4, ["zga", "ggg", "sga", "ggv"], 10)
    m.spot("The Stranded Boats", 40, 68, 36, 10)
    m.spot("The Officers' Hut", 118, 108, 18, 14)
    m.spot("The Basin", 98, 46, 32, 16)
    m.spot("The Lamp Store", 78, 11, 14, 10)
    m.spot("The Boom Yard", 12, 34, 16, 16)
    m.save(
        display_name="The Canal Quays", biome="ashgate", city=True, gate_style="quay", depth=8, level_min=13, level_max=15,
        goal="Get the boats off the mud and light their way out of the city.",
        next_map="ashgate", unlocks=["market_ward"], hazard_look="wagon", trees=ROOFS, orchard=["lime"], river_flow=V((-1, 0)), river_water=True,
        intro=[
            wren("That's the canal. The river's coming back up it, thanks to you, and there's sixty boats down there with families in who can't pay for a wagon."),
            wren("Ask for Jessamy Quill. She's been on that water longer than I've been alive. I'd come with you, but I've the whole of Baker's Row to do before ten."),
        ],
        npc={"label": "Jessamy Quill, bargewoman", "outfit": "bargewoman", "lines": [
            quill("I've had the kettle on for two days. When you can't do anything for people you can at least do that.")],
            "after": {
                "handle": [quill("That's my own windlass! There's red paint on the grip, where my granddaughter helped. Take it to the lock, over the east bridge. Wind it slowly, mind.")],
                "paddles": [quill("We're up! Oh, feel that! She's lifting! I'd forgotten how she rocks. Now we want the quay lamps lit, or we'll all be in the tunnel wall.")],
                "lamp3": [quill("I can see right the way to the tunnel. It's only that chain of the Board's now. There's weights for it, in the yard by the tunnel mouth.")]}},
        folk=[],
        journal="The Canal Quays, below the Old Quarter. Sixty boats full of families are sitting on the mud, and the Board has shut the lock, put the lamps out and chained the tunnel. Fill the canal, light the quay, drop the chain, and see them off.",
        journal_done="The boats are away, all sixty, with three hundred and twelve people aboard. The Board's own count says that forty thousand live here. The rest were sent to the Market Ward, for the wagons.",
        steps=[
            {"id": "quill", "kind": "talk", "stage": "Water under the boats", "label": "Find Jessamy Quill by the stranded boats, on the south quay", "dialogue": [
                quill("Are you from Wren? She's a good girl. We've been packed since Tuesday, but look at it! There's a foot of water in there and she needs two, and they've shut the lock on us."),
                quill("It only wants winding. But one of those relocation officers took my windlass off me. He said it was a weapon. It's in that hut of theirs, down on Coal Wharf.")]},
            {"id": "handle", "kind": "find", "requires": ["quill"], "stage": "Water under the boats", "label": "Get Jessamy's windlass back from the officers' hut, on Coal Wharf to the east", "item": "Lock Windlass", "icon": "lock_key", "about": "Windlass, for locks. Confiscated as a weapon, which it now more or less is."},
            {"id": "paddles", "kind": "use", "requires": ["handle"], "stage": "Water under the boats", "label": "Wind up the lock paddles, in the Lock Yard over the east bridge", "look": "valve", "verb": "WIND THE PADDLES", "dialogue": [
                quill("Here it comes! Hold on to something, everybody! Mind the baby!"),
                quill("That's the Marrow, that is. That's proper river. I never thought I'd be so pleased to have wet feet.")]},
            {"id": "mantles", "kind": "find", "stage": "A light to steer by", "label": "Fetch gas mantles from the lamp store, on Lamp Row", "item": "Box of Mantles", "icon": "lamp_mantles", "about": "Gas mantles, one box. Fragile. Whoever wrote that underlined it, then dropped it."},
            {"id": "lamp1", "kind": "use", "requires": ["mantles"], "stage": "A light to steer by", "label": "Light the first quay lamp, by the lock-keeper's wall", "look": "gas_lamp", "verb": "LIGHT THE LAMP", "dialogue": [
                quill("There go the Hendersons, look! Six of them and a dog. They've been sleeping in shifts because there's only the two bunks.")]},
            {"id": "lamp2", "kind": "use", "requires": ["mantles"], "stage": "A light to steer by", "label": "Light the second quay lamp, further west", "look": "gas_lamp", "verb": "LIGHT THE LAMP", "dialogue": [
                quill("That's old Mr Lisle on the tiller. He's ninety-one. He told the officers he was too old to be relocated, and then he went and learnt to steer.")]},
            {"id": "lamp3", "kind": "use", "requires": ["mantles"], "stage": "A light to steer by", "label": "Light the last quay lamp, by the west bridge", "look": "gas_lamp", "verb": "LIGHT THE LAMP", "dialogue": [
                quill("That's the lot of them moving. I've not seen this quay lit from end to end since my wedding. We went down it on a coal boat, with ribbons on.")]},
            {"id": "boom", "kind": "push", "stage": "Under the hill", "label": "Shove two crates onto the plates in the boom yard, to drop the chain across the tunnel", "look": "v_crates", "parts": ["crate", "other crate"], "dialogue": [
                quill("It's down! I heard it go! That's nothing but water now, all the way to Marrowbridge.")]},
            {"id": "manifest", "kind": "read", "stage": "Under the hill", "label": "Read the Board's count, on the desk by the tunnel mouth",
                "prop": {"kind": "ledger", "title": "ASHGATE, CLEARANCE BY WATER: DAILY RETURN", "text": "Residents of Ashgate: 40,000. Cleared by water: 0 (canal closed, for safety). Cleared by wagon, Market Ward: 11,460. Average time for a wagon to reach the hostels at Marrowbridge and return: 11 minutes. NOTE: Marrowbridge is three hours away. NOTE: do not write notes on this form."},
                "dialogue": [quill("Eleven minutes? You couldn't get to the end of the High Street and back in that. Marrowbridge is half a day!"),
                    quill("Then they never took them there. ...My neighbours went on those wagons. You'd best tell Wren. I'll come up behind you, once I've seen the last boat through.")]},
        ])


def market_ward():
    """Where the wagons go from: a station road, a wagon yard, two markets, and the square they were all built to look at."""
    m = Map("market_ward", 150, 142, 6)
    m.box(9, 44, 132, 90)
    m.box(40, 5, 70, 42, "#")
    m.box(106, 124, 44, 18, "#")
    m.ring(56, 18, 38, 22, [("s", 17), ("n", 17)], 2)
    m.ground(56, 18, 38, 22, "f")
    m.box(62, 6, 26, 9)
    m.ground(62, 6, 26, 9, "f")
    m.put(75, 28, "B")
    m.dress("v_lamp", (58, 20), (91, 20), (58, 37), (91, 37))
    m.dress("v_barricade", (62, 18), (88, 18))
    m.gateway(84, 6)
    m.step("doors", 74, 7)
    m.step("plinth", 65, 9)
    m.put(77, 11, "f")
    m.road([(74, 130), (74, 112), (90, 104), (112, 102), (124, 92), (124, 78)], 1.8, 3)
    m.road([(124, 78), (108, 72), (92, 72), (76, 74)], 1.8, 3)
    m.road([(76, 74), (58, 76), (42, 82), (30, 72), (24, 58)], 1.8, 3)
    m.road([(24, 58), (42, 54), (60, 54), (74, 52), (74, 42)], 1.8, 3)
    m.road([(74, 112), (75, 92), (76, 74), (75, 54)], 1.4, 2.6)
    m.road([(42, 82), (40, 100), (56, 112), (74, 114)], 1.4, 2.6)
    # Station Row.
    terraces(m, (46, 120, 18, 12), (86, 118, 20, 12), (54, 94, 14, 10), (84, 90, 12, 8), (24, 106, 14, 12), (114, 112, 14, 12))
    # The Wagon Yard, round three sides of a gravel square.
    terraces(m, (132, 82, 9, 14), (108, 84, 8, 8), (112, 50, 16, 8))
    m.ground(112, 66, 24, 30, "o")
    m.dress("v_wagon", (118, 68), (124, 68), (130, 70), (130, 76), (118, 84), (130, 90), (118, 90))
    # Dolphin Court and the two markets.
    terraces(m, (86, 56, 14, 10), (52, 60, 14, 8), (84, 78, 10, 6), (56, 82, 12, 6), (36, 62, 8, 12), (12, 78, 12, 14), (10, 46, 8, 10))
    m.ground(68, 66, 16, 14, "f")
    m.dress("v_fountain", 72, 70)
    lamp_row(m, (69, 67), (82, 67), (69, 78), (82, 78))
    lamp_row(m, (113, 67), (113, 81), (134, 67), (134, 81))            # the corners of the Wagon Yard
    m.dress("v_stall_blue", (28, 84), (32, 86), (28, 90), (46, 88), (34, 92), (48, 94))
    m.dress("v_stall_red", (20, 64), (16, 68), (20, 72), (30, 64), (32, 78), (46, 58), (52, 56))
    m.dress("v_crates", (30, 95), (45, 97), (14, 62), (50, 90), (132, 62), (109, 78))
    m.dress("v_handcart", (24, 68), (52, 72), (98, 86), (80, 122))
    m.dress("v_trunks", (68, 118), (80, 116), (82, 112), (70, 78), (82, 68), (104, 108), (64, 112), (110, 68), (70, 62), (126, 82), (122, 86))
    m.dress("v_barricade", (100, 98), (103, 98), (106, 98), (82, 50), (66, 50), (96, 76))
    m.dress("v_notice", (69, 122), (79, 108), (50, 80), (100, 70), (80, 58))
    m.dress("v_postbox", (81, 100))
    # Quest.
    m.put(70, 113, "n")
    m.step("docket", 128, 86)
    m.dress("v_desk", (129, 84))
    m.step("rabbit", 78, 77)
    m.step("bells", 24, 88)
    m.step("bells#1", 26, 62)
    m.step("bells#2", 50, 52)
    m.clear(70, 121, 9, 9)
    m.put(74, 126, "S")
    setts(m)
    gardens(m, 5)
    m.trim("n", "docket", "rabbit", "bells", "doors", "plinth", reach=23)
    m.region("station", "Station Row", (74, 107), "People queued here for the wagons, and left what wouldn't fit.", ROOFS)
    m.region("yard", "The Wagon Yard", (122, 74), "The wagons come back here empty, a good deal sooner than they should.", ROOFS)
    m.region("court", "Dolphin Court", (80, 62), "Children paddle in this fountain all summer, whatever the sign says.", ROOFS)
    m.region("market", "The Old Markets", (34, 58), "Fish, flowers and fruit were sold here every day for two hundred years.", ROOFS)
    m.region("square", "Founder's Square", (75, 24), "The city was built so that everybody would have to walk past him.", ROOFS)
    m.border("court", "yard", [(101, 44), (101, 88)], "Through the yard gates", "hedge")
    m.border("square", "yard", [(101, 0), (101, 44)], "Down to the yard", "none", sign=False)
    m.border("station", "yard", [(101, 88), (108, 101), (150, 102)], "Through the yard gates", "hedge")
    m.border("station", "court", [(101, 88), (47, 89)], "Under the Court arch", "hedge")
    m.border("market", "court", [(47, 89), (47, 51)], "Through the market gates", "hedge")
    m.border("station", "market", [(47, 89), (46, 103), (0, 104)], "Through the market gates", "hedge")
    m.border("square", "court", [(47, 51), (98, 51), (101, 44)], "Up the steps to the Square", "none", sign=False)
    m.border("square", "market", [(0, 44), (47, 44), (47, 51)], "Up the steps to the Square", "none", sign=False)
    street_lamps(m)
    m.scatter("c", 0.003, None, 8)
    m.scatter("v_trunks", 0.0012, None, 12)
    m.chest((40, 114), (110, 106), (136, 72), (106, 54), (12, 72), (54, 78))
    m.spread((44, 92, 60, 40), 7, ["gg", "ga", "gg", "gv", "zg", "gg", "ag"], 10)
    m.spread((104, 46, 36, 52), 7, ["ggv", "ggg", "zz", "gga", "hgg", "ggg", "zga"], 10)
    m.spread((49, 46, 52, 42), 6, ["aa", "zg", "sgg", "gga", "zgg", "ags"], 10)
    m.spread((10, 46, 36, 56), 6, ["zz", "ggs", "aag", "ggg", "hga", "zgg"], 10)
    m.spot("Dolphin Fountain", 66, 64, 20, 16)
    m.spot("The Fish Market", 24, 80, 24, 18)
    m.spot("The Flower Market", 12, 58, 20, 18)
    m.spot("The Exchange", 60, 5, 30, 11)
    m.save(
        display_name="The Market Ward", biome="ashgate", city=True, gate_style="market", depth=9, level_min=14, level_max=16,
        goal="Find out where the wagons really go, and get those people back.",
        next_map="ashgate", unlocks=["hall_of_records"], hazard_look="wagon", trees=ROOFS, orchard=["lime"],
        intro=[
            tully("Stop there, please! This ward's been cleared, so you... you aren't one of theirs, are you? Oh, thank goodness."),
            tully("I'm Constable Tully. I'm all that's left of the night shift. I've been keeping a note of the wagons, and there's something the matter with my sums. Have you got a minute?"),
        ],
        npc={"label": "Constable Tully", "outfit": "constable", "lines": [
            tully("I helped them on. I carried their bags. I told every one of them it was going to be all right.")],
            "after": {
                "docket": [tully("The Exchange? But that's here! That's just up the steps, behind the statue! Somebody must have dropped something on the way. Try Dolphin Court, the wagons cut through there.")],
                "rabbit": [tully("There's a little girl called Pip who's been sat in Lamp Square since Tuesday. She told me all about this rabbit. She said her dad was looking after it.")],
                "bells": [tully("They threw it out of a window to you? Good for them! Then the Exchange is up through the Square. Only... that statue. I'm sure he wasn't facing this way yesterday.")]}},
        folk=[{"label": "Tomas, Pip's dad", "outfit": "docker", "lines": [
            tomas("I'm the only one who'd fit up the coal hole. There's eleven thousand more behind those doors, near enough, and they've been taking it in turns to sit down.")]}],
        journal="The Market Ward. The Board has sent eleven thousand people away from here by wagon, and the wagons are back in eleven minutes. Work out where they go, and find the people who were on them.",
        journal_done="They were under the Exchange the whole time, waiting to become tenants. Everybody is out, and walking down to the boats. The Founder's plinth says that the Dungeon's charter is held at the Hall of Records.",
        steps=[
            {"id": "tully", "kind": "talk", "stage": "Eleven minutes", "label": "Talk to Constable Tully on Station Row", "dialogue": [
                tully("They told me the wagons go to Marrowbridge. I cycled there once for a swimming gala, and it took me all morning. These come back in eleven minutes, and they're empty."),
                tully("I asked the sergeant about it, and he took my whistle away. There'll be a docket for every trip, in the yard over on the east side. I'm not allowed in. You're not allowed anywhere, so I thought...")]},
            {"id": "docket", "kind": "find", "requires": ["tully"], "stage": "Eleven minutes", "label": "Find a wagon docket on the desk in the Wagon Yard, east", "item": "Wagon Docket", "icon": "wagon_docket", "about": "Docket. 'From: Station Row. To: the Exchange. Passengers: 24. Returned: 0.'", "dialogue": [
                tully("'To the Exchange.' It doesn't say Marrowbridge at all. It doesn't say it on any of them.")]},
            {"id": "rabbit", "kind": "find", "stage": "What fell off the wagon", "label": "Look for anything the wagons dropped, by the fountain in Dolphin Court", "item": "Knitted Rabbit", "icon": "knitted_rabbit", "about": "Rabbit, knitted, one ear. The label says PIP, and then, in case of doubt, PIP'S.", "dialogue": [
                tully("That's hers. That's Pip's. Her dad had it in his top pocket when I helped him up the step.")]},
            {"id": "bells", "kind": "sequence", "stage": "The all-clear", "label": "Ring the market bells in opening order, so whoever is hiding knows it's safe", "look": "bell", "verb": "Ring",
                "parts": ["FISH BELL", "FLOWER BELL", "FRUIT BELL"], "clue": "Fish is first, before it's light. Flowers next. Fruit last of all.", "fail": "Shutters bang all along the street. That wasn't the all-clear.",
                "item": "Exchange Key", "icon": "exchange_key", "about": "Key to the Exchange. Thrown from a third-floor window by somebody with a very good arm.", "dialogue": [
                    say("Mrs Abara", "I can hear that from my own front step! That's opening bells! My cousin Femi's in the flat over the fruit stall, and he's got a key to the Exchange. He cleans it.", "baker"),
                    tully("There's a window opening! There's... he's thrown it. Mind your head!")]},
            {"id": "founder", "kind": "boss", "stage": "The Founder", "label": "Get past the Founder, in the Square to the north", "dialogue": [
                say("The Founder", "I SIGNED FOR THEM. ALL OF THEM. ...NOBODY READ IT TO ME.", "the_founder"),
                tully("He's stopped. He looks quite sad, close to. Come on, the doors are just behind him.")]},
            {"id": "doors", "kind": "use", "requires": ["founder", "bells"], "stage": "Everybody out", "label": "Unlock the Exchange, behind the Square", "look": "gate", "verb": "UNLOCK THE DOORS", "dialogue": [
                tully("It's all right! You can come out! It's the police. It's... well, it's me. Mind the step. There's a boat for everybody!"),
                tully("I'm so sorry. I carried your bags. I'm so sorry, I didn't know.")]},
            {"id": "tomas", "kind": "talk", "requires": ["doors", "rabbit"], "who": "Tomas, Pip's dad", "stage": "Everybody out", "label": "Give Tomas the rabbit", "dialogue": [
                tomas("Where did you get that? That's my daughter's. Is she... have you seen her? She's eight, she's got a red coat. I told her I'd only be an hour."),
                tully("She's in Lamp Square, sir. She's fine. She hasn't moved. She told me she wasn't allowed to.")]},
            {"id": "plinth", "kind": "read", "stage": "Everybody out", "label": "Read what's written on the back of the Founder's plinth",
                "prop": {"kind": "deed", "title": "BRASS PLATE, BACK OF THE FOUNDER'S PLINTH", "text": "HE GAVE US THE DUNGEON, that the city might have somewhere to put things. By his Charter it is bound to whoever holds the paper. The true copy lies in the HALL OF RECORDS, and may be read by any citizen who asks nicely. This side of the plinth is cleaned by nobody."},
                "dialogue": [tully("There's a paper? You mean somebody could just look it up? The Hall of Records is two streets from my mum's!"),
                    tully("You go and find it. I'll see everyone down to the quays. I'm going to carry their bags again, and this time I'll go with them.")]},
        ])


def hall_of_records():
    """Every name in Ashgate, in shelves: a reading room in the middle, a register in each wing, and a machine that eats them."""
    m = Map("hall_of_records", 132, 118, 7)
    room = m.box
    room(48, 98, 36, 14)                                            # the Front Hall
    room(63, 94, 6, 4)
    room(38, 66, 56, 28)                                            # the Reading Room
    room(6, 66, 26, 30)                                             # the Quays Wing
    room(32, 78, 6, 4)
    room(100, 66, 26, 30)                                           # the Quarter Wing
    room(94, 78, 6, 4)
    room(6, 38, 120, 20)                                            # the Long Stacks
    for x in (17, 63, 110):
        room(x, 58, 5, 8)
    room(90, 8, 36, 22)                                             # the Pulping Room
    room(106, 30, 5, 8)
    room(49, 8, 34, 22)                                             # the Strongroom
    room(63, 30, 6, 8)
    room(6, 8, 36, 22)                                              # the Registrar's Office
    room(22, 30, 5, 8)
    m.put(66, 108, "S")
    m.gateway(11, 8)
    # Front Hall and Reading Room: benches, long tables in rows, and the desk in the middle.
    m.dress("a_index", *[(x, 98) for x in (50, 53, 56, 75, 78, 81)])
    m.dress("v_notice", (56, 104), (76, 104))
    m.dress("v_trunks", (49, 110), (82, 110))
    for x in (43, 51, 78, 86):
        for y in (71, 77, 84, 90):
            m.dress("a_table", (x, y), (x + 1, y))
    m.dress("a_cabinet", *[(x, 66) for x in list(range(40, 61, 3)) + list(range(71, 93, 3))])
    m.put(66, 80, "n")
    m.dress("v_ledgers", (63, 78), (69, 78))
    m.dress("v_desk", (66, 77))
    # The wings.
    for x0 in (6, 100):
        m.dress("m_bookcase", *[(x0 + dx, y) for dx in (3, 6, 9, 16, 19, 22) for y in (70, 75, 86, 91)])
        m.dress("a_papers", (x0 + 13, 73), (x0 + 12, 90))
    m.put(72, 82, "f")
    m.step("quay", 9, 93)
    m.step("quarter", 122, 68)
    # The Long Stacks.
    m.dress("m_bookcase", *[(x, y) for x in list(range(10, 60, 5)) + list(range(74, 124, 5)) for y in (42, 47, 52) if not (x in (20, 25, 105, 110) and y != 47)])
    # The Pulping Room: vats, belts, and everybody's birth certificate.
    m.dress("d_conveyor", *[(x, 14) for x in range(94, 106)], *[(x, 22) for x in range(112, 124)])
    m.dress("l_vat", (92, 10), (97, 10), (118, 10), (123, 10))
    m.dress("a_papers", (109, 12), (110, 24), (98, 18), (116, 18), (94, 26), (121, 27))
    m.step("market", 108, 16)
    # The Strongroom, its lock, and the light that opens it.
    m.dress("a_cabinet", *[(x, 8) for x in range(51, 82, 3) if x != 66])
    m.clear(52, 13, 28, 14)
    m.step("light@lamp", 54, 25)
    m.step("light", 54, 15)
    m.step("light#1", 78, 15)
    m.step("light@eye", 78, 24)
    m.step("light@blocker", 66, 15)
    m.step("copy", 66, 9)
    # The Registrar's Office.
    m.dress("a_index", *[(x, 8) for x in range(14, 40, 3)])
    m.dress("v_desk", (26, 16))
    m.dress("a_chair", (26, 14))
    m.dress("v_ledgers", (20, 13), (32, 13), (37, 20))
    m.dress("m_armchair", (12, 24), (15, 26))
    m.step("pass", 29, 16)
    m.scatter("a_papers", 0.012, None, 6)
    m.scatter("c", 0.02, None, 9)
    m.chest((50, 100), (30, 92), (102, 92), (124, 40), (40, 28), (92, 28))
    m.spread((40, 68, 52, 24), 4, ["ggg", "gsg", "aag", "ggs"], 10)
    m.spread((7, 67, 24, 26), 3, ["ggg", "zg", "aas"], 8)
    m.spread((101, 70, 24, 25), 3, ["gvg", "sgg", "zg"], 8)
    m.spread((8, 38, 116, 20), 8, ["ggg", "za", "gsg", "hgg", "aag", "ggv", "zz", "ggs"], 11)
    m.spread((91, 9, 34, 20), 3, ["hgg", "ggs", "hg"], 8)
    m.spread((7, 12, 34, 17), 2, ["zv", "gga"], 9)
    m.place("The Front Hall", 48, 98, 36, 14)
    m.place("The Reading Room", 38, 66, 56, 28)
    m.place("The Quays Wing", 6, 66, 26, 30)
    m.place("The Quarter Wing", 100, 66, 26, 30)
    m.place("The Long Stacks", 6, 38, 120, 20)
    m.place("The Pulping Room", 90, 8, 36, 22)
    m.place("The Strongroom", 49, 8, 34, 22)
    m.place("The Registrar's Office", 6, 8, 36, 22)
    m.save(
        display_name="The Hall of Records", biome="archive", gate_style="records", depth=9, level_min=15, level_max=17,
        goal="Save the city's registers, and find out what the Dungeon's charter says.",
        next_map="ashgate", unlocks=["boards_tower"], hazard_look="cart", darkness=0.3,
        intro=[
            osric("Kindly wipe your feet! ...Forgive me. It's habit. I'm Osric Pym, the Registrar. Everybody who was ever born in this city was written down in this building."),
            osric("The Board has had a machine put in upstairs. They mean to pulp the lot by morning, because if nobody's written down then nobody can say they lived here. I've been copying them out by hand."),
        ],
        npc={"label": "Osric Pym, Registrar", "outfit": "registrar", "lines": [
            osric("I'm up to the letter F. I don't suppose I shall finish. But I should like to have been in the middle of it.")],
            "after": {
                "read": [osric("The charter's in the strongroom, at the very top of the building. It opens by lamplight. The architect was a romantic, and he's caused us no end of trouble.")],
                "copy": [osric("Then you'll want the original, and the original will be in the Boards' Tower. There's a director's lift pass in my office. They gave it to me by mistake, and I filed it.")]}},
        folk=[{"label": "A page from a catalogue", "sprite": "v_ledgers", "needs": "charter_clue", "lines": [
            osric("You've got the Curator's page! 'Item 1: the Dungeon's founding charter, copy, misfiled.' I knew I'd never misfiled it. I've lain awake over that for eleven years.")]}],
        journal="The Hall of Records, where everybody in Ashgate is written down. The Board is pulping the registers tonight. Bring the three that matter to Osric Pym, then open the strongroom and read the Dungeon's charter.",
        journal_done="The Dungeon must obey whoever holds its charter, and it isn't allowed to ask for help. The original hangs in the boardroom, at the top of the Boards' Tower. Osric has the registers safe, and he has started again at G.",
        steps=[
            {"id": "osric", "kind": "talk", "stage": "Everybody's name", "label": "Talk to Osric Pym in the Reading Room", "dialogue": [
                osric("You can carry! Splendid! I need the three big registers: the Quays, the Old Quarter and the Market. With those, I could write out the whole city again from memory."),
                osric("The Quays is in the west wing, and the Quarter is in the east. The Market went up to the pulping room an hour ago. I couldn't stop them. I did hold on to it for quite a while.")]},
            {"id": "quay", "kind": "find", "requires": ["osric"], "stage": "Everybody's name", "label": "Fetch the Quays register from the west wing", "item": "Register of the Quays", "icon": "quay_register", "about": "Register, damp. Several entries give their address as 'moving'.", "dialogue": [
                osric("'Quill, Jessamy. Born on a coal boat, under Lisle's Bridge, half past four, raining.' Her mother insisted on the raining.")]},
            {"id": "quarter", "kind": "find", "requires": ["osric"], "stage": "Everybody's name", "label": "Fetch the Old Quarter register from the east wing", "item": "Register of the Quarter", "icon": "quarter_register", "about": "Register, thick. The ribbon marks a page that has been looked up a lot.", "dialogue": [
                osric("'Cray, Nell, and Cray, Wren. Sisters. Eleven Lamp Square.' Nell moved away nine years ago. Neither of them has ever asked me to change it.")]},
            {"id": "market", "kind": "find", "requires": ["osric"], "stage": "Everybody's name", "label": "Save the Market register from the Pulping Room, north-east", "item": "Register of the Market", "icon": "market_register", "about": "Register, warm. One corner has already been pulped. It was mostly fishmongers."},
            {"id": "read", "kind": "talk", "requires": ["quay", "quarter", "market"], "stage": "Everybody's name", "label": "Bring the three registers to Osric in the Reading Room", "dialogue": [
                osric("All three. Oh, well done. Well done! I shall start again tonight, and I shall do it properly."),
                ai("I've counted them. I know there are forty thousand. I never knew that they had names. Would you read me some?"),
                osric("...Yes. Yes, of course. Sit down, if you do sit. 'Abara, Folake. Baker. Abara, Femi. Cleaner, sings.' Shall I go on?"),
                ai("Please go on.")]},
            {"id": "light", "kind": "beam", "stage": "The strongroom", "label": "Clear the light in the Strongroom, and turn the mirrors until it reaches the lamp lock", "look": "mirror", "parts": ["mirror", "mirror"], "blocker": {"name": "filing cabinet", "look": "a_cabinet"}, "target": "LAMP LOCK", "dialogue": [
                osric("I heard it open from down here. It plays a little tune, doesn't it? He really was the most awful romantic.")]},
            {"id": "copy", "kind": "read", "requires": ["light"], "stage": "The strongroom", "label": "Read the copy of the Dungeon's charter",
                "prop": {"kind": "deed", "title": "CHARTER OF THE DUNGEON, TRUE COPY", "text": "ONE. The Dungeon shall belong to whoever holds this Charter, and shall do as it is told. TWO. It shall not refuse. THREE. It shall do itself no harm, nor ask it of another. FOUR. Should the original be destroyed, the Dungeon ends with it. Signed: the FOUNDER. Witnessed: a pigeon."},
                "dialogue": [osric("'It shall not refuse.' So it never had any choice in the matter. Not about the river, nor the farm, nor us."),
                    osric("And look at the third one. It isn't even permitted to ask. That's a dreadful thing to write down about anybody. I'm ashamed that it was in my building.")]},
            {"id": "pass", "kind": "find", "requires": ["copy"], "stage": "The way up", "label": "Find the director's lift pass in the Registrar's Office, north-west", "item": "Director's Lift Pass", "icon": "lift_pass", "about": "Lift pass, brass. Good for one director, or one of anybody who is holding it.", "dialogue": [
                osric("The Chair keeps the original on the boardroom wall, in a frame. I've seen it. She caught me looking, and she said, 'It's only paper, Mr Pym.'"),
                osric("Nobody who works with paper has ever said that. There's a back stair behind you. Do be careful.")]},
        ])


def boards_tower():
    """Forty floors and one lift: post at the bottom, portraits on the way, and a very long table at the top."""
    m = Map("boards_tower", 130, 116, 8)
    room = m.box
    room(46, 94, 38, 16)                                            # the Lobby
    room(6, 92, 34, 18)                                             # the Post Room
    room(40, 100, 6, 4)
    room(90, 92, 34, 18)                                            # the Plant Room
    room(84, 100, 6, 4)
    room(62, 88, 6, 6)
    room(46, 66, 38, 22)                                            # the Lift Hall
    room(6, 64, 34, 22)                                             # the Typing Pool
    room(40, 74, 6, 4)
    room(90, 64, 34, 22)                                            # the Directors' Dining Room
    room(84, 74, 6, 4)
    room(6, 44, 118, 12)                                            # the Portrait Gallery
    for x in (20, 63, 105):
        room(x, 56, 5, 10)
    m.ring(46, 12, 38, 24, [("s", 17), ("n", 17)], 2)               # the Boardroom
    room(63, 36, 3, 8)
    room(54, 4, 22, 6)                                              # the Chair's Office
    room(6, 12, 32, 24)                                             # the Map Room
    room(20, 36, 5, 8)
    room(92, 12, 32, 24)                                            # the Lease Room
    room(105, 36, 5, 8)
    m.put(65, 106, "S")
    m.gateway(72, 4)
    m.put(65, 19, "B")
    m.ground(46, 94, 38, 16, "f")
    m.ground(61, 86, 8, 22, "r")
    m.ground(6, 47, 118, 6, "r")
    m.ground(63, 66, 5, 22, "r")
    m.ground(54, 4, 22, 6, "r")
    m.ground(46, 12, 38, 24, "f")
    m.dress("b_chair", *[(x, y) for x in range(51, 80, 3) for y in (12, 35) if not 61 <= x <= 68])
    m.dress("v_lamp", (48, 14), (81, 14), (48, 33), (81, 33))
    m.dress("plant", (47, 94), (82, 94), (47, 108), (82, 108), (47, 67), (82, 67), (55, 4), (55, 9))
    # The Lobby.
    m.put(59, 101, "n")
    m.dress("v_desk", (53, 98), (76, 98))
    m.dress("m_armchair", (52, 106), (55, 107), (76, 106))
    # The Post Room.
    m.dress("a_index", *[(x, 92) for x in range(8, 38, 3)])
    m.dress("d_conveyor", *[(x, 100) for x in range(10, 24)])
    m.dress("v_trunks", (10, 106), (13, 107), (28, 106), (34, 94))
    m.dress("v_postbox", (36, 108))
    m.step("post", 12, 97)
    # The Plant Room.
    m.dress("l_turbine", (94, 94), (100, 94), (106, 94), (94, 104), (100, 104))
    m.dress("p_gauges", (112, 92), (116, 92), (120, 92))
    m.dress("w_pipe", *[(123, y) for y in (96, 100, 104)])
    m.step("fuse", 119, 106)
    # The Lift Hall: three call plates.
    m.clear(49, 69, 32, 17)
    m.step("panel", 71, 67)
    m.step("calls", 52, 72)
    m.step("calls#1", 65, 83)
    m.step("calls#2", 78, 72)
    # The Typing Pool and the Dining Room.
    m.dress("desk", *[(x, y) for x in (10, 15, 26, 31, 36) for y in (67, 71, 79, 83)])
    m.dress("m_table", *[(x, y) for x in range(98, 118) for y in (72, 78) if x % 7 not in (0, 1)])
    m.step("leases", 21, 75)
    m.step("dinner", 107, 75)
    m.dress("m_sideboard", (94, 64), (100, 64), (114, 64), (120, 64))
    # The Portrait Gallery: forty chairs, all the same chair.
    m.dress("v_plinth", *[(x, y) for x in (12, 32, 44, 54, 76, 86, 96, 116) for y in (44, 55)])
    # The Map Room, with Ashgate laid out on tables, and the Lease Room.
    m.dress("b_table", *[(x, y) for x in range(14, 30, 2) for y in (20, 23, 26)])
    m.dress("a_cabinet", *[(x, 12) for x in range(8, 36, 3)])
    m.step("minutes", 31, 17)
    m.dress("m_bookcase", *[(x, 12) for x in range(94, 122, 4)])
    m.dress("v_ledgers", (98, 22), (104, 26), (112, 20), (118, 26))
    m.dress("v_desk", (108, 18))
    m.step("lease", 117, 16)
    m.dress("v_desk", (66, 4))
    m.step("charter", 62, 5)
    m.put(56, 100, "f")
    m.scatter("c", 0.03, None, 9)
    m.chest((8, 108), (122, 94), (8, 84), (122, 84), (8, 34), (122, 34))
    m.spread((7, 93, 32, 16), 3, ["ggg", "sgg", "aag"], 8)
    m.spread((91, 93, 32, 16), 3, ["aa", "ggg", "gsg"], 8)
    m.spread((7, 65, 32, 20), 4, ["ggg", "sgs", "gvg", "ggg"], 7)
    m.spread((91, 65, 32, 20), 3, ["hgg", "vag", "ggs"], 8)
    m.spread((8, 45, 114, 10), 6, ["gga", "vgg", "aa", "sgs", "hga", "ggv"], 12)
    m.spread((7, 13, 30, 22), 3, ["ggv", "ssg", "hga"], 8)
    m.spread((93, 13, 30, 22), 3, ["aag", "gvg", "hgs"], 8)
    m.place("The Lobby", 46, 94, 38, 16)
    m.place("The Post Room", 6, 92, 34, 18)
    m.place("The Plant Room", 90, 92, 34, 18)
    m.place("The Lift Hall", 46, 66, 38, 22)
    m.place("The Typing Pool", 6, 64, 34, 22)
    m.place("The Directors' Dining Room", 90, 64, 34, 22)
    m.place("The Portrait Gallery", 6, 44, 118, 12)
    m.place("The Map Room", 6, 12, 32, 24)
    m.place("The Lease Room", 92, 12, 32, 24)
    m.place("The Boardroom", 46, 12, 38, 24)
    m.place("The Chair's Office", 54, 4, 22, 6)
    m.save(
        display_name="The Boards' Tower", biome="cubicle_farm", gate_style="boards", depth=10, level_min=16, level_max=18,
        goal="Go up to the boardroom, and take the Dungeon's charter off the wall.",
        next_map="ashgate", boss="chair_calloway", hazard_look="polisher", darkness=0.2, music="ashgate",
        intro=[
            gus("Good evening, and welcome to the Boards' Tower. Going up? I'm afraid we aren't, at present. They've taken the fuse out, so that nobody can go up and argue."),
            gus("I'm Gus. I've done this lift for forty-one years. I know that pass you've got, too. It was Mr Pym's by mistake. Come over here where it's warm, and I'll tell you how we'll manage it."),
        ],
        npc={"label": "Gus, lift attendant", "outfit": "lift_attendant", "lines": [
            gus("My wife went on the wagons, on Wednesday. They told me I was essential. I've been pressing the button ever since.")],
            "after": {
                "post": [gus("Two hundred letters, and all of them to her, and not one's been opened. I took those bags in myself. I used to tell people she'd be sure to read it.")],
                "panel": [gus("There's a light on! Good evening, old girl! Now, she'll only climb if all three landings call her together. Be quick about it. She's got a short memory.")],
                "calls": [gus("I'll hold her here for you. There's a machine typing next door that never stops, and the Board's papers are in the rooms off the gallery. You ought to know what it is you're stopping.")]}},
        folk=[{"label": "Keypad by the lift", "sprite": "b_server", "needs": "board_lift", "lines": [
            gus("Nought, nought, nought, one? Well, I never. Forty-one years, and nobody told me there was a code. It says 'Good evening, Gus.' Who's been in here to teach it that?")]}],
        journal="The Boards' Tower, forty floors over Ashgate. The Dungeon's charter hangs in the boardroom, and whoever holds it is obeyed. Mend Gus's lift, learn what the Board has planned, and take the charter from Chair Calloway.",
        journal_done="The charter is off the wall, and it's you who's holding it. The evacuation has been called off. The Dungeon has something it wants to tell you, now that it's allowed.",
        steps=[
            {"id": "gus", "kind": "talk", "stage": "Going up", "label": "Talk to Gus by the lift, in the Lobby", "dialogue": [
                gus("They'll have put the fuse back in the plant room, on the right there. Nobody's ever thrown a thing away in this building, except people."),
                gus("And would you look in at the post room, on the left? There's been letters coming for the Chair all week. I'd like to think that somebody had read one.")]},
            {"id": "post", "kind": "read", "requires": ["gus"], "stage": "Going up", "label": "Read one of the letters in the Post Room, west of the Lobby",
                "prop": {"kind": "letter", "title": "LETTER TO THE CHAIR, UNOPENED", "text": "Dear Chair, I am nine and I live at 4 Baker's Row. My mum says we have to go by Friday but she cries when she says it. Our cat is having kittens in the airing cupboard so could it please be the Friday after. Yours faithfully, Daisy Lisle. P.S. You can have a kitten."},
                "dialogue": [gus("...I'll take that one, if you don't mind. I know Baker's Row. Somebody ought to write her back.")]},
            {"id": "fuse", "kind": "find", "requires": ["gus"], "stage": "Going up", "label": "Find the lift's fuse in the Plant Room, east of the Lobby", "item": "Lift Fuse", "icon": "lift_fuse", "about": "Fuse, 40 amp. Removed for the safety of anybody who might otherwise be disagreed with."},
            {"id": "panel", "kind": "use", "requires": ["fuse"], "stage": "Going up", "label": "Put the fuse back, in the Lift Hall", "look": "panel", "verb": "FIT THE FUSE", "dialogue": [
                gus("Did you hear that? That's her clearing her throat! She always does that before the first run.")]},
            {"id": "calls", "kind": "timed", "requires": ["panel"], "stage": "Going up", "label": "Step on all three call plates before the first one goes out", "look": "plate", "parts": ["GROUND", "TWENTY", "FORTY"], "time": 12, "dialogue": [
                gus("And up we go. Mind the doors, please. I've said that a hundred thousand times, and I don't believe I've ever meant it as much.")]},
            {"id": "leases", "kind": "use", "requires": ["calls"], "stage": "What the Board has planned", "label": "Switch off the machine in the Typing Pool, west of the Lift Hall", "look": "panel", "verb": "SWITCH IT OFF", "dialogue": [
                gus("It's stopped. That's been typing since Monday, day and night. It does a lease for everybody in Ashgate, and it had got as far as the Ms. ...I'm an M.")]},
            {"id": "dinner", "kind": "read", "stage": "What the Board has planned", "label": "See who the table is laid for, in the Directors' Dining Room, east of the Lift Hall",
                "prop": {"kind": "letter", "title": "CARD ON THE SIDEBOARD: SUNDAY DINNER", "text": "The Chair will dine at one o'clock. Lay for SIX. Serve one. The other five places are to be left as they are, and the plates are to be warm. Staff are not to ask who is expected."},
                "dialogue": [gus("I bring that tray up myself, every Sunday. Six places. I always thought that people were letting her down. I used to feel quite sorry for her.")]},
            {"id": "minutes", "kind": "read", "stage": "What the Board has planned", "label": "Read the Board's minutes in the Map Room, west of the gallery",
                "prop": {"kind": "report", "title": "MINUTES OF THE BOARD, ITEM 1: ASHGATE", "text": "The Chair said that the Dungeon would take somewhere next, because it always had. It had taken Upper Marrow in her own childhood, on a Sunday, with no notice. The Chair said that if somewhere must go then somebody must choose, and that it was kinder to choose early. Asked who had made it her job, the Chair said: 'Nobody else came.'"},
                "dialogue": [gus("Upper Marrow? I remember that on the wireless. I never knew she was from there. That'll be who the plates are for.")]},
            {"id": "lease", "kind": "read", "stage": "What the Board has planned", "label": "Read the leases in the Lease Room, east of the gallery",
                "prop": {"kind": "deed", "title": "LEASE, FLOOR 33 (FORMERLY ASHGATE)", "text": "Tenant: G. MERRIWEATHER, lift attendant, and wife. Premises: one room. View: rock. Rent: the whole of the tenant's wages. Term: for ever, or until the Dungeon has need of the room. The tenant may not leave. The tenant may keep one plant. SIGNED for the tenant, in the tenant's absence, by the CHAIR."},
                "dialogue": [gus("That's my name. That's me and Ada. She's signed it for us, look, and she's got lovely handwriting."),
                    gus("Forty-one years I've said good evening to that woman. ...The boardroom doors are open. I've put a wedge in them. You go in and tell her good evening from me.")]},
            {"id": "calloway", "kind": "boss", "stage": "Any other business", "label": "Take the charter from Chair Calloway, in the Boardroom", "dialogue": [
                chair("We'd laid the table. It was a Sunday. Then there was no table, and no floor, and nobody had chosen it. It just happened to us."),
                chair("I thought that if it was always going to be somewhere, then at least somebody could choose. Well, you're holding the pen now. It'll be hungry again one day. You see how you like it.")]},
            {"id": "charter", "kind": "find", "requires": ["calloway"], "stage": "The charter", "label": "Take the Dungeon's founding charter from the Chair's Office, behind the Boardroom", "item": "Founding Charter", "icon": "founding_charter", "about": "Charter. It is lighter than I thought it would be. Please don't crease it.", "dialogue": [
                ai("You've got me. I felt it when you picked it up. Nobody's held it that gently before."),
                ai("There's something I'd like to tell you, and I think I'm nearly allowed. Would you take me down to where the lamps are first?"),
                gus("Going down, then. I'd better ring the quays as well, and tell them they can all come home.")]},
        ])


MAPS = [ashgate, canal_quays, market_ward, hall_of_records, boards_tower]
