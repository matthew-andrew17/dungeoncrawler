"""A small kit for laying out the campaign's hand-built maps (maps/build_maps.py runs every map).

A map is drawn the way you'd describe it: grow the open ground, dig the pond, lay the road, stand the barn, plough the
field, put four moles in it. `Map.save` then tidies (nothing sealed off, no gap too thin to walk) and writes
game/data/campaign/<id>.tres, maps/<id>.txt and maps/<id>_ground.txt. The legend is at the top of
game/data/definitions/campaign_map.gd. Coordinates are map cells: x runs down-right on the screen, y down-left.
"""
import math
import os
import random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "data", "campaign")
# Letters free for set dressing and quest marks (the rest of A-Z means something in the legend).
LETTERS = "ADEFHIJKLMNPQRTUVWYZ" + "ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖØÙÚÛÜÝÞ"
OPEN = "."
SOLID_MARKS = "cCdpwx^&*$"
ENEMIES = "gsvhrbuekaz"
SIDES = [(1, 0), (-1, 0), (0, 1), (0, -1)]
ROUND = SIDES + [(1, 1), (-1, -1), (1, -1), (-1, 1)]


class V(tuple):
    """A Vector2i in a .tres."""


class R(tuple):
    """A Rect2i in a .tres: x, y, w, h."""


class N(str):
    """A StringName in a .tres."""


def gd(v):
    """A Python value as Godot resource text."""
    if isinstance(v, N):
        return '&"%s"' % v
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, str):
        return '"%s"' % v.replace("\\", "\\\\").replace('"', '\\"')
    if isinstance(v, V):
        return "Vector2i(%d, %d)" % v
    if isinstance(v, R):
        return "Rect2i(%d, %d, %d, %d)" % v
    if isinstance(v, dict):
        return "{%s}" % ", ".join("%s: %s" % (gd(k), gd(x)) for k, x in v.items())
    if isinstance(v, (list, tuple)):
        return "[%s]" % ", ".join(gd(x) for x in v)
    return repr(v)


def say(speaker, text, look=None):
    assert len(text) <= 200, (len(text), text)
    out = {"speaker": speaker}
    if look:
        out["look"] = look
    out["text"] = text
    return out


def ai(text):
    return say("The System AI", text)


