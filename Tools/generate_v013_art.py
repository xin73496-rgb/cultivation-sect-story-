"""Generate Yunqi Valley's original V0.1.3 pixel art with Python 3 and Pillow."""
import json
from math import cos, pi, sin
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

from generate_art import INK, ROOT, Structure, icon, rgba, save, shade, stone_lamp, planter
from generate_v013_people import ACTIONS, FRAME, FRAMES, OUTFITS, portrait, sprite_sheet, sound_assets

GOLD = "#f4cd77"
SHADOW = "#254a48"
PAPER = "#f1dfaf"
ROOFS = {
    "hall": ("#d39b45", "#97643a", "#ffe595", "#805835", "#f1b757"),
    "dorm": ("#559a84", "#386859", "#b9ddb1", "#315647", "#86bc9d"),
    "alchemy": ("#8975a2", "#574c75", "#d9b9ca", "#413b5d", "#b294bf"),
    "canteen": ("#be6247", "#874639", "#fac47c", "#713c33", "#e68a5b"),
    "warehouse": ("#638699", "#415c75", "#bbcfd1", "#395263", "#91b0b4"),
    "lumberyard": ("#72915c", "#4c6c50", "#d0d295", "#3d5c4b", "#a9b57b"),
}


def ground(kind, variant):
    rng = Random(9601 + variant * 183 + sum(map(ord, kind)))
    im, d = rgba(64, 32)
    mask = Image.new("L", im.size)
    ImageDraw.Draw(mask).polygon([(32, 0), (63, 15), (32, 31), (0, 15)], fill=255)
    base = {
        "grass": ("#8bb36a", "#87b069", "#8eb572"),
        "tree": ("#76a465", "#7aa45c", "#7ba767"),
        "rock": ("#8eaa75", "#8baa73", "#8ba678"),
        "dirt": ("#c3a77c", "#be9d72", "#c8ae87"),
        "road": ("#75887a", "#7f9181", "#6b877d"),
        "water": ("#47958a", "#4a9a91", "#4b9b91"),
    }[kind][variant]
    d.rectangle((0, 0, 63, 31), fill=base)
    for _ in range(43):
        x, y = rng.randrange(64), rng.randrange(32)
        d.line((x, y, x + rng.randrange(1, 5), y), fill=shade(base, rng.choice((-9, -6, 5, 9))))
    if kind in ("grass", "rock", "tree"):
        for _ in range(10):
            x, y = rng.randrange(9, 54), rng.randrange(6, 27)
            d.line([(x - 2, y - 2), (x, y), (x + 1, y - 3)], fill="#699558")
            d.point((x + 2, y - 2), fill="#b2ca79")
        for x, y in ((19, 14), (43, 19)) if variant == 2 else ((28, 21),):
            d.line((x, y, x, y - 3), fill="#689156")
            d.point((x - 1, y - 3), fill="#f2d596" if variant == 2 else "#e4d5a6")
            if variant == 2:
                d.point((x + 1, y - 4), fill="#efb097")
    elif kind == "water":
        for _ in range(10):
            x, y = rng.randrange(64), rng.randrange(3, 30)
            d.line((x, y, min(63, x + rng.randrange(4, 15)), y), fill=rng.choice(("#5da99e", "#69b5a5", "#468c89")))
    elif kind == "road":
        for i in range(4):
            for j in range(3):
                x, y = 32 + (i - 1.5) * 8 - (j - 1) * 10, 16 + (i - 1.5) * 3.8 + (j - 1) * 4.9
                color = rng.choice(("#a6afa0", "#b7bdac", "#a4b5ab", "#99a9a1"))
                d.polygon([(x - 9, y), (x, y - 4), (x + 9, y), (x, y + 4)], fill=color)
                d.line([(x - 7, y), (x, y - 3), (x + 7, y)], fill=shade(color, 18))
                d.line([(x - 7, y + 1), (x, y + 4), (x + 7, y + 1)], fill="#688177")
                if variant == 2 and (i + j) % 3 == 0:
                    d.point((x, y), fill="#d5c093")
    elif kind == "dirt":
        for x, y in ((20, 17), (34, 12), (42, 19), (28, 23)):
            d.line((x, y, x + 3, y + 1), fill="#aa8a68")
            d.point((x, y - 1), fill="#e4bf8d")
    im.putalpha(mask)
    return im


