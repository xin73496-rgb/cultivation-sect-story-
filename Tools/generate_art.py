"""Original, deterministic pixel art. Run with Python 3 and Pillow from any directory."""
from pathlib import Path
from math import sin, cos, pi
from random import Random
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / "Assets"
INK = "#172f34"
GOLD = "#e7bd70"
TEAL = "#69b7a1"

def rgba(w, h):
    im = Image.new("RGBA", (w, h))
    return im, ImageDraw.Draw(im)

def save(im, category, name):
    im.save(ROOT / category / f"{name}.png", optimize=True)

def shade(hex_color, amount):
    digits = hex_color.lstrip("#")
    return tuple(max(0, min(255, int(digits[i:i + 2], 16) + amount)) for i in (0, 2, 4))

def tile(kind, index):
    rng = Random(970 * index + sum(map(ord, kind)))
    im, d = rgba(64, 32)
    mask = Image.new("L", im.size)
    ImageDraw.Draw(mask).polygon([(32, 0), (63, 15), (32, 31), (0, 15)], fill=255)
    bases = {"grass": "#7ba552", "dirt": "#b49b66", "water": "#40898c",
             "road": "#6e8d70", "rock": "#83a16a", "tree": "#638f4f"}
    base = bases[kind]
    if kind == "grass":
        base = ("#80aa57", "#73a052", "#85a957")[index % 3]
    d.rectangle((0, 0, 63, 31), fill=shade(base, rng.randint(-5, 4)))
    for _ in range(84):
        x, y = rng.randrange(64), rng.randrange(32)
        d.line((x, y, x + rng.choice((0, 1, 2, 3)), y),
               fill=shade(base, rng.choice((-11, -7, 6, 12, 19))))
    if kind == "water":
        for _ in range(12):
            x, y = rng.randrange(64), rng.randrange(2, 31)
            d.line((x, y, x + rng.randrange(3, 12), y), fill=rng.choice(("#50969b", "#65a5a4", "#396d80")), width=1)
        d.line((3, 15, 31, 30, 61, 15), fill="#579392")
    elif kind == "road":
        for y in range(4):
            for x in range(4):
                cx = 32 + (x - y) * 7
                cy = 5 + (x + y) * 3.5
                color = rng.choice(("#a8a58b", "#9b9d87", "#b6b29b", "#939880"))
                d.polygon([(cx, cy - 3), (cx + 6, cy), (cx, cy + 3), (cx - 6, cy)], fill=color)
                d.line((cx - 5, cy, cx, cy - 2, cx + 4, cy), fill=shade(color, 16))
    elif kind in ("grass", "tree", "rock"):
        for _ in range(7):
            x, y = rng.randrange(12, 53), rng.randrange(7, 25)
            d.line((x, y, x - 1, y - 2), fill="#416d47")
            d.point((x + 1, y - 1), fill="#b1bd72")
        if index == 2:
            for x, y in ((21, 16), (24, 19), (42, 13), (39, 18)):
                d.point((x, y), fill="#dcba83")
                d.point((x, y + 1), fill="#598151")
    else:
        for _ in range(8):
            x, y = rng.randrange(64), rng.randrange(32)
            d.line((x, y, x + 2, y + 1), fill="#8f7f59")
    im.putalpha(mask)
    return im

def cliff(side):
    im, d = rgba(64, 60)
    points = [(0, 0), (32, 16), (32, 53), (20, 46), (9, 39), (0, 29)]
    if side == "right":
        points = [(63 - x, y) for x, y in points]
    d.polygon(points, fill="#536858" if side == "left" else "#415e55")
    rng = Random(23 if side == "left" else 18)
    for x in range(32):
        top = x // 2
        for _ in range(4):
            y = top + rng.randrange(3, 25)
            xx = x if side == "left" else 63 - x
            d.line((xx, y, xx, y + rng.randrange(1, 8)), fill=rng.choice(("#475d52", "#5c7160", "#768268")))
        d.point((x if side == "left" else 63 - x, top), fill="#80915e")
    return im