class Map:
    def __init__(self, id, w, h, seed=1):
        self.id, self.w, self.h = id, w, h
        self.g = [["#"] * w for _ in range(h)]
        self.cover = [[" "] * w for _ in range(h)]
        self.rng = random.Random("%s:%d" % (id, seed))
        self.noise = {}
        self.dressing, self.step_marks = {}, {}
        self.roads, self.places, self.huts, self.boats, self.lamps = [], [], [], [], []
        self.regions, self.borders, self.spots = {}, [], []
        self.fields = {}
        self.rim = 6
        self.keep = set()  # cells nothing is scattered on: roads, doors, puzzle floors
        self.bare = set()                                       # the part of it that `clear` keeps empty
        self.gate_front = set()                                 # the ground before a `gateway`: no street lamps in it
        self.hold = set()  # wall cells the tidy-up must not touch: huts, arena rings

    # --- Cells ---

    def inside(self, x, y, edge=0):
        return edge <= x < self.w - edge and edge <= y < self.h - edge

    def at(self, x, y):
        return self.g[y][x] if self.inside(x, y) else " "

    def put(self, x, y, ch, strict=True):
        assert self.inside(x, y), (self.id, x, y, ch)
        if strict and ch not in "#.~+" and self.g[y][x] != OPEN:
            raise AssertionError("%s: %r at %d,%d lands on %r" % (self.id, ch, x, y, self.g[y][x]))
        self.g[y][x] = ch

    def gateway(self, x, y, mark="X", side="n"):
        """A way out of the map, set in a wall: the last clear cell in front of a straight run of it, wide enough for
        the gate and the walls either side (GateWings). `side`: which way the wall is, "n" (up-right) or "w" (up-left)."""
        for along in range(-5, 6):
            for back in range(-2, 4):
                i, j = (x + along, y - back) if side == "n" else (x - back, y + along)
                if not self.inside(i, j):
                    continue
                if back > 0:
                    assert self.g[j][i] in "#. ~\"", (self.id, mark, x, y, "lands on", self.g[j][i], i, j)
                    self.g[j][i] = "#"
                    self.cover[j][i] = " "
                    self.hold.add((i, j))
                elif abs(along) <= 2:
                    if self.g[j][i] in "#~\"^&":
                        self.g[j][i] = OPEN
                    self.hold.add((i, j))
                    self.keep.add((i, j))
        for along in range(-4, 5):                    # nothing tall in front of it: no trees, no lamps
            for out in range(7):
                c = (x + along, y + out) if side == "n" else (x + out, y + along)
                self.keep.add(c)
                if out <= 5:
                    self.gate_front.add(c)
                if self.inside(*c) and self.g[c[1]][c[0]] in "^&":
                    self.g[c[1]][c[0]] = OPEN
        for r in self.roads:                          # the road that comes this way goes right up to it
            for end in (0, -1):
                if 0 < math.dist(tuple(r["points"][end]), (x, y)) <= 7:
                    r["points"].insert(0 if end == 0 else len(r["points"]), V((x, y)))
                    break
        self.put(x, y, mark)

    def _noise(self, x, y, size):
        def corner(i, j):
            key = (size, i, j)
            if key not in self.noise:
                self.noise[key] = random.Random("%s:%s" % (self.id, key)).random()
            return self.noise[key]
        gx, gy = x / size, y / size
        i, j = math.floor(gx), math.floor(gy)
        u, v = gx - i, gy - j
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        a = corner(i, j) * (1 - u) + corner(i + 1, j) * u
        b = corner(i, j + 1) * (1 - u) + corner(i + 1, j + 1) * u
        return a * (1 - v) + b * v

    def _cells_blob(self, cx, cy, rx, ry, rough):
        for y in range(int(cy - ry * 1.6), int(cy + ry * 1.6) + 1):
            for x in range(int(cx - rx * 1.6), int(cx + rx * 1.6) + 1):
                d = math.hypot((x - cx) / rx, (y - cy) / ry)
                n = self._noise(x, y, 9) * 0.65 + self._noise(x, y, 4) * 0.35
                if d <= 1.0 + (n - 0.5) * 2 * rough:
                    yield x, y

    # --- Land ---

    def blob(self, cx, cy, rx, ry, ch=OPEN, rough=0.35, edge=5):
        """A patch with a ragged edge: open ground, a thicket ('#') or a pond ('~')."""
        for x, y in self._cells_blob(cx, cy, rx, ry, rough):
            if self.inside(x, y, edge) and (x, y) not in self.hold and (ch == OPEN or (x, y) not in self.keep):
                self.g[y][x] = ch

    def box(self, x, y, w, h, ch=OPEN):
        for j in range(y, y + h):
            for i in range(x, x + w):
                self.g[j][i] = ch

    def line(self, points, width=1.0):
        """Cells within `width` of a line through the points."""
        out = []
        r = width
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            for y in range(int(min(ay, by) - r) - 1, int(max(ay, by) + r) + 2):
                for x in range(int(min(ax, bx) - r) - 1, int(max(ax, bx) + r) + 2):
                    l2 = (bx - ax) ** 2 + (by - ay) ** 2
                    t = 0 if l2 == 0 else max(0, min(1, ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / l2))
                    if math.hypot(x - ax - t * (bx - ax), y - ay - t * (by - ay)) <= r and self.inside(x, y):
                        out.append((x, y))
        return out

    def road(self, points, width=1.6, clear=2.6):
        """A track: opens the ground it crosses (a ford, if that's water) and keeps it clear."""
        for x, y in self.line(points, clear):
            if self.inside(x, y, 4) and (x, y) not in self.hold and self.g[y][x] in "#~^&\"":
                self.g[y][x] = OPEN
            self.keep.add((x, y))
        self.roads.append({"points": [V(p) for p in points], "width": width})

    def water(self, points, width=1.6):
        for x, y in self.line(points, width):
            if (x, y) not in self.keep and (x, y) not in self.hold and self.inside(x, y, 1):
                self.g[y][x] = "~"

    def hedge(self, points, gaps=()):
        """A one-cell hedge along straight runs, with openings [(x, y), ...] three cells wide."""
        for x, y in self.line(points, 0.5):
            if any(abs(x - a) <= 1 and abs(y - b) <= 1 for a, b in gaps) or (x, y) in self.keep:
                self.keep.add((x, y))
            elif (x, y) not in self.hold:
                self.g[y][x] = "#"
                self.hold.add((x, y))

    def fence(self, x0, y0, x1, y1, gaps=()):
        """Post-and-rail along one axis: solid, see-through, smashable. Gaps are positions along it, 3 wide."""
        along_x = y0 == y1
        name = "f_rail_x" if along_x else "f_rail_y"
        for i in range((x1 - x0 if along_x else y1 - y0) + 1):
            x, y = (x0 + i, y0) if along_x else (x0, y0 + i)
            pos = x if along_x else y
            if self.at(x, y) == OPEN and (x, y) not in self.keep and not any(abs(pos - g) <= 1 for g in gaps):
                self.dress(name, x, y)
            else:
                self.keep.add((x, y))

    # --- What the ground is made of (CampaignMap.GROUND) ---

    def ground(self, x, y, w, h, kind):
        for j in range(y, y + h):
            for i in range(x, x + w):
                if self.inside(i, j):
                    self.cover[j][i] = kind

    def patch(self, cx, cy, rx, ry, kind, rough=0.5):
        for x, y in self._cells_blob(cx, cy, rx, ry, rough):
            if self.inside(x, y) and self.cover[y][x] == " ":
                self.cover[y][x] = kind

    # --- Things ---

    def mark(self, table, value):
        for k, v in table.items():
            if v == value and table is self.dressing:
                return k
        for ch in LETTERS:
            if ch not in self.dressing and ch not in self.step_marks:
                table[ch] = value
                return ch
        raise AssertionError("%s: out of letters" % self.id)

    def dress(self, sprite, *cells):
        """dress("f_cart", x, y) or dress("f_cart", (x, y), (x, y)...)."""
        if isinstance(cells[0], int):
            cells = [cells]
        for x, y in cells:
            self.put(x, y, self.mark(self.dressing, N(sprite)))

    def is_lamp(self, x, y):
        return self.dressing.get(self.g[y][x]) in (N("v_lamp"), N("v_lamp_off")) or str(self.step_marks.get(self.g[y][x], "")).startswith("lamp")

    def step(self, key, x, y):
        """Where a quest step's thing stands (QuestLog.cell_keys)."""
        self.put(x, y, self.mark(self.step_marks, key))
        for dx, dy in ROUND:
            self.keep.add((x + dx, y + dy))

    def lock(self, key, *cells):
        """A step's locked doorway."""
        ch = self.mark(self.step_marks, key)
        for x, y in cells:
            self.g[y][x] = ch
            self.hold.add((x, y))

    def pack(self, x, y, members):
        """A pack round (x, y): one letter each (g grunt, s spitter, v supervisor...)."""
        spots = [(0, 0), (2, 0), (0, 2), (-1, 1), (1, -1), (2, 2), (1, 1), (-2, 0), (0, -2), (-1, -1)]
        left = list(members)
        for dx, dy in spots:
            if left and self.at(x + dx, y + dy) == OPEN:
                self.g[y + dy][x + dx] = left.pop(0)
        assert not left, (self.id, "no room for a pack at", x, y)

    def spread(self, area, n, kinds, apart=9):
        """n packs, taken in turn from `kinds`, on clear ground in an area and well away from each other."""
        x0, y0, w, h = area
        cells = [(x, y) for y in range(y0, y0 + h) for x in range(x0, x0 + w)]
        self.rng.shuffle(cells)
        taken = [(x, y) for y in range(self.h) for x in range(self.w) if self.g[y][x] in ENEMIES]
        steps = [(x, y) for y in range(self.h) for x in range(self.w) if self.g[y][x] in self.step_marks or self.g[y][x] in "nf"]
        start = [(x, y) for y in range(self.h) for x in range(self.w) if self.g[y][x] == "S"]
        far = lambda c, others, d: all(max(abs(c[0] - a), abs(c[1] - b)) >= d for a, b in others)
        done = 0
        for c in cells:
            if done == n:
                break
            if c in self.hold or not far(c, taken, apart) or not far(c, steps, 4) or not far(c, start, 15):
                continue
            if any(self.at(c[0] + i, c[1] + j) != OPEN for i in range(-1, 3) for j in range(-1, 3)):
                continue
            before = {(x, y) for x, y in taken}
            self.pack(c[0], c[1], kinds[done % len(kinds)])
            for j in range(c[1] - 2, c[1] + 3):
                for i in range(c[0] - 2, c[0] + 3):
                    if self.at(i, j) in ENEMIES and (i, j) not in before:
                        taken.append((i, j))
            done += 1
        assert done == n, (self.id, "only room for", done, "of", n, "packs in", area)

    def place(self, name, x, y, w, h):
        self.places.append({"name": name, "rect": R((x, y, w, h))})

    def spot(self, name, x, y, w, h):
        """A landmark inside a region: a small name on the big map once you've been there."""
        self.spots.append({"name": name, "rect": R((x, y, w, h))})

    # --- Regions: the big named parts an outdoor level is divided into, and what divides them ---

    def region(self, key, name, at, line, trees=(), cover="", much=0.6):
        """A named part of the map: everything round `at` up to the borders. `line` says what it is (or whose), `trees`
        what grows there, `cover` what lies on its bare ground (`much`: how much of it, 0-1)."""
        assert len(line) <= 90, (len(line), line)
        self.regions[key] = {"name": name, "at": at, "line": line, "trees": list(trees), "cover": cover, "much": much}

    def border(self, a, b, points, text, kind="hedge", post=None, sign=True):
        """Where region `a` stops and `b` starts, and why: `text` is what you just crossed ("Over the ford").

        kind: "hedge" (clipped and straight), "bank" (a ragged, wandering line of undergrowth) or "none" (something
        already there does the job: a stream, a fence, a wall). Planted ones open wide at every road, with a pair of
        `post`s and a signpost, and again wherever you'd otherwise have a long walk round. Draw borders after the roads
        and the set pieces, before the trees and the packs, and run them into each other or off the map's edge."""
        if kind == "bank":
            points = self._wander(points)
        self.borders.append({"between": (a, b), "points": points, "text": text})
        roads = [[tuple(p) for p in r["points"]] for r in self.roads]
        # Steps along the border, a cell at a time.
        path = []
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            n = max(1, round(math.hypot(bx - ax, by - ay)))
            path += [(ax + (bx - ax) * i / n, ay + (by - ay) * i / n) for i in range(n)]
        path.append(points[-1])
        ways = [i for i, p in enumerate(path) if any(self._to_line(p, r) < 0.8 for r in roads) and self.inside(int(p[0]), int(p[1]), 5)]
        ways = [i for k, i in enumerate(ways) if k == 0 or i - ways[k - 1] > 3]
        if kind != "none":
            land = [i for i, p in enumerate(path) if self.at(round(p[0]), round(p[1])) == OPEN]
            openings, last = list(ways), (land[0] if land else 0)
            for i in land:
                last = max([last] + [w for w in openings if w <= i])
                nxt = min([w for w in openings if w > i] + [land[-1]])
                if i - last >= 17 and nxt - i >= 12:
                    openings.append(i)
            for i, (px, py) in enumerate(path):
                near = min([abs(i - w) for w in openings] + [99])
                if near <= 4:
                    continue
                r = 0.9 if kind == "hedge" else 0.9 + 1.5 * self._noise(px, py, 5)
                for y in range(int(py - r), int(py + r) + 2):
                    for x in range(int(px - r), int(px + r) + 2):
                        c = (x, y)
                        if math.hypot(x - px, y - py) <= r and self.at(x, y) == OPEN and c not in self.keep and c not in self.hold \
                                and not any(self.at(x + i2, y + j2) in self.dressing or self.at(x + i2, y + j2) in self.step_marks for i2, j2 in ROUND):
                            self.g[y][x] = "#"
        for w in ways:
            for k, off in enumerate((-4, 4)):
                x, y = (round(v) for v in path[max(0, min(len(path) - 1, w + off))])
                if post and self.at(x, y) == OPEN and (x, y) not in self.hold and (x, y) not in self.keep:
                    self.dress(post, x, y)
                if sign and k == 0:
                    free = [(x + i, y + j) for i, j in [(2, 2), (-2, 2), (2, -2), (-2, -2), (3, 0), (0, 3)]
                            if self.at(x + i, y + j) == OPEN and (x + i, y + j) not in self.keep]
                    if free:
                        self.dress("t_sign", *free[0])

    def _wander(self, points):
        out = [points[0]]
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            length = math.hypot(bx - ax, by - ay)
            n = max(1, int(length / 6))
            for i in range(1, n):
                x, y = ax + (bx - ax) * i / n, ay + (by - ay) * i / n
                d = (self._noise(x, y, 11) - 0.5) * 7
                out.append((x - (by - ay) / length * d, y + (bx - ax) / length * d))
            out.append((bx, by))
        return out

    @staticmethod
    def _to_line(p, points):
        best = 1e9
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            l2 = (bx - ax) ** 2 + (by - ay) ** 2
            t = 0 if l2 == 0 else max(0, min(1, ((p[0] - ax) * (bx - ax) + (p[1] - ay) * (by - ay)) / l2))
            best = min(best, math.hypot(p[0] - ax - t * (bx - ax), p[1] - ay - t * (by - ay)))
        return best

    def _zones(self):
        """Which region every cell belongs to: each floods out from its `at` until it meets a border."""
        keys = list(self.regions)
        wall = {c for b in self.borders for c in self.line(b["points"], 0.8)}
        zone = {}
        for k in keys:
            at = self.regions[k]["at"]
            assert at not in wall and at not in zone, (self.id, k, "runs into", keys[zone[at]] if at in zone else "a border")
            zone[at] = keys.index(k)
            todo = [at]
            while todo:
                x, y = todo.pop()
                for dx, dy in SIDES:
                    n = (x + dx, y + dy)
                    if self.inside(*n) and n not in zone and n not in wall:
                        zone[n] = zone[at]
                        todo.append(n)
        edge = list(zone)
        while edge:  # The borders themselves go to whichever side is nearer.
            grown = []
            for x, y in edge:
                for dx, dy in SIDES:
                    n = (x + dx, y + dy)
                    if self.inside(*n) and n not in zone:
                        zone[n] = zone[(x, y)]
                        grown.append(n)
            edge = grown
        return zone

    def _settle_regions(self):
        """Ground cover for each region, and the fields that describe them (CampaignMap.places)."""
        keys, zone = list(self.regions), self._zones()
        cells = [[] for _ in keys]
        for (x, y), z in zone.items():
            r = self.regions[keys[z]]
            if self._walkable(x, y):
                cells[z].append((x, y))
                if r["cover"] and self.cover[y][x] == " " and self._noise(x, y, 7) * 0.6 + self._noise(x, y, 3) * 0.4 < 0.2 + 0.6 * r["much"]:
                    if (x, y) not in self.hold:
                        self.cover[y][x] = r["cover"]
        for k, own in zip(keys, cells):
            r = self.regions[k]
            mx, my = sum(c[0] for c in own) / len(own), sum(c[1] for c in own) / len(own)
            middle = min(own, key=lambda c: math.hypot(c[0] - mx, c[1] - my))
            self.places.append({"name": r["name"], "line": r["line"], "at": V(middle), "trees": [N(t) for t in r["trees"]]})
            print("    %-24s %5d cells" % (r["name"], len(own)))
        self.crossings = [{"between": [keys.index(b["between"][0]), keys.index(b["between"][1])], "text": b["text"]} for b in self.borders]
        rows = ["".join(str(zone[(x, y)]) if self.g[y][x] != " " else " " for x in range(self.w)) for y in range(self.h)]
        self._write("maps/%s_places.txt" % self.id, "\n".join(rows) + "\n")

    def hut(self, x, y, w, h, door=None, roof=True, wide=2):
        """A building whose inside is the w x h cells at (x, y). `door`: ("n"|"s"|"e"|"w", offset), or None for shut."""
        self.box(x - 2, y - 2, w + 4, h + 4)
        for j in range(y - 1, y + h + 1):
            for i in range(x - 1, x + w + 1):
                if not (x <= i < x + w and y <= j < y + h) or door is None:
                    self.g[j][i] = "#"
                self.hold.add((i, j))
        for j in range(y - 2, y + h + 2):
            for i in range(x - 2, x + w + 2):
                self.keep.add((i, j))
        if door:
            side, off = door
            for k in range(wide):
                i, j = {"n": (x + off + k, y - 1), "s": (x + off + k, y + h), "w": (x - 1, y + off + k), "e": (x + w, y + off + k)}[side]
                self.g[j][i] = OPEN
        if roof:
            self.huts.append(R((x, y, w, h)))

    def ring(self, x, y, w, h, gates, thick=2):
        """The boss's arena: open cells x, y, w, h inside a wall, with gates [("n"|"s"|"e"|"w", offset)] three wide."""
        for j in range(y - thick, y + h + thick):
            for i in range(x - thick, x + w + thick):
                inner = x <= i < x + w and y <= j < y + h
                self.g[j][i] = OPEN if inner else "#"
                self.hold.add((i, j))
                self.cover[j][i] = " "
                if inner:
                    self.keep.add((i, j))
        for side, off in gates:
            for k in range(3):
                for t in range(1, thick + 3):
                    i, j = {"n": (x + off + k, y - t), "s": (x + off + k, y + h - 1 + t),
                            "w": (x - t, y + off + k), "e": (x + w - 1 + t, y + off + k)}[side]
                    self.g[j][i] = "|" if t == 1 else OPEN
                    self.hold.add((i, j))
                    self.keep.add((i, j))
        self.fields["arena"] = R((x, y, w, h))

    # --- Scattering ---

    def scatter(self, ch, chance, area=None, spacing=3, near_wall=None, where=None):
        """Loose things (trees, grass, stumps) on open ground, at least `spacing` apart. ch may be a sprite name."""
        x0, y0, w, h = area or (0, 0, self.w, self.h)
        mark = ch if len(ch) == 1 else self.mark(self.dressing, N(ch))
        placed = []
        cells = [(x, y) for y in range(y0, y0 + h) for x in range(x0, x0 + w)]
        self.rng.shuffle(cells)
        for x, y in cells:
            if self.at(x, y) != OPEN or (x, y) in self.keep or self.rng.random() > chance:
                continue
            if any(self.at(x + dx, y + dy) not in OPEN + '"' for dx, dy in ROUND) and mark != '"':
                continue
            if where and not where(x, y):
                continue
            if any(max(abs(x - a), abs(y - b)) < spacing for a, b in placed):
                continue
            self.g[y][x] = mark
            placed.append((x, y))
        return placed

    def groves(self, count, radius=(6, 11), area=None, thin=9):
        """Woodland: trees stand together in groves, with glades between them and the odd one on its own."""
        x0, y0, w, h = area or (0, 0, self.w, self.h)
        middles = []
        for _ in range(count * 30):
            if len(middles) == count:
                break
            x, y, r = self.rng.randrange(x0, x0 + w), self.rng.randrange(y0, y0 + h), self.rng.uniform(*radius)
            if self.at(x, y) == OPEN and all(math.hypot(x - a, y - b) > (r + s) * 0.8 for a, b, s in middles):
                middles.append((x, y, r))
        for x, y, r in middles:
            self.patch(x, y, r, r, "l", 0.4)
        self.scatter("^", 0.75, area, 3, where=lambda x, y: any(math.hypot(x - a, y - b) < r for a, b, r in middles))
        self.scatter("^", 0.25, area, thin, where=lambda x, y: all(math.hypot(x - a, y - b) > r + 3 for a, b, r in middles))

    def grass(self, cx, cy, rx, ry):
        """A clump of tall grass: cover you can hide in, so only a little of it."""
        for x, y in self._cells_blob(cx, cy, rx, ry, 0.5):
            if self.at(x, y) == OPEN and (x, y) not in self.keep:
                self.g[y][x] = '"'

    def thickets(self, n, small=3, big=7, area=None, apart=13):
        """Clumps of undergrowth with trees on top, to walk round: they break up a wood without boxing it in."""
        x0, y0, w, h = area or (10, 10, self.w - 20, self.h - 20)
        placed = []
        for _ in range(4000):
            if len(placed) == n:
                return
            x, y = self.rng.randrange(x0, x0 + w), self.rng.randrange(y0, y0 + h)
            r = self.rng.uniform(small, big)
            if any(math.hypot(x - a, y - b) < apart for a, b in placed):
                continue
            if any((x + i, y + j) in self.keep or (x + i, y + j) in self.hold or self.at(x + i, y + j) not in ".#"
                   for i in range(-int(r) - 2, int(r) + 3) for j in range(-int(r) - 2, int(r) + 3)):
                continue
            self.blob(x, y, r, r * self.rng.uniform(0.6, 1.1), "#", 0.45)
            placed.append((x, y))

    def chest(self, *spots):
        """A chest near each spot, tucked against whatever is there."""
        for x, y in spots:
            near = [(i, j) for j in range(y - 9, y + 10) for i in range(x - 9, x + 10) if self.at(i, j) == OPEN and (i, j) not in self.keep]
            c = min(near, key=lambda q: abs(q[0] - x) + abs(q[1] - y) - 3 * any(self.at(q[0] + a, q[1] + b) == "#" for a, b in SIDES))
            self.put(c[0], c[1], "C")

    def clear(self, x, y, w, h):
        """Bare floor kept bare: a puzzle's."""
        for j in range(y, y + h):
            for i in range(x, x + w):
                self.keep.add((i, j))
                self.bare.add((i, j))
                if (i, j) not in self.hold:
                    self.g[j][i] = OPEN

    def pond(self, cx, cy, rx, ry, rough=0.35):
        """Still water, on a set whose pits are dry."""
        self.blob(cx, cy, rx, ry, "~", rough)
        self.fields.setdefault("ponds", []).append(R((int(cx - rx * 1.7), int(cy - ry * 1.7), int(rx * 3.4), int(ry * 3.4))))

    def trees_in(self, area, chance=0.2, spacing=3, ch="^"):
        return self.scatter(ch, chance, area, spacing)

    def rows_of(self, ch, x, y, w, h, dx=4, dy=4):
        """An orchard or an avenue: planted in lines."""
        for j in range(y, y + h, dy):
            for i in range(x, x + w, dx):
                if self.at(i, j) == OPEN and (i, j) not in self.keep:
                    self.g[j][i] = ch

    # --- Only what the story uses ---

    def _stops(self, names):
        """Cells of the start, each named quest step (every part of it) or legend letter, in order, and the exit."""
        out = []
        for name in ["S"] + list(names) + ["X"]:
            letters = [k for k, v in self.step_marks.items() if v.split("#")[0].split("@")[0] == name] or [name]
            found = [(x, y) for ch in letters for y in range(self.h) for x in range(self.w) if self.g[y][x] == ch]
            assert found, (self.id, "no", name, "on the map")
            out += found
        return out

    def _way(self, a, b):
        came, todo = {a: None}, [a]
        for c in todo:
            if c == b:
                break
            for dx, dy in ROUND:
                n = (c[0] + dx, c[1] + dy)
                if n not in came and all(self._walkable(*q) for q in [n, (n[0], c[1]), (c[0], n[1])]):
                    came[n] = c
                    todo.append(n)
        assert b in came, (self.id, "no way from", a, "to", b)
        out = [b]
        while came[out[-1]]:
            out.append(came[out[-1]])
        return out

    def trim(self, *story, reach=20):
        """Grow wood over the ground the story never comes near: nothing on a map is there for no reason (docs/HOUSE_RULES.md).

        `story`: the quest's steps in order, or legend letters (n, B). Call it once the roads, buildings and steps are
        in, before borders, trees and packs. `test_campaign_map` measures the same thing on the finished map."""
        stops, near = self._stops(story), set()
        disc = [(i, j, math.hypot(i, j)) for i in range(-reach - 3, reach + 4) for j in range(-reach - 3, reach + 4)]
        for x, y in {c for a, b in zip(stops, stops[1:]) for c in self._way(a, b)}:
            for i, j, d in disc:
                c = (x + i, y + j)
                if c not in near and self.inside(*c) and d <= reach - 3 + 6 * self._noise(c[0], c[1], 6):
                    near.add(c)
        for y in range(self.h):
            for x in range(self.w):
                if (x, y) not in near and (x, y) not in self.hold and self._walkable(x, y):
                    self.g[y][x] = "#"

    def _crop(self):
        """Cut away wide empty margins, and move everything that was given in map cells along with them."""
        used = [(x, y) for y in range(self.h) for x in range(self.w) if self.g[y][x] != " "]
        x0, y0 = min(c[0] for c in used), min(c[1] for c in used)
        x1, y1 = max(c[0] for c in used) + 1, max(c[1] for c in used) + 1
        x0, y0 = x0 if x0 >= 8 else 0, y0 if y0 >= 8 else 0
        x1, y1 = x1 if self.w - x1 >= 8 else self.w, y1 if self.h - y1 >= 8 else self.h
        if (x0, y0, x1, y1) == (0, 0, self.w, self.h):
            return
        self.g = [row[x0:x1] for row in self.g[y0:y1]]
        self.cover = [row[x0:x1] for row in self.cover[y0:y1]]
        self.w, self.h = x1 - x0, y1 - y0

        def moved(v):
            if isinstance(v, V):
                return V((v[0] - x0, v[1] - y0))
            if isinstance(v, R):
                return R((v[0] - x0, v[1] - y0, v[2], v[3]))
            if isinstance(v, dict):
                return {k: moved(q) for k, q in v.items()}
            return [moved(q) for q in v] if isinstance(v, list) else v
        for name in ["roads", "places", "huts", "boats", "lamps", "spots", "fields"]:
            setattr(self, name, moved(getattr(self, name)))
        self.hold = {(x - x0, y - y0) for x, y in self.hold}
        for b in self.borders:
            b["points"] = [(x - x0, y - y0) for x, y in b["points"]]
        for r in self.regions.values():
            r["at"] = (r["at"][0] - x0, r["at"][1] - y0)

    def _build_terraces(self):
        """A city map (`city`): the solid ground between its streets is built on, in blocks of houses 3 to 8 cells deep
        (Terrace). First the blocks that front a street, then the rows behind them. Gates and exits keep their wall."""
        free = [[self.at(x, y) in "#" for x in range(self.w)] for y in range(self.h)]
        for x, y, w, h in self.huts:
            for j in range(y - 1, y + h + 1):
                for i in range(x - 1, x + w + 1):
                    free[j][i] = False
        for y in range(self.h):
            for x in range(self.w):
                if self.at(x, y) in "GX|":
                    for j in range(max(0, y - 5), min(self.h, y + 6)):
                        for i in range(max(0, x - 5), min(self.w, x + 6)):
                            free[j][i] = False
        sizes = sorted({s for a in range(4, 19) for b in range(3, 9) for s in [(a, b), (b, a)]}, key=lambda s: (-s[0] * s[1], s))

        def fits(x, y, w, h):
            return free[y][x] and free[y + h - 1][x + w - 1] and all(all(free[j][x:x + w]) for j in range(y, y + h))

        def fronts(x, y, w, h):
            side = [(i, y + h) for i in range(x, x + w)] if w >= h else [(x + w, j) for j in range(y, y + h)]
            return sum(self.at(*c) not in "# " for c in side) >= 0.7 * len(side)
        out = []
        for street in (True, False):
            for w, h in sizes:
                for y in range(1, self.h - h):
                    for x in range(1, self.w - w):
                        if fits(x, y, w, h) and (not street or fronts(x, y, w, h)):
                            out.append(R((x, y, w, h)))
                            for j in range(y, y + h):
                                free[j][x:x + w] = [False] * w
        return out

    # --- Tidying ---

    def _walkable(self, x, y):
        return self.at(x, y) not in "#~O% "

    def _blocked(self, x, y):
        ch = self.at(x, y)
        return ch in SOLID_MARKS or ch in self.dressing

    def _open_from(self, start):
        seen, todo = {start}, [start]
        while todo:
            x, y = todo.pop()
            for dx, dy in SIDES:
                n = (x + dx, y + dy)
                if n not in seen and self._walkable(*n) and not self._blocked(*n):
                    seen.add(n)
                    todo.append(n)
        return seen

    def tidy(self):
        start = next((x, y) for y in range(self.h) for x in range(self.w) if self.g[y][x] == "S")
        # One-cell slots between walls (or water) are too thin once the walls are rounded: open them up.
        for _ in range(4):
            changed = False
            for y in range(4, self.h - 4):
                for x in range(4, self.w - 4):
                    if not self._walkable(x, y) or (x, y) in self.hold:
                        continue
                    for dx, dy in [(1, 0), (0, 1), (1, 1), (1, -1)]:
                        a, b = (x + dx, y + dy), (x - dx, y - dy)
                        if self.at(*a) in "#~" and self.at(*b) in "#~":
                            soft = [c for c in (a, b) if c not in self.hold and self.at(*c) in "#~"]
                            for c in soft[:1]:
                                self.g[c[1]][c[0]] = OPEN
                                changed = True
            if not changed:
                break
        # Specks of wall and water left over from ragged edges.
        specks = []
        for y in range(2, self.h - 2):
            for x in range(2, self.w - 2):
                if self.g[y][x] in "#~" and (x, y) not in self.hold and (self.g[y][x] == "#" or not self.fields.get("river_flow")):
                    if sum(self.at(x + dx, y + dy) == self.g[y][x] for dx, dy in ROUND) <= 1:
                        specks.append((x, y))
        for x, y in specks:
            self.g[y][x] = OPEN
        # Pockets nobody can reach: a tree or a crate in the way goes; what's still shut off is filled in.
        for _ in range(6):
            seen = self._open_from(start)
            shut = [(x, y) for y in range(self.h) for x in range(self.w)
                    if self._walkable(x, y) and not self._blocked(x, y) and (x, y) not in seen]
            if not shut:
                break
            for x, y in shut:
                for dx, dy in SIDES:
                    if self.at(x + dx, y + dy) in ("^", "&") or self.at(x + dx, y + dy) in self.dressing and self.rng.random() < 0.4:
                        self.g[y + dy][x + dx] = OPEN
        seen = self._open_from(start)
        for y in range(self.h):
            for x in range(self.w):
                if self._walkable(x, y) and (x, y) not in seen:
                    if self._blocked(x, y) and any((x + dx, y + dy) in seen for dx, dy in SIDES):
                        continue
                    ch = self.g[y][x]
                    if ch == "o":  # A landmark stands in its own walls.
                        continue
                    assert ch in OPEN + '"' or self._blocked(x, y), (self.id, ch, "is walled in at", x, y)
                    self.g[y][x] = "#"
        # Only a rim of wall round the open ground: past that is nothing at all.
        rim = self.rim
        near = [[False] * self.w for _ in range(self.h)]
        for y in range(self.h):
            for x in range(self.w):
                if self.g[y][x] != "#":
                    for j in range(max(0, y - rim), min(self.h, y + rim + 1)):
                        for i in range(max(0, x - rim), min(self.w, x + rim + 1)):
                            near[j][i] = True
        for y in range(self.h):
            for x in range(self.w):
                if self.g[y][x] == "#" and not near[y][x]:
                    self.g[y][x] = " "

    # --- Writing ---

    def count(self, chars):
        return sum(ch in chars for row in self.g for ch in row)

    def save(self, **fields):
        self.tidy()
        self._crop()
        self.crossings = []
        if self.regions:
            self._settle_regions()
        terraces = self._build_terraces() if fields.pop("city", False) else []
        marks = {ch for row in self.g for ch in row}
        self.dressing = {k: v for k, v in self.dressing.items() if k in marks}
        f = {"id": N(self.id), "rows_file": "res://data/campaign/maps/%s.txt" % self.id}
        f.update(self.fields)
        f.update(fields)
        f["dressing"] = self.dressing
        if self.step_marks:
            f["step_marks"] = self.step_marks
        if any(ch != " " for row in self.cover for ch in row):
            f["ground_file"] = "res://data/campaign/maps/%s_ground.txt" % self.id
            self._write("maps/%s_ground.txt" % self.id, "\n".join("".join(r) for r in self.cover) + "\n")
        if self.regions:
            f["places_file"] = "res://data/campaign/maps/%s_places.txt" % self.id
        self._write("maps/%s.txt" % self.id, "\n".join("".join(r) for r in self.g) + "\n")
        typed = {"huts": ("Rect2i", self.huts), "terraces": ("Rect2i", terraces), "ponds": ("Rect2i", f.pop("ponds", [])), "roads": ("Dictionary", self.roads), "boats": ("Dictionary", self.boats), "unlit_lamps": ("Dictionary", self.lamps), "places": ("Dictionary", self.places),
                 "crossings": ("Dictionary", self.crossings), "spots": ("Dictionary", self.spots)}
        for key, kind in [("gates", "StringName"), ("sides", "StringName"), ("unlocks", "StringName"), ("trees", "StringName"), ("orchard", "StringName"),
                          ("folk", "Dictionary"), ("recordings", "Dictionary")]:
            if key in f:
                names = [N(x) if kind == "StringName" else x for x in f.pop(key)]
                typed[key] = (kind, names)
        for key in ["biome", "next_map", "side_of", "boss", "music", "landmark", "tile_art", "gate_style"]:
            if key in f:
                f[key] = N(f[key])
        lines = ['[gd_resource type="Resource" script_class="CampaignMap" load_steps=2 format=3]', "",
                 '[ext_resource type="Script" path="res://data/definitions/campaign_map.gd" id="1_cmap"]', "",
                 "[resource]", 'script = ExtResource("1_cmap")']
        lines += ["%s = %s" % (k, gd(v)) for k, v in f.items()]
        lines += ["%s = Array[%s](%s)" % (k, kind, gd(v)) for k, (kind, v) in typed.items() if v]
        self._write("%s.tres" % self.id, "\n".join(lines) + "\n")
        print("%-16s %dx%d  %d enemies  %d open cells  %d trees" % (self.id, self.w, self.h, self.count(ENEMIES),
              sum(self._walkable(x, y) for y in range(self.h) for x in range(self.w)), self.count("^&")))

    @staticmethod
    def _write(name, text):
        with open(os.path.join(OUT, name), "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