def banks():
    atlas, _ = rgba(256, 32)
    vertices = [(32, 0), (63, 15), (32, 31), (0, 15)]
    for index, a in enumerate(vertices):
        b = vertices[(index + 1) % 4]
        im, d = rgba(64, 32)
        towards = lambda p, n: (round(p[0] + (32 - p[0]) * n), round(p[1] + (16 - p[1]) * n))
        d.polygon([a, b, towards(b, .30), towards(a, .30)], fill="#8eb88b")
        d.line([towards(a, .10), towards(b, .10)], fill="#afbe81")
        d.line([towards(a, .32), towards(b, .32)], fill="#a2d9bb")
        for step in (.15, .31, .68, .85):
            x, y = towards((a[0] + (b[0] - a[0]) * step, a[1] + (b[1] - a[1]) * step), .15)
            d.line((x - 1, y, x, y - 2), fill="#648b61")
            d.point((x + 2, y + 2), fill="#e4e1af")
        atlas.paste(im, (index * 64, 0))
    return atlas


def water_ripples():
    atlas, _ = rgba(256, 32)
    for frame in range(4):
        im, d = rgba(64, 32)
        for index, (x, y, length) in enumerate(((12, 14, 8), (31, 9, 10), (26, 24, 9), (43, 17, 10))):
            drift = (frame + index) % 4
            d.line((x + drift, y, x + drift + length, y), fill=(151, 228, 210, 40 + 20 * drift))
            d.line((x + drift + 4, y - 1, x + drift + length - 2, y - 1), fill=(190, 241, 212, 40))
        atlas.paste(im, (frame * 64, 0))
    return atlas