def tree(index):
    im, d = rgba(62, 79)
    rng = Random(930 + index)
    d.ellipse((10, 65, 52, 77), fill=(27, 52, 46, 105))
    d.polygon([(24, 70), (30, 62), (31, 30), (35, 30), (34, 65), (40, 71), (34, 73)], fill="#654934")
    d.line((31, 68, 32, 41), fill="#a07b4d", width=2)
    colors = [
        ("#254940", "#366550", "#50815a", "#70a471", "#97b677"),
        ("#244f4c", "#326964", "#448775", "#69a790", "#90bd9b"),
        ("#3a4d3e", "#556847", "#7a8c54", "#9aa55d", "#bdb774"),
    ][index]
    if index == 1:
        clusters = [(29, 20, 24, 11), (17, 32, 16, 9), (43, 31, 18, 11), (29, 46, 25, 13), (41, 49, 17, 10)]
    else:
        clusters = [(31, 15, 13, 13), (24, 28, 16, 11), (37, 31, 20, 10), (19, 43, 17, 9),
                    (41, 44, 17, 9), (26, 54, 24, 11)]
    for cx, cy, w, h in clusters:
        points = [(cx-w, cy+3), (cx-w+4, cy-4), (cx-4, cy-h),
                  (cx+4, cy-h-2), (cx+w-5, cy-4), (cx+w, cy+3), (cx+w-8, cy+h), (cx-w+5, cy+h-1)]
        d.polygon(points, fill=colors[0])
        d.polygon([(cx-w+3, cy+1), (cx-7, cy-h+3), (cx+2, cy-h),
                   (cx+w-4, cy), (cx+w-11, cy+h-2), (cx-w+8, cy+h-2)], fill=colors[1])
        for _ in range(13):
            x = cx + rng.randrange(-w + 6, w - 5)
            y = cy + rng.randrange(-h // 2, h // 2 + 1)
            d.line((x, y, x + rng.randrange(1, 6), y - 1), fill=rng.choice(colors[2:]))
    return im

def boulder(index):
    im, d = rgba(55, 55)
    d.ellipse((3, 41, 52, 53), fill=(30, 54, 45, 100))
    height = 17 + index * 3
    d.polygon([(3, 40), (9, height+7), (24, height), (42, height+7), (49, 43), (30, 51)], fill="#435851")
    d.polygon([(10, height+7), (24, height), (41, height+7), (33, height+19), (16, height+17)], fill="#98a49a")
    d.polygon([(10, height+8), (16, height+17), (33, height+19), (29, 48), (6, 41)], fill="#758b7e")
    d.polygon([(42, height+9), (47, 42), (30, 49), (34, height+20)], fill="#5d756c")
    d.line([(13, height+8), (23, height+3), (34, height+7)], fill="#bec3a5", width=2)
    d.line([(17, height+18), (20, height+26), (16, 42)], fill="#596d63")
    d.line([(29, height+17), (34, height+15), (38, height+16)], fill="#6c895e", width=2)
    return im

class Structure:
    def __init__(self, n):
        self.n = n
        self.w = 64 * n + 28
        self.im, self.d = rgba(self.w, 150 if n >= 2 else 102)
        self.foot = self.im.height - 6

    def p(self, x, y, z=0):
        return round(self.w / 2 + (x-y) * 32), round(self.foot + (x+y-2*self.n)*16 - z)

    def poly(self, points, fill, outline=None):
        self.d.polygon([self.p(*pt) for pt in points], fill=fill, outline=outline)

    def line(self, points, fill, width=1):
        self.d.line([self.p(*pt) for pt in points], fill=fill, width=width)

    def floor(self, x, y, w, h, z, color):
        self.poly([(x, y, z), (x+w, y, z), (x+w, y+h, z), (x, y+h, z)], color)

    def prism(self, x, y, w, h, z, rise, top, face, side, outline=None):
        top_z = z + rise
        self.poly([(x+w, y, z), (x+w, y+h, z), (x+w, y+h, top_z), (x+w, y, top_z)], side, outline)
        self.poly([(x, y+h, z), (x+w, y+h, z), (x+w, y+h, top_z), (x, y+h, top_z)], face, outline)
        self.poly([(x, y, top_z), (x+w, y, top_z), (x+w, y+h, top_z), (x, y+h, top_z)], top, outline)

    def terrace(self):
        n = self.n
        self.floor(.05, .05, n-.05, n-.05, 0, (27, 51, 39, 110))
        self.prism(.13, .13, n-.26, n-.26, 0, 5, "#b4ac8b", "#858970", "#676e60", "#525f56")
        self.line([(.18,n-.17,5), (n-.17,n-.17,5), (n-.17,.18,5)], "#d3c9a2", 1)
        r = Random(self.n)
        for _ in range(36):
            x, y = r.uniform(.22,n-.24), r.uniform(.22,n-.24)
            self.line([(x,y,5),(x+.035,y,5)],r.choice(("#ccbb95","#91977b","#a29e81")))
        for i in range(n * 4):
            x = .25 + i * (n-.42) / (n * 4)
            self.line([(x, n-.13, 1), (x, n-.13, 4)], "#697162")
            self.line([(n-.13, x, 1), (n-.13, x, 4)], "#535e54")

    def column(self, x, y, base, height, dark="#703f37", light="#af654c"):
        self.prism(x,y,.10,.10,base,height,"#ddbf8b",light,dark,"#492f2d")
        self.prism(x-.025,y-.025,.15,.15,base,3,"#c4b392","#9b8f71","#726951")

    def window(self, x, y, z, w=.23, h=11, side=False):
        if side:
            self.poly([(x,y,z),(x,y+w,z),(x,y+w,z+h),(x,y,z+h)], "#282f2d", "#9a6649")
            for yy in (y+w*.33, y+w*.66):
                self.line([(x,yy,z+1),(x,yy,z+h-1)],"#d2a16a")
            self.line([(x,y,z+h*.57),(x,y+w,z+h*.57)], "#d2a16a")
        else:
            self.poly([(x,y,z),(x+w,y,z),(x+w,y,z+h),(x,y,z+h)], "#283631", "#925e43")
            for xx in (x+w*.33, x+w*.66):
                self.line([(xx,y,z+1),(xx,y,z+h-1)],"#dfa66d")
            self.line([(x,y,z+h*.57),(x+w,y,z+h*.57)], "#dfa66d")

    def lantern(self, x, y, z, gold=False):
        px, py = self.p(x,y,z)
        self.d.line((px,py-4,px,py+9),fill="#573835",width=1)
        self.d.rectangle((px-3,py,px+3,py+5),fill="#78462f")
        self.d.rectangle((px-2,py+1,px+2,py+4),fill="#e3a95c" if gold else "#dc724e")
        self.d.point((px,py+2),fill="#f1ca7e")

    def roof(self, x, y, w, h, z, rise, palette):
        front, back, ridge, dark, bright = palette
        cols = [x-.15, x+.06, x+w-.06, x+w+.15]
        offset = [4, 0, 0, 4]
        rows = [y-.18, y+.12, y+h*.31, y+h*.5, y+h*.69, y+h-.12, y+h+.20]
        heights = [z+3, z+5, z+rise*.68, z+rise, z+rise*.68, z+5, z+3]
        for j in range(len(rows)-1):
            for i in range(3):
                a, b = cols[i:i+2]
                low, high = offset[i:i+2]
                color = back if j < 3 else front
                if i != 1:
                    color = shade(color, 5 if i == 0 else -9)
                self.poly([(a,rows[j],heights[j]+low),(b,rows[j],heights[j]+high),
                           (b,rows[j+1],heights[j+1]+high),(a,rows[j+1],heights[j+1]+low)],color)
        for j in (0, 1, 2, 4, 5, 6):
            points = [(col,rows[j],heights[j]+off) for col,off in zip(cols,offset)]
            self.line(points, dark if j in (0, 6) else shade(front, 13 if j > 3 else -1), 2 if j == 6 else 1)
        for k in range(max(7, round(w*12))):
            xx = x + (k+.35) * w / max(7, round(w*12))
            self.line([(xx,rows[j],heights[j]) for j in range(3,7)], bright if k%3 == 0 else dark, 1)
        points = [(col,rows[3],heights[3]+off) for col,off in zip(cols,offset)]
        self.line(points,dark,4)
        self.line(points,ridge,2)
        for xx in (cols[0],cols[-1]):
            for j in (0, 3, 6):
                px,py = self.p(xx,rows[j],heights[j]+4)
                self.d.line((px-2,py+2,px,py-2,px+2,py-1),fill=bright,width=2)
        self.poly([(x+w+.04,y+.14,z+3),(x+w+.04,y+h*.50,z+rise-1),
                   (x+w+.04,y+h-.12,z+3)],shade(back,-13),dark)

    def house(self, style):
        palettes = {
            "hall": ("#a47b3e","#6e653a","#e5ba65","#514534","#caa15d"),
            "dorm": ("#48776b","#32605a","#a8b586","#294a46","#77a294"),
            "canteen": ("#a76343","#68493b","#dba665","#513a35","#c38961"),
            "warehouse": ("#507586","#3d5865","#a1adb0","#32454c","#759bad"),
            "alchemy": ("#6b6284","#4e526d","#b5a4b0","#3c3b54","#9a88a0")
        }
        n = self.n
        hall = style == "hall"
        x, y = (.38,.37) if hall else (.32,.28)
        w, h = (2.09,1.88) if hall else (1.34,1.12)
        z = 7
        wall_h = 28 if hall else 24
        facade = "#bc8859" if style == "warehouse" else "#c2a17a"
        self.prism(x,y,w,h,z,wall_h,"#b99c75",facade,"#8f745a","#4c4036")
        self.line([(x,y+h,z+3),(x+w,y+h,z+3),(x+w,y,z+3)],"#6e493c",2)
        for i in range(3):
            self.column(x+i*w/2,y+h-.025,z,wall_h)
        self.column(x+w-.04,y+.05,z,wall_h)
        self.window(x+.19,y+h+.005,z+8)
        self.window(x+w-.43,y+h+.005,z+8)
        self.window(x+w+.005,y+.26,z+8,w=.35,side=True)
        self.window(x+w+.005,y+.75,z+8,w=.25,side=True)
        door_x = x+w*.5-.18
        self.poly([(door_x,y+h+.01,z),(door_x+.37,y+h+.01,z),
                   (door_x+.37,y+h+.01,z+17),(door_x,y+h+.01,z+17)],"#4b3c34","#a66149")
        self.line([(door_x+.185,y+h+.01,z+2),(door_x+.185,y+h+.01,z+16)],"#a8694e")
        self.line([(door_x+.07,y+h+.01,z+7),(door_x+.12,y+h+.01,z+7)],GOLD)
        for i in range(3 if hall else 2):
            self.prism(door_x-.1-i*.05,y+h+.04+i*.10,.56+i*.10,.11,z-3-i*.75,
                       3-i*.64,"#c6b595","#a0977d","#7d7d67")
        self.lantern(x+.12,y+h+.12,z+16,hall)
        self.lantern(x+w-.12,y+h+.12,z+16,hall)
        self.roof(x-.13,y-.13,w+.26,h+.30,z+wall_h-1,17 if hall else 14,palettes[style])

        if hall:
            self.prism(.88,.82,1.31,.81,48,17,"#caa670","#98664c","#754e40")
            self.window(1.34,1.64,50,w=.35,h=9)
            self.roof(.76,.70,1.55,1.12,62,14,palettes[style])
            px,py = self.p(1.5,2.31,31)
            self.d.rectangle((px-14,py-4,px+14,py+4),fill="#4f3a2c",outline="#bd975b")
            self.d.line((px-8,py,px+8,py),fill="#d6b671")
        if style == "warehouse":
            for xx,yy in ((.19,1.51),(.42,1.64),(1.47,1.58)):
                self.prism(xx,yy,.23,.24,5,9,"#bd985a","#987449","#725637","#604c37")
                self.line([(xx+.09,yy+.24,6),(xx+.09,yy+.24,13)],"#d1b374")
        if style in ("canteen","alchemy"):
            self.prism(1.37,.40,.17,.18,36,18,"#c7a484","#8b6f65","#644d4b","#523f3d")
            px,py = self.p(1.47,.49,57)
            for i in range(5):
                self.d.line((px-2+i,py-i*3,px+3+i*2,py-i*3-1),fill=(214,205,180,144-i*19),width=2)
        if style == "dorm":
            self.floor(.25,1.53,.30,.30,5,"#8e7553")
            self.poly([(.28,1.57,5),(.46,1.57,5),(.45,1.70,11),(.30,1.72,13)],"#587651")
        if style == "alchemy":
            px,py = self.p(1.60,1.68,14)
            self.d.polygon([(px-9,py),(px-6,py-5),(px+8,py-5),(px+11,py),(px+8,py+7),(px-5,py+8)],fill="#5c5752",outline=INK)
            self.d.line((px-5,py-4,px+8,py-4),fill="#ad9464",width=2)
            self.d.rectangle((px-2,py+2,px+4,py+4),fill="#e99149")

def herb_field():
    s = Structure(2)
    s.terrace()
    s.prism(.18,.20,1.63,1.57,5,2,"#79634b","#705444","#634f40")
    rng = Random(145)
    for j in range(5):
        y=.3 + j*.29
        s.floor(.25,y,1.48,.17,8,"#9a7650")
        s.line([(.25,y+.17,8),(1.73,y+.17,8)],"#624c3d")
        for i in range(7):
            x = .34 + i*.207
            px,py = s.p(x,y+.075,7)
            h = rng.randint(3,8)
            s.d.line((px,py,px,py-h),fill="#547453",width=2)
            s.d.line((px-3,py-h+1,px+2,py-h+2,px+4,py-h-1),fill=rng.choice(("#b2cf82","#75b68b","#76ac88")),width=2)
            s.d.point((px,py-h-1),fill=rng.choice(("#cf9eaa","#e4c583","#9cd0a0")))
    for x,y in ((.19,.19),(1.81,.20),(.16,1.78),(1.80,1.75)):
        s.column(x,y,5,10,"#5e523f","#a08257")
    s.line([(.20,1.79,10),(1.81,1.79,10),(1.81,.25,10)],"#8f7451",2)
    return s.im

def training():
    s = Structure(3)
    s.terrace()
    s.prism(.35,.35,2.3,2.3,5,6,"#b8865e","#967451","#74654f","#786550")
    for y in range(8):
        s.line([(.4,.43+y*.29,11),(2.59,.43+y*.29,11)],"#aa7957")
    for y in (0.65,1.1,1.55,2.0):
        s.line([(1.48,y,11),(1.60,y+.15,11)],"#c9aa71")
    for x,y in ((.56,.52),(2.24,.52),(.69,1.58),(2.25,1.60)):
        s.column(x,y,11,26)
        s.poly([(x+.09,y,32),(x+.39,y,31),(x+.35,y,22),(x+.10,y,23)],"#b5634e","#71463d")
        s.line([(x+.10,y,31),(x+.36,y,30)],GOLD)
    for x,y in ((1.03,1.4),(1.85,1.91),(1.16,2.16)):
        s.prism(x,y,.12,.12,11,16,"#c4b285","#856b53","#6b5547")
        s.line([(x-.13,y,22),(x+.23,y,22)],"#caa675",3)
        s.lantern(x+.04,y,25)
    return s.im

def formation():
    s = Structure(3)
    s.terrace()
    s.prism(.38,.38,2.25,2.25,5,5,"#7b9484","#626d64","#57665d","#5a665e")
    for r,col in ((1.04,"#576c63"),(.92,"#c8ccb0"),(.81,"#79bfa4"),(.58,"#7cb39d")):
        points = [(1.5+cos(i*pi/24)*r,1.5+sin(i*pi/24)*r,10) for i in range(49)]
        s.line(points,col,2)
    for i in range(8):
        a=i*pi/4
        u,v=1.5+cos(a)*.9,1.5+sin(a)*.9
        s.line([(u-.04,v-.08,10),(u+.07,v+.08,10)],"#ead7a0",2)
        s.line([(1.5+cos(a)*.65,1.5+sin(a)*.65,10),(1.5,1.5,10)],"#557d70")
    for x,y,z in ((1.25,1.25,27),(1.62,1.20,21),(1.55,1.62,20)):
        s.poly([(x-.12,y,12),(x,y-.12,12),(x+.12,y,12),(x+.07,y+.11,12),(x,y,z)],"#6ebea8","#447975")
        s.line([(x,y,z),(x+.07,y+.10,13)],"#c2e6bb",2)
    for x,y in ((.44,.49),(2.36,.51),(.50,2.36),(2.36,2.36)):
        s.column(x,y,5,18,"#587775","#789b8a")
        s.lantern(x+.035,y+.05,25,True)
    return s.im

def lumberyard():
    s = Structure(2)
    s.terrace()
    for x,y in ((.36,.30),(1.44,.30),(.36,.94),(1.44,.94)):
        s.column(x,y,5,23,"#614c3b","#a17f52")
    s.roof(.28,.24,1.32,.86,27,10,("#65775b","#516951","#b6b68d","#3c5347","#8d9c72"))
    for x,y,z in ((.36,1.25,7),(.62,1.25,7),(.51,1.48,12),(1.23,1.50,5),(1.46,1.50,5)):
        s.prism(x,y,.20,.33,z,7,"#977954","#70533c","#896647")
        px,py=s.p(x+.10,y+.34,z+3)
        s.d.ellipse((px-4,py-4,px+4,py+4),fill="#c79c67",outline="#5e4e3e")
        s.d.point((px-1,py),fill="#886848")
    s.line([(1.25,1.02,10),(1.62,1.34,17)],"#bbc1a4",3)
    return s.im

def quarry():
    s = Structure(2)
    s.terrace()
    for x,y in ((.26,.36),(1.27,.36),(.26,.90),(1.27,.90)):
        s.column(x,y,5,17,"#626360","#9d9380")
    s.roof(.24,.32,1.20,.68,22,7,("#7b795f","#535f58","#c5b78b","#4c534d","#9c9675"))
    for x,y,idx in ((.45,1.18,0),(.89,1.29,1),(1.37,1.58,2),(.51,1.63,0)):
        px,py=s.p(x,y,5)
        rock=boulder(idx).resize((30,30),Image.Resampling.NEAREST)
        s.im.alpha_composite(rock,(px-15,py-26))
    s.prism(1.49,1.12,.26,.26,7,7,"#b99665","#877150","#666052")
    return s.im

def stone_lamp(upgraded):
    s = Structure(1)
    s.floor(.20,.20,.60,.60,1,(25,47,40,108))
    s.prism(.27,.27,.46,.46,1,4,"#a9a98b","#838c78","#657269",INK)
    s.prism(.43,.43,.14,.14,5,17,"#afbfa3","#95a58b","#678171")
    s.prism(.34,.34,.32,.32,21,8,"#c8b484","#e3a754" if upgraded else "#d8c276","#845a42")
    s.roof(.28,.28,.44,.44,29,7,("#af8749","#7d684a",GOLD,"#6a5034","#dbb36e") if upgraded
           else ("#7d8875","#535f59","#c4c3a1","#465650","#a8b790"))
    return s.im

def planter(upgraded=False):
    s = Structure(1)
    s.floor(.15,.15,.70,.70,0,(25,47,40,110))
    s.prism(.20,.23,.62,.56,1,5,"#b7ae90","#8b9b83","#67766a","#485f57")
    s.prism(.27,.29,.48,.44,6,7,"#7f7a53","#678886","#4b6d6d","#365455")
    s.line([(.28,.73,11),(.72,.73,11),(.72,.30,11)],"#b1c5a8",2)
    for idx,(x,y) in enumerate(((.38,.38),(.57,.36),(.48,.54),(.62,.58),(.38,.59))):
        px,py=s.p(x,y,13)
        height=6+idx%3*2
        s.d.line((px,py,px+1,py-height),fill="#5a895e",width=2)
        s.d.line((px-3,py-2,px,py-4,px+4,py-5),fill="#94b07b",width=2)
        petals = "#e6bd6d" if upgraded else ("#d39ea6" if idx%2 else "#e7c3a5")
        s.d.rectangle((px-1,py-height-2,px+3,py-height+1),fill=petals)
        s.d.point((px+1,py-height),fill="#fff0ae")
    return s.im

def portrait_sheet(palette, style):
    coat, dark, light, trim = palette
    rows = ("walk_0", "walk_1", "walk_2", "walk_3", "work", "cultivate", "rest", "idle", "plant", "harvest", "eat", "train")
    im, d = rgba(32*4,42*len(rows))
    for row, action in enumerate(rows):
        for frame in range(4):
            x, y = frame*32+16, row*42+35
            direction = row if row < 4 else 0
            walking = row < 4
            facing = 1 if direction in (0,3) else -1
            front = direction < 2
            stride = (0, 2, 0, -2)[frame] if walking else 0
            bob = 1 if walking and frame in (1,3) else 0
            sitting = action in ("cultivate","rest","eat")
            lift = 4 if sitting else 0
            d.ellipse((x-8,y-1,x+9,y+4),fill=(29,47,42,108))
            d.rectangle((x-5,y-5+stride,x-2,y+stride),fill=INK)
            d.rectangle((x+2,y-5-stride,x+5,y-stride),fill=INK)
            if sitting:
                d.ellipse((x-9,y-9,x+9,y),fill=dark,outline=INK)
            d.polygon([(x-4,y-20+bob+lift),(x+4,y-20+bob+lift),(x+8,y-6+bob),
                       (x+4,y-3+bob),(x-5,y-4+bob),(x-8,y-7+bob)],fill=coat,outline=INK)
            d.polygon([(x+1,y-18+bob+lift),(x+5,y-15+bob+lift),(x+6,y-7+bob),
                       (x+2,y-5+bob),(x-1,y-9+bob)],fill=dark)
            d.line((x-5,y-10+bob,x+5,y-10+bob), fill=trim,width=2)
            d.line((x-4,y-18+lift+bob,x+1,y-13+bob),fill=light,width=1)
            arm = 3 if action in ("work","plant","harvest","eat","train") and frame%2 else stride
            d.polygon([(x+4*facing,y-17+bob+lift),(x+9*facing,y-14+bob+lift-arm),
                       (x+9*facing,y-11+bob+lift-arm),(x+4*facing,y-12+bob+lift)],fill=light,outline=dark)
            d.point((x+9*facing,y-13+bob+lift-arm),fill="#e5b98e")
            hx, hy = x+facing, y-24+bob+lift
            hair = ("#293235","#342e32","#313b49","#62443b","#34323b")[style]
            d.polygon([(hx-6,hy-5),(hx-3,hy-9),(hx+3,hy-9),(hx+6,hy-5),
                       (hx+6,hy+4),(hx+2,hy+7),(hx-5,hy+5)],fill=hair,outline="#162729")
            if style in (0,2,4):
                d.rectangle((hx-2,hy-12,hx+2,hy-9),fill=hair,outline=INK)
                d.line((hx-4,hy-8,hx+3,hy-8),fill=trim)
            if style in (1,3):
                d.line((hx-6,hy-4,hx+6,hy-4),fill=trim,width=2)
                d.line((hx-5,hy-3,hx-8,hy+3),fill=dark,width=2)
            if front:
                d.polygon([(hx-3,hy-3),(hx+5,hy-4),(hx+5,hy+3),(hx+2,hy+6),(hx-3,hy+3)],fill="#dfb392")
                d.point((hx+3*facing,hy),fill="#272c30")
                d.point((hx,hy+4),fill="#a96f62")
            else:
                d.line((hx-4,hy-3,hx+2,hy-5),fill=shade(hair,19))
                d.line((hx-3,hy+3,hx+4,hy+4),fill=shade(hair,12))
            if action == "work":
                d.line((x+8,y-15-arm,x+13,y-21-arm),fill="#b1ae8a",width=2)
                d.line((x+11,y-22-arm,x+15,y-19-arm),fill="#885e49",width=2)
            if action == "plant":
                d.line((x+7,y-14-arm,x+12,y-3+arm),fill="#c4a472",width=2)
                d.line((x+10,y-3+arm,x+14,y-3+arm),fill="#e6d6a1")
                d.point((x+12,y-2),fill="#b5e776")
            if action == "harvest":
                d.rectangle((x+7,y-10-arm,x+13,y-6-arm),fill="#bc8748",outline=INK)
                d.line((x+8,y-11-arm,x+12,y-11-arm),fill="#b4d977",width=2)
            if action == "eat":
                d.line((x+6,y-10-arm,x+12,y-10-arm),fill="#e7c78c",width=2)
                d.point((x+10,y-14-arm-frame%2),fill="#ecebc7")
            if action == "train":
                d.line((x+7,y-16-arm,x+14,y-23+arm),fill="#d9d1a9",width=2)
            if action == "idle" and frame == 2:
                d.point((hx+3*facing,hy),fill="#8c633f")
            if action == "cultivate":
                for shift in (-11, 11):
                    yy = y-9-frame
                    d.rectangle((x+shift,yy,x+shift+1,yy+1),fill="#c6de8f")
            if action == "rest":
                d.line((x+8,y-24-frame,x+11,y-24-frame,x+8,y-21-frame,x+11,y-21-frame),fill="#c0d6b7")
    return im

def icon(key):
    im, d = rgba(32, 32)
    if key == "spirit":
        d.polygon([(15,3),(24,9),(26,20),(17,28),(6,22),(6,11)],fill="#65aa9b",outline="#244d4d")
        d.polygon([(15,3),(19,16),(17,28),(6,22),(6,11)],fill="#9bd4af")
        d.line((15,5,19,16,24,10),fill="#d0e9bf",width=2)
        d.line((19,16,17,25),fill="#4d8e84")
    elif key == "wood":
        for y,x in ((18,3),(12,8),(5,6)):
            d.polygon([(x,y+5),(x+17,y),(x+23,y+8),(x+7,y+13)],fill="#9c7150",outline="#513f37")
            d.ellipse((x,y+4,x+9,y+13),fill="#d3aa6f",outline="#664e38")
            d.arc((x+2,y+6,x+7,y+11),25,295,fill="#97754e")
            d.line((x+10,y+7,x+19,y+3),fill="#c39b67",width=2)
    elif key == "stone":
        for x,y,s in ((6,15,15),(17,17,11),(9,5,17)):
            d.polygon([(x,y+5),(x+s//2,y),(x+s,y+4),(x+s-1,y+10),(x+s//2,y+14),(x,y+11)],fill="#8eaba7",outline="#3f6260")
            d.line((x+1,y+5,x+s//2,y+1,x+s-2,y+5),fill="#c8d1b3",width=2)
            d.line((x+s//2,y+13,x+s//2+1,y+7,x+s-1,y+5),fill="#627e7c",width=2)
    elif key == "food":
        for x in (9,14,19,24):
            d.line((14,27,x,7),fill="#9f784f",width=2)
            for y in (6,11,16):
                d.ellipse((x-3,y,x+3,y+7),fill="#d6aa5f",outline="#99794d")
                d.point((x,y+1),fill="#eed38b")
        d.line((8,22,19,24),fill="#be7153",width=3)
    elif key == "herb":
        d.line((15,28,15,8),fill="#a0cc8d",width=3)
        for points in ([(15,19),(5,18),(3,12),(8,12)],[(15,24),(25,22),(28,15),(23,15)],
                       [(16,15),(23,13),(25,6),(19,6)],[(14,15),(8,11),(7,6),(12,6)]):
            d.polygon(points, fill="#7faf77",outline="#467d63")
        d.ellipse((12,3,18,9),fill="#d1a4b1")
        d.point((15,5),fill="#f7e3b1")
    elif key == "pill":
        d.ellipse((7,7,26,27),fill="#a891c0",outline="#53486d",width=2)
        d.arc((10,9,23,22),190,295,fill="#f2d7ce",width=2)
        d.line((11,23,20,25,24,20),fill="#7b6598",width=2)
        d.point((17,5),fill="#f6dfb4")
    elif key == "people":
        for x,y,c in ((11,15,"#79a991"),(22,16,"#b79d72"),(16,13,"#8ab1a5")):
            d.polygon([(x-5,y+10),(x-3,y+1),(x+4,y+1),(x+6,y+10)],fill=c,outline="#41635a")
            d.ellipse((x-4,y-7,x+4,y+1),fill="#d0aa80",outline="#4f5446")
            d.line((x-3,y-6,x+3,y-6),fill="#4e5145",width=2)
    elif key == "build":
        d.polygon([(4,23),(19,8),(23,12),(8,28)],fill="#bc885e",outline="#574537")
        d.polygon([(12,8),(18,3),(28,12),(24,17)],fill="#a8bbb0",outline="#4e6963")
        d.line((15,7,18,5,26,12),fill="#d8d6b9",width=2)
    elif key == "cultivate":
        d.ellipse((3,3,28,28),outline="#6d9c8d",width=2)
        d.arc((7,7,24,24),30,300,fill="#a4c0a1",width=2)
        d.polygon([(16,4),(19,13),(27,16),(19,19),(16,27),(13,19),(5,16),(13,13)],fill="#a9c8a4")
        d.polygon([(16,8),(18,15),(23,16),(17,18),(16,24),(14,17),(9,16),(14,14)],fill="#d3dbab")
    elif key == "storage":
        d.polygon([(3,10),(16,4),(28,10),(28,24),(16,29),(3,24)],fill="#9e7952",outline="#564d3e")
        d.line((4,11,16,16,28,11),fill="#d5b17a",width=2)
        d.line((16,16,16,27),fill="#d5b17a",width=2)
        d.line((7,12,7,24,13,26),fill="#765e43",width=2)
        d.rectangle((17,17,20,21),fill="#d6c899")
    elif key == "trade":
        d.line((5,10,25,10,20,5),fill="#d6b97b",width=3)
        d.line((25,21,6,21,11,26),fill="#8cb6a1",width=3)
        d.line((5,8,5,12),fill="#d6b97b")
    elif key == "sect":
        d.polygon([(2,15),(8,12),(14,5),(18,5),(24,12),(30,15),(16,20)],fill="#c3a560",outline="#665741")
        d.line((4,15,16,16,28,15),fill="#e1c585",width=2)
        d.rectangle((8,18,24,26),fill="#9f7454",outline="#5a4d3f")
        d.rectangle((14,20,18,26),fill="#45473d")
        d.line((6,27,26,27),fill="#bcb99a",width=2)
    elif key == "settings":
        for a in range(8):
            c,s=cos(a*pi/4),sin(a*pi/4)
            d.line((16+c*8,16+s*8,16+c*13,16+s*13),fill="#9cb6ac",width=4)
        d.ellipse((6,6,26,26),fill="#829c92",outline="#b8c4a8",width=2)
        d.ellipse((11,11,21,21),fill="#324e4a",outline="#5c7c70",width=2)
    return im

def landscape():
    w,h=640,360
    im,d=rgba(w,h)
    for y in range(h):
        t = y/h
        d.line((0,y,w,y),fill=(int(150-62*t),int(175-49*t),int(145-30*t),255))
    rng=Random(1162)
    for layer in range(6):
        y_base = 89 + layer*43
        height = 49 + layer*5
        color = [(135,161,125),(123,153,116),(108,143,106),(91,129,97),(77,117,93),(67,104,86)][layer]
        points=[]
        for x in range(0,w+8,4):
            val = max(0, sin(x*(.016+layer*.004)+layer*2.2))**1.55
            height_y = y_base - int(val*height) + int(sin(x*.071+layer*3)*8)
            if layer in (2,3,4):
                height_y += int(37 * max(0, sin((x-130)/390*pi)))
            points.append((x,height_y))
        d.polygon(points+[(w,h),(0,h)],fill=color)
        d.line(points, fill=tuple(min(i+9,255) for i in color),width=1)
        for _ in range(150):
            x=rng.randint(0,w-1)
            y=points[x//4][1]+rng.randint(0,42)
            tint=rng.choice((-4,-2,4,6))
            d.line((x,y,x+rng.randint(2,13),y),fill=tuple(i+tint for i in color))
    fog=Image.new("RGBA",(w,h))
    brush=ImageDraw.Draw(fog)
    for _ in range(95):
        x,y=rng.randrange(w),rng.randrange(62,h)
        brush.line((x,y,x+rng.randrange(18,135),y),fill=(183,192,152,rng.randrange(9,39)))
    return Image.alpha_composite(im,fog)

def main():
    for cat in ("Terrain","Buildings","Characters","Icons","UI"):
        (ROOT/cat).mkdir(parents=True,exist_ok=True)
    for kind in ("grass","tree","rock","dirt","road","water"):
        for i in range(3):
            save(tile(kind,i),"Terrain",f"{kind}_{i}")
    for i in range(3):
        save(tree(i),"Terrain",f"canopy_{i}")
        save(boulder(i),"Terrain",f"boulder_{i}")
    for side in ("left","right"):
        save(cliff(side),"Terrain",f"cliff_{side}")
    builds={}
    for kind in ("hall","dorm","canteen","warehouse","alchemy"):
        s=Structure(3 if kind=="hall" else 2)
        s.terrace()
        s.house(kind)
        builds[kind]=s.im
    builds.update(herb_field=herb_field(),training=training(),formation=formation(),quarry=quarry(),
                  lumberyard=lumberyard(),lantern=stone_lamp(False),planter=planter(),road=tile("road",1))
    for key,im in builds.items():
        save(im,"Buildings",key)
        crop=im.crop(im.getbbox())
        crop.thumbnail((42,35),Image.Resampling.NEAREST)
        tile_im,_=rgba(44,38)
        tile_im.alpha_composite(crop,((44-crop.width)//2,38-crop.height))
        save(tile_im,"Icons",f"building_{key}")
    save(stone_lamp(True),"Buildings","lantern_2")
    save(planter(True),"Buildings","planter_2")
    save(tile("road",2),"Buildings","road_2")
    for i,(key,palette) in enumerate((
        ("qinghe",("#6e9976","#456a57","#a6bf8d","#e2c785")),
        ("changfeng",("#ae8060","#775744","#cf9d74","#dfce9c")),
        ("yunxiu",("#779dad","#4d6c83","#a2c1bf","#d2d0b4")),
        ("xiaoshi",("#8d8d68","#5f664c","#b2af83","#c8ac79")),
        ("mingshuang",("#a76b6d","#6c4f5e","#c98683","#dbc083")),
    )):
        sheet=portrait_sheet(palette,i)
        save(sheet,"Characters",key)
        save(sheet.crop((0,7*42,32,8*42)),"Icons",f"portrait_{key}")
    for key in ("spirit","wood","stone","food","herb","pill","people","build","cultivate","storage","trade","sect","settings"):
        save(icon(key),"Icons",key)
    save(landscape(),"UI","mountain_mist")
    save(icon("sect"),"UI","app_icon")

if __name__=="__main__":
    main()