def canopy(variant):
    im, d = rgba(70, 85)
    r = Random(47 + variant)
    d.ellipse((12, 69, 60, 82), fill=(25, 68, 57, 90))
    d.polygon([(25, 77), (31, 70), (34, 27), (39, 25), (38, 69), (46, 76), (37, 79)], fill="#66563b")
    d.line([(34, 74), (36, 52), (45, 38)], fill="#a18653", width=2)
    colors = [
        ("#345f48", "#508354", "#74aa67", "#a2c47a", "#cee28e"),
        ("#29594f", "#377d65", "#65a67e", "#8ec4a0", "#b6dbb1"),
        ("#52694d", "#74895a", "#96ab67", "#b7c27d", "#e2ce9b"),
    ][variant]
    shapes = ([(35, 15, 21, 11), (28, 29, 24, 12), (43, 36, 24, 13), (24, 49, 19, 11), (46, 53, 22, 11)]
              if variant != 1 else [(35, 13, 15, 12), (34, 25, 20, 13), (30, 38, 27, 13), (39, 52, 25, 13)])
    for x, y, w, h in shapes:
        d.polygon([(x-w, y+3), (x-w+6, y-5), (x-7, y-h), (x+6, y-h-2), (x+w-5, y-5),
                   (x+w, y+4), (x+w-7, y+h), (x-9, y+h+1), (x-w+4, y+h-1)], fill=colors[0])
        d.polygon([(x-w+4, y), (x-7, y-h+2), (x+7, y-h), (x+w-3, y+3), (x+w-9, y+h-1),
                   (x-7, y+h-2)], fill=colors[1])
        d.polygon([(x-w+7, y-1), (x-8, y-h+3), (x+4, y-h+2), (x+w-8, y-4),
                   (x+7, y+2), (x-8, y+4)], fill=colors[2])
        for _ in range(12):
            px, py = x + r.randint(-w + 9, w - 9), y + r.randint(-h // 2, h // 2)
            d.line((px, py, px + r.randint(1, 5), py), fill=r.choice(colors[2:]))
    return im


def rock(variant):
    im, d = rgba(64, 55)
    d.ellipse((5, 38, 61, 52), fill=(44, 79, 67, 112))
    top = 14 + variant * 2
    d.polygon([(8, 39), (13, top+9), (25, top), (45, top+2), (59, 38), (49, 46), (25, 50)], fill="#4c6d67")
    d.polygon([(13, top+9), (25, top), (44, top+2), (50, top+13), (29, top+17)], fill="#b8c1b5")
    d.polygon([(13, top+9), (29, top+17), (25, 48), (9, 40)], fill="#8ca9a0")
    d.polygon([(29, top+17), (50, top+13), (57, 38), (47, 44), (25, 48)], fill="#658d87")
    d.line([(15, top+9), (25, top+2), (42, top+3)], fill="#d6d9bd", width=2)
    d.line([(38, top+9), (34, top+15), (42, top+21), (40, 43)], fill="#517d7a")
    d.line([(9, 40), (18, 42), (24, 40)], fill="#a4b775", width=2)
    d.line([(36, 47), (44, 43), (51, 43)], fill="#84a078", width=2)
    return im


def edge(side):
    im, d = rgba(64, 49)
    r = Random(15 if side == "left" else 31)
    for x in range(33):
        xx = x if side == "left" else 63 - x
        y = x // 2
        bottom = y + 12 + int(9 * sin(x / 32 * pi)) + r.randrange(6)
        d.line((xx, y, xx, bottom), fill=r.choice(("#809783", "#78907f", "#7b9181")))
        d.line((xx, y, xx, y + 4 + x % 3), fill=r.choice(("#9cb178", "#a7ba84", "#92ae79")))
        d.point((xx, bottom), fill="#69877c")
    return im


class Site(Structure):
    def __init__(self, n):
        super().__init__(n)
        self.im, self.d = rgba(self.w, 183 if n > 1 else 102)
        self.foot = self.im.height - 6

    def terrace(self, style, rank):
        n = self.n
        dark, light, stone = {
            "garden": ("#617a56", "#d0bf89", "#b29b72"),
            "court": ("#647e72", "#dfd0a3", "#bdbea4"),
            "workshop": ("#746958", "#d1b888", "#ac9b79"),
        }[style]
        self.floor(.03, .06, n-.03, n-.06, 0, (39, 77, 58, 95))
        self.prism(.13, .13, n-.26, n-.26, 0, 6, stone, shade(stone, -29), dark, "#52695b")
        self.line([(.15, n-.14, 6), (n-.14, n-.14, 6), (n-.14, .15, 6)], light, 2)
        for idx in range(n * 5):
            a = .21 + idx * (n-.41) / (n * 5)
            self.line([(a, n-.13, 1), (a, n-.13, 5)], shade(stone, -47))
            self.line([(n-.13, a, 1), (n-.13, a, 5)], dark)
        for idx in range(n * 3):
            a = .29 + idx * (n-.56) / max(1, n*3-1)
            self.line([(a, n-.32, 7), (a+.05, n-.32, 7)], light)
        for idx in range(rank - 1):
            x, y = self.p(.57 + idx * .19, n-.16, 6)
            self.d.polygon([(x-2, y), (x, y-3), (x+3, y-1), (x, y+1)], fill=GOLD)

    def gable(self, x, y, w, h, z, height, rise, colors, shape="narrow"):
        plinth = "#c5b495"
        self.prism(x, y, w, h, z, height, plinth, "#dfc598", "#ae987c", SHADOW)
        y_front = y + h
        self.line([(x,y_front,z+3),(x+w,y_front,z+3),(x+w,y,z+3)], "#906b52", 2)
        for px in (x, x+w*.48, x+w-.08):
            self.column(px,y_front-.025,z,height,"#6d4d46","#bc7654")
        for px in (x+w*.10, x+w*.78):
            self.window(px,y_front+.012,z+7,w=w*.16,h=max(6,height*.45))
        for py in (y+.15, y+h*.56):
            self.window(x+w+.003,py,z+7,w=.20,h=max(6,height*.39),side=True)
        dx = x + w*.32
        self.poly([(dx,y_front+.02,z),(dx+w*.34,y_front+.02,z),(dx+w*.34,y_front+.02,z+height*.68),
                   (dx,y_front+.02,z+height*.68)], "#564039", "#ab805b")
        self.line([(dx+w*.17,y_front+.021,z+1),(dx+w*.17,y_front+.021,z+height*.65)], "#a67d55")
        if shape == "counter":
            self.prism(dx-.05,y_front+.025,w*.47,.09,z+7,4,"#e0b676","#a8734e","#81553b")
        elif shape == "barn":
            self.line([(dx+.02,y_front+.02,z+2),(dx+w*.32,y_front+.02,z+height*.62)], "#c99c60", 2)
            self.line([(dx+w*.32,y_front+.02,z+2),(dx+.02,y_front+.02,z+height*.62)], "#b08458", 2)
        self.roof(x-.08,y-.08,w+.17,h+.17,z+height-1,rise,colors)

    def jar(self, x, y, z, color="#b0745b", size=1):
        px, py = self.p(x, y, z)
        w = int(5 * size)
        h = int(8 * size)
        self.d.ellipse((px-w,py-h,px+w,py+1),fill=color,outline=INK)
        self.d.line((px-w//2,py-h+2,px+w//2,py-h+2),fill=PAPER)
        self.d.line((px-w+2,py-2,px-w+2,py-h+3),fill=shade(color,30))
        self.d.line((px-w+1,py-5,px+w-1,py-5),fill=shade(color,-21))


def hall(rank):
    s = Site(3)
    s.terrace("court",rank)
    s.gable(.43,.45,2.05,1.58,7,28+rank,13+rank,ROOFS["hall"])
    for i in range(3):
        s.prism(1.06-i*.07,2.04+i*.13,.80+i*.14,.14,4-i,3,PAPER,"#b79f80","#8c8e78")
    s.prism(.95,.78,1.24,.74,47,16+rank,"#f0d2a0","#e2b780","#9d7254")
    s.window(1.16,1.53,51,w=.55,h=10)
    s.roof(.80,.70,1.56,.99,61+rank,11+rank,ROOFS["hall"])
    for x, y in ((.43,2.30),(2.04,2.27)):
        s.column(x,y,6,12+rank,"#697668","#acb39a")
        s.lantern(x+.04,y+.03,21+rank,True)
    if rank >= 3:
        s.prism(1.28,1.05,.49,.35,75+rank,12,PAPER,"#cda77b","#996d51")
        s.roof(1.19,.96,.66,.51,86+rank,8,ROOFS["hall"])
    if rank >= 4:
        for x, y in ((.34,.62),(2.38,.76)):
            s.column(x,y,7,30+rank)
            s.poly([(x+.10,y,37),(x+.43,y,35),(x+.36,y,23),(x+.10,y,24)],"#ad5848","#793f42")
            s.line([(x+.12,y,35),(x+.39,y,34)],GOLD)
    if rank == 5:
        px, py = s.p(1.52,1.22,104)
        s.d.polygon([(px-4,py),(px,py-6),(px+4,py),(px,py+4)],fill=GOLD,outline="#8f6246")
    px, py = s.p(1.43,2.05,32)
    s.d.rectangle((px-12,py-4,px+12,py+4),fill="#31544b",outline=GOLD)
    s.d.line((px-6,py,px+6,py),fill=PAPER)
    return s.im


def civic(kind, rank):
    s = Site(2)
    s.terrace("court",rank)
    color = ROOFS[kind]
    if kind == "dorm":
        s.gable(.28,.31,1.31,.79,7,20+rank,11+rank,color)
        s.prism(.33,1.19,.53,.34,6,6,"#b3996b","#997653","#785d4b")
        s.line([(.41,1.28,12),(.76,1.28,12)],"#e1c789",2)
        for idx in range(min(rank+1,4)):
            s.jar(.86+idx*.23,1.56,10,"#5d9783",.82)
        if rank >= 2:
            s.column(.22,1.06,6,22)
            s.column(.23,1.74,6,22)
            s.roof(.16,.99,.48,.84,25+rank,7,color)
        if rank >= 4:
            s.gable(.82,.40,.62,.42,35+rank,11,9,color)
    elif kind == "canteen":
        s.gable(.27,.28,1.45,.74,7,20+rank,10+rank,color,"counter")
        for idx in range(2+rank//2):
            s.jar(.42+idx*.27,1.28,13,"#b57f54")
        s.prism(1.44,.54,.18,.21,36+rank,18,"#dbad93","#a37765","#765a53")
        s.prism(1.40,.49,.26,.29,52+rank,4,PAPER,"#ba8974","#855f51")
        s.floor(.31,1.48,1.27,.23,7,"#a98762")
        for i in range(2):
            s.prism(.46+i*.61,1.60,.26,.20,7,4,"#d7a76a","#ae8056","#8b644b")
        for i in range(rank):
            s.lantern(.34+i*.27,1.06,22+rank)
    else:
        s.gable(.23,.25,1.51,1.01,7,25+rank*2,13,color,"barn")
        s.prism(.53,1.29,.76,.15,6,5,"#b5b4a3","#999d8e","#6e8277")
        for idx in range(rank+2):
            x = .36+idx%4*.35
            y = 1.56+idx//4*.16
            s.prism(x,y,.23,.20,6,7+idx%3,"#dcb57a","#ad8658","#846a52","#5e5546")
            s.line([(x+.06,y+.20,7),(x+.06,y+.20,11)],"#ead29b")
        if rank >= 3:
            s.column(1.70,.38,7,30+rank,"#64594a","#9d845b")
            s.line([(1.75,.45,36+rank),(1.75,1.32,36+rank)],"#c6a66e",4)
            s.line([(1.75,1.24,36+rank),(1.75,1.24,17)],"#dfc188")
        if rank >= 5:
            s.roof(.58,.34,.84,.49,49,8,color)
    return s.im


def alchemy(rank):
    s = Site(2)
    s.terrace("court",rank)
    s.gable(.23,.26,1.38,.74,7,22+rank,13+rank,ROOFS["alchemy"])
    s.prism(1.39,.49,.24,.25,36,22+rank,"#c8ada8","#8d7489","#705e78")
    s.prism(1.36,.46,.31,.31,58+rank,3,"#eee0bc","#a68aa3","#6d5c75")
    px, py = s.p(1.20,1.42,15)
    w = 14+rank
    s.d.polygon([(px-w,py),(px-w+5,py-7),(px+w-4,py-7),(px+w,py),(px+w-5,py+9),
                 (px+5,py+9),(px+4,py+13),(px+1,py+13),(px,py+10),(px-w+6,py+10)],fill="#615a6e",outline=INK)
    s.d.line((px-w+4,py-4,px+w-4,py-4),fill="#e2b87a",width=2)
    s.d.line((px-w+5,py+5,px+w-5,py+5),fill="#aa8176",width=2)
    s.d.rectangle((px-5,py,px+5,py+5),fill="#4b3839",outline="#dd9764")
    for i in range(rank):
        s.jar(.32+i*.22,1.70,11,"#a589b6",.7)
    if rank >= 4:
        s.roof(.61,.32,.77,.42,45+rank,8,ROOFS["alchemy"])
    return s.im


def herb(rank, stage=2):
    s = Site(2)
    s.terrace("garden",rank)
    s.prism(.23,.22,1.57,1.57,6,2,"#876b50","#765440","#745a48")
    rows = 4 + int(rank >= 3)
    r = Random(65+rank)
    for j in range(rows):
        y = .33+j*(1.30/rows)
        s.floor(.29,y,1.42,.15,9,"#b08a62")
        s.line([(.28,y+.16,9),(1.72,y+.16,9)],"#755a46")
        for i in range(6 + int(rank >= 4)):
            x = .37+i*(1.22/(5+int(rank >= 4)))
            px, py = s.p(x,y+.075,9)
            height = (3,5,9,4)[stage] + r.randrange(3)
            s.d.line((px,py,px,py-height),fill="#537746",width=2)
            s.d.line((px-2-stage,py-height+2,px+1,py-height+1,px+3,py-height-1),
                     fill=r.choice(("#a9ca71","#77bd83","#b0d291")),width=2)
            if stage == 2:
                s.d.point((px,py-height-2),fill=r.choice(("#f2bcac","#ffd887","#d5e48c")))
    for x,y in ((.20,.19),(1.77,.19),(.20,1.78),(1.77,1.78)):
        s.column(x,y,6,8+rank,"#795d45","#ba945e")
    s.line([(.22,1.79,10),(1.81,1.79,10),(1.81,.23,10)],"#b49267",2)
    if rank >= 2:
        s.line([(.26,.30,11),(.47,.47,11),(1.68,.47,11)], "#78b0a2", 3)
    if rank >= 3:
        for x in (.45,1.47):
            s.column(x,.30,8,20)
        s.line([(.50,.33,27),(1.52,.33,27)],"#c0a170",2)
    if rank >= 4:
        s.jar(.45,1.62,13,"#669e86")
        s.jar(.70,1.66,13,"#749885",.78)
    if rank == 5:
        s.line([(.46,.36,27),(.62,.56,25),(.77,.36,27),(1.06,.55,25),(1.29,.36,27)],"#9eca82",3)
    return s.im


def workshop(kind, rank):
    s = Site(2)
    s.terrace("workshop",rank)
    lumber = kind == "lumberyard"
    if lumber:
        for x,y in ((.30,.26),(1.62,.26),(.30,.79),(1.62,.79)):
            s.column(x,y,6,20+rank,"#685744","#bd965f")
        s.roof(.22,.20,1.54,.71,25+rank,9+rank,ROOFS[kind])
        for i in range(3+rank):
            x, y = .36+(i%4)*.33, 1.20+(i//4)*.36
            s.prism(x,y,.20,.29,6+i%3,6,"#b8885d","#98724f","#785843")
            px,py=s.p(x+.10,y+.30,9+i%3)
            s.d.ellipse((px-5,py-4,px+5,py+3),fill="#e8bd79",outline="#7e5e48")
            s.d.ellipse((px-2,py-2,px+2,py+1),outline="#ae8053")
        for idx in range(rank//2+1):
            s.line([(1.28,.94+idx*.17,12),(1.71,1.10+idx*.17,12)],"#edce8f",2)
        if rank >= 4:
            s.roof(1.15,.92,.52,.73,24,6,ROOFS[kind])
    else:
        s.floor(.22,.26,1.49,1.42,7,"#9baaa0")
        for x,y in ((.30,.30),(1.52,.31),(.30,.93),(1.52,.93)):
            s.column(x,y,6,22+rank*2,"#6f685b","#ae9775")
        s.line([(.24,.30,28+rank*2),(1.70,.30,28+rank*2),(1.70,.96,28+rank*2)],"#d0aa75",5)
        s.line([(1.04,.43,27+rank*2),(1.04,1.10,24+rank*2),(1.04,1.10,9)],"#786d54",2)
        for i in range(rank+2):
            x,y=.39+i%4*.35,1.15+i//4*.34
            px,py=s.p(x,y,7)
            image=rock(i%3).resize((26+i%3*3,24+i%3*2),Image.Resampling.NEAREST)
            s.im.alpha_composite(image,(px-image.width//2,py-image.height+3))
        if rank >= 3:
            s.prism(.43,.63,.53,.38,7,7+rank,"#bbc4b5","#889e96","#667c76")
        if rank >= 5:
            s.roof(.23,.26,1.26,.65,36,7,ROOFS["warehouse"])
    return s.im


def training(rank):
    s = Site(3)
    s.terrace("court",rank)
    s.prism(.37,.36,2.26,2.25,6,5,"#bc9065","#996e50","#7a6554","#715844")
    for index in range(9):
        yy=.42+index*.25
        s.line([(.40,yy,11),(2.58,yy,11)],"#a57a59")
    for x,y in ((.68,.70),(2.03,.70),(.67,1.93),(2.13,1.88)):
        s.poly([(x,y,12),(x+.43,y,12),(x+.43,y+.30,12),(x,y+.30,12)],"#c19a6e","#d2ab73")
        s.column(x+.18,y+.10,12,20+rank,"#87584c","#b7835c")
        s.line([(x+.06,y+.10,24+rank),(x+.34,y+.10,24+rank)],PAPER,3)
    for idx in range(2+rank//2):
        x=.49+idx*.59
        s.column(x,.44,10,25+rank)
        s.poly([(x+.10,.45,35+rank),(x+.48,.47,34+rank),(x+.39,.46,21),(x+.10,.45,24)],"#c26052","#794b4a")
        s.line([(x+.11,.45,33+rank),(x+.41,.45,32+rank)],GOLD)
    if rank >= 3:
        s.line([(.38,2.27,19),(.38,2.59,19),(2.40,2.59,19)],"#b29167",2)
    if rank >= 4:
        s.roof(.89,.28,1.14,.49,35+rank,8,ROOFS["canteen"])
    return s.im


def formation(rank):
    s = Site(3)
    s.terrace("court",rank)
    s.prism(.43,.43,2.14,2.14,6,5,"#7e9c93","#647f78","#546c6c")
    for radius, color in ((.99,"#506f71"),(.92,"#c6dec0"),(.75,"#86d8bf"),(.57,"#a3ddba"),(.35,"#a7c5b1")):
        points=[(1.5+cos(angle*pi/24)*radius,1.5+sin(angle*pi/24)*radius,12) for angle in range(49)]
        s.line(points,color,2)
    for idx in range(4+rank):
        angle=idx*2*pi/(4+rank)
        x,y=1.50+cos(angle)*.82,1.50+sin(angle)*.82
        s.line([(1.5,1.5,12),(x,y,12)],"#9ec3a9")
        s.column(x,y,11,8+rank,"#587778","#9bc4b0")
        s.lantern(x+.04,y+.05,20+rank,True)
    for idx in range(2+rank):
        angle=idx*2*pi/(2+rank)
        x,y=1.50+cos(angle)*.28,1.50+sin(angle)*.28
        h=22+idx%3*4+rank*3
        s.poly([(x-.16,y,12),(x,y-.12,12),(x+.13,y+.13,12),(x,y,h)],"#73cbb5","#3f8581")
        s.line([(x,y,h),(x+.12,y+.12,13)],"#dcf3bd",2)
    return s.im


def terrain_background():
    w,h=512,540
    im,d=rgba(w,h)
    r=Random(318)
    for y in range(h):
        t=y/h
        d.line((0,y,w,y),fill=(round(220-83*t),round(229-78*t),round(182-24*t)))
    d.ellipse((320,40,385,105),fill="#f4e4b0")
    for layer, color in enumerate(("#bccfb1","#abc8ac","#96bba5","#80a89c","#68978d","#588779","#527e75")):
        floor=98+layer*66
        points=[]
        for x in range(0,w+4,3):
            noise=sin(x*.027+layer)*22+sin(x*.069+layer*2)*9+sin(x*.16)*3
            valley=abs((x-250)/260)
            y=floor-int(valley*(55+layer*10)+noise)
            points.append((x,y))
        d.polygon(points+[(w,h),(0,h)],fill=color)
        d.line(points,fill=shade(color,11))
        for _ in range(155):
            x=r.randrange(w)
            y=points[x//3][1]+r.randrange(4,63)
            d.line((x,y,x+r.randrange(3,16),y),fill=shade(color,r.choice((-7,-5,5,8))))
        if layer >= 4:
            for x in range(8,w,12):
                if 90 < x < 400 and r.randrange(3):
                    continue
                y=points[x//3][1]+r.randrange(4,20)
                height=r.randrange(6,19)
                d.polygon([(x-4,y),(x,y-height),(x+5,y)],fill=shade(color,-14))
                d.line((x,y-height+3,x,y+2),fill=shade(color,-8))
    fog, f=rgba(w,h)
    for _ in range(60):
        x,y=r.randrange(w),r.randrange(72,h)
        f.line((x,y,x+r.randrange(25,125),y),fill=(227,235,189,r.randrange(18,53)))
    return Image.alpha_composite(im,fog)


def glyph(key):
    # Real resource silhouettes remain legible at 20 px. New status glyphs share their palette.
    if key in ("spirit","wood","stone","food","herb","pill","people","build","cultivate","storage","trade","sect","settings"):
        result = icon(key)
        pixels = result.load()
        for y in range(result.height):
            for x in range(result.width):
                red,green,blue,alpha = pixels[x,y]
                if alpha and (red+green+blue)/3 > 90:
                    pixels[x,y] = min(255,red+10),min(255,green+12),min(255,blue+8),alpha
        return result
    im,d=rgba(32,32)
    if key == "more":
        d.polygon([(16,3),(29,10),(29,24),(16,30),(3,24),(3,10)],fill="#527b6b",outline=INK)
        d.line([(4,11),(16,5),(28,11)],fill="#add0a5",width=2)
        for x in (9,16,23):
            d.rectangle((x-1,15,x+1,18),fill=PAPER)
    elif key in ("work","ready"):
        d.polygon([(5,24),(22,8),(26,10),(9,28)],fill="#b78258",outline=INK)
        d.polygon([(10,9),(18,4),(28,10),(26,15),(20,10),(14,13)],fill="#c4d4c4",outline=INK)
    elif key == "rest":
        d.polygon([(17,4),(12,10),(12,19),(18,26),(26,25),(19,29),(11,27),(6,22),(5,14),(9,7)],
                  fill="#b9d0b1",outline=INK)
        d.point((25,8),fill=GOLD)
    elif key == "hunger":
        d.polygon([(4,15),(28,15),(26,23),(21,27),(11,27),(6,23)],fill="#c88861",outline=INK)
        d.line((6,16,26,16),fill=PAPER,width=2)
        d.line((13,5,15,8,13,12),fill="#ebd0a1")
        d.line((20,5,22,8,20,12),fill="#ebd0a1")
    elif key == "alert":
        d.polygon([(16,3),(30,27),(2,27)],fill="#db9472",outline=INK)
        d.line((16,11,16,19),fill="#4b3632",width=2)
        d.rectangle((15,22,17,24),fill="#4b3632")
    else:
        d.polygon([(16,3),(19,12),(28,16),(19,20),(16,29),(13,20),(4,16),(13,12)],
                  fill="#a1d4b4",outline=INK)
        d.rectangle((14,14,17,17),fill=PAPER)
    return im


def frame_texture():
    im,d=rgba(32,32)
    d.rectangle((0,0,31,31),fill="#162f2c")
    d.rectangle((0,0,31,31),outline="#274943")
    d.rectangle((2,2,29,29),outline="#8a9a73")
    d.rectangle((4,4,27,27),outline="#34574d")
    for x,y in ((3,3),(28,3),(3,28),(28,28)):
        d.polygon([(x-2,y),(x,y-2),(x+2,y),(x,y+2)],fill=GOLD)
    return im


def site_image(kind, rank):
    if kind == "hall":
        return hall(rank)
    if kind in ("dorm","canteen","warehouse"):
        return civic(kind, rank)
    if kind in ("lumberyard","quarry"):
        return workshop(kind,rank)
    if kind == "road":
        return ground("road",rank)
    if kind == "lantern":
        return stone_lamp(rank > 1)
    if kind == "planter":
        return planter(rank > 1)
    return {"alchemy":alchemy,"herb_field":herb,"training":training,"formation":formation}[kind](rank)


def main():
    for folder in ("Terrain","Buildings","Characters","Icons","UI","Effects","Audio"):
        (ROOT/folder).mkdir(parents=True,exist_ok=True)
    for kind in ("grass","tree","rock","dirt","road","water"):
        for variant in range(3):
            save(ground(kind,variant),"Terrain",f"{kind}_{variant}")
    for variant in range(3):
        save(canopy(variant),"Terrain",f"canopy_{variant}")
        save(rock(variant),"Terrain",f"boulder_{variant}")
    for side in ("left","right"):
        save(edge(side),"Terrain",f"cliff_{side}")
    save(banks(),"Terrain","shore_atlas")
    save(water_ripples(),"Effects","water_atlas")
    data = Path(__file__).resolve().parents[1]/"Data"
    definitions = json.loads((data/"buildings.json").read_text())
    for kind,definition in definitions.items():
        for rank in range(1,definition["max_level"]+1):
            key = kind if rank == 1 else f"{kind}_{rank}"
            image=site_image(kind,rank)
            save(image,"Buildings",key)
            thumbnail=image.crop(image.getbbox())
            thumbnail.thumbnail((104,79),Image.Resampling.NEAREST)
            crop,_=rgba(112,86)
            crop.alpha_composite(thumbnail,((112-thumbnail.width)//2,82-thumbnail.height))
            save(crop,"Icons",f"building_{key}")
            if kind == "herb_field":
                for stage in (0,1,3):
                    save(herb(rank,stage),"Effects",f"herb_{rank}_{stage}")
    for key, appearance in OUTFITS.items():
        save(sprite_sheet(appearance),"Characters",key)
        save(portrait(appearance),"Icons",f"portrait_{key}")
    for key in ("spirit","wood","stone","food","herb","pill","people","build","cultivate",
                "storage","trade","sect","settings","more","work","ready","rest","hunger","alert","state"):
        save(glyph(key),"Icons",key)
    save(terrain_background(),"UI","mountain_mist")
    save(frame_texture(),"UI","lacquer_frame")
    save(glyph("sect"),"UI","app_icon")
    (data/"art.json").write_text(json.dumps({"actor":{"cell":list(FRAME),"frames":FRAMES,"actions":list(ACTIONS)}},
                                           ensure_ascii=False,indent=2)+"\n")
    sound_assets(ROOT/"Audio")


if __name__ == "__main__":
    main()
