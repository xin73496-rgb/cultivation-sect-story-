"""Modular original disciple sprite and sound generation for Yunqi Valley."""
from array import array
from dataclasses import dataclass
from math import cos, exp, pi, sin, tau
from random import Random
from sys import byteorder
from wave import open as wave_open

from PIL import Image

from generate_art import rgba, shade

FRAME = (44, 48)
FRAMES = 6
ACTIONS = ("idle","walk","dash","turn","prepare","finish","plant","water","harvest",
           "chop","carry","mine","brew","work","train","meditate","rest","eat")
INK = "#263b3e"
SKIN = "#f2c9a4"
SHADE_SKIN = "#ca9379"
LACE = "#fff0cd"


@dataclass(frozen=True)
class Appearance:
    hair: str
    garment: str
    shadow: str
    folded: str
    trim: str
    cut: str
    item: str
    height: int
    half_width: int


OUTFITS = {
    "qinghe": Appearance("#344c39","#81ad79","#467b67","#b3ca8b","#d8c57c","braid","herb",0,6),
    "changfeng": Appearance("#633d32","#d58d57","#975b48","#eeb57e","#f5da9e","band","sword",2,7),
    "yunxiu": Appearance("#314759","#79b6b4","#4c7d95","#b5ded0","#e5d6a0","long","talisman",1,6),
    "xiaoshi": Appearance("#503c38","#cbad72","#8c754d","#e5ca8f","#b3c38a","cap","pack",-2,8),
    "mingshuang": Appearance("#61506c","#bc7588","#844f76","#e7a6aa","#d5bbf1","twin","beads",0,6),
}


def character(appearance, action, direction, frame):
    im,d=rgba(*FRAME)
    x,y=22,40
    facing=1 if direction in (0,3) else -1
    front=direction in (0,1)
    moving=action in ("walk","dash")
    sitting=action in ("meditate","rest","eat")
    stride=(0,3,5,0,-5,-3)[frame] if moving else 0
    bob=(0,-1,0,0,-1,0)[frame] if moving else 0
    if action == "dash":
        stride=round(stride*1.30)
        bob-=1
    if sitting:
        bob+=6
    if action in ("plant","harvest","mine","chop") and frame in (2,3):
        bob+=2
    tall=appearance.height
    width=appearance.half_width
    top=y-23-tall+bob
    hair=appearance.hair
    d.ellipse((x-11,y-2,x+13,y+5),fill=(32,60,52,102))
    if sitting:
        d.ellipse((x-10,y-11,x+10,y),fill=appearance.shadow,outline=INK)
        d.line((x-5,y-2,x+6,y-2),fill=appearance.folded)
    else:
        d.polygon([(x-5,y-7),(x-3,y-7),(x-3+facing*stride//2,y),
                   (x-7+facing*stride//2,y+1)],fill=INK)
        d.polygon([(x+2,y-7),(x+5,y-7),(x+6-facing*stride//2,y),
                   (x+2-facing*stride//2,y+1)],fill="#425153")
    if appearance.cut in ("long","braid","twin"):
        length={"long":12,"braid":17,"twin":7}[appearance.cut]
        sway=(frame%3-1) if moving else 0
        tail_side=-facing
        d.polygon([(x+tail_side*3,top-7),(x+tail_side*8,top-6),(x+tail_side*10+sway,top+length),
                   (x+tail_side*5+sway,top+length+2),(x+tail_side*2,top+1)],fill=hair,outline=INK)
        d.line((x+tail_side*7,top-4,x+tail_side*8+sway,top+length-1),fill=shade(hair,36),width=2)
        if appearance.cut == "braid":
            for j in range(3):
                d.line((x+tail_side*6,top+5+j*4,x+tail_side*9,top+7+j*4),fill=shade(hair,21))
    lean=facing*2 if action=="dash" else 0
    hem=y-4 if not sitting else y-2
    d.polygon([(x-width+2+lean,top),(x+width-2+lean,top),(x+width+3,top+10),
               (x+width+2,hem-3),(x+3,hem),(x-width-2,hem-1),(x-width-2,top+9)],fill=appearance.garment,outline=INK)
    d.polygon([(x-1,top+2),(x+width-1,top+2),(x+width+2,hem-3),(x+2,hem),(x-2,hem-3)],
              fill=appearance.shadow)
    d.line((x-width+1,top+9,x+width+1,top+9),fill=appearance.trim,width=2)
    d.line((x-width+2,top+2,x-1,top+9,x+3,top+4),fill=appearance.folded,width=2)
    d.line((x-width+1,hem-3,x+width,hem-3),fill=appearance.folded)
    if appearance.item == "pack":
        d.rectangle((x-9,top+4,x-5,top+14),fill="#95794d",outline=INK)
        d.line((x-8,top+8,x-5,top+8),fill="#dec287")
    if appearance.item == "sword":
        d.line((x+facing*7,top+5,x-facing*5,hem+1),fill="#6d5851",width=3)
        d.line((x+facing*7,top+4,x+facing*9,top+2),fill=appearance.trim,width=2)
    if appearance.item in ("herb","talisman","beads"):
        d.rectangle((x-2,top+10,x+1,top+13),fill=appearance.trim)
        d.point((x-1,top+12),fill=PAPER if appearance.item=="talisman" else appearance.shadow)
    reach=0 if action=="idle" else (0,2,4,3,1,0)[frame]
    if moving:
        reach=stride//2
    if action=="rest":
        reach=-1
    hand=(x+facing*(width+4),top+8-reach)
    d.polygon([(x+facing*3,top+2),(hand[0],hand[1]-2),(hand[0],hand[1]+2),
               (x+facing*4,top+12)],fill=appearance.folded,outline=appearance.shadow)
    d.rectangle((hand[0]-1,hand[1]-1,hand[0]+1,hand[1]+1),fill=SKIN)

    hx=x+facing+lean
    hy=top-5
    d.polygon([(hx-7,hy-6),(hx-4,hy-9),(hx+4,hy-9),(hx+8,hy-6),(hx+8,hy+4),
               (hx+4,hy+8),(hx-5,hy+7),(hx-8,hy+3)],fill=hair,outline=INK)
    d.line((hx-5,hy-6,hx+3,hy-7,hx+6,hy-4),fill=shade(hair,37),width=2)
    if front or action=="turn" and frame<3:
        d.polygon([(hx-5,hy-2),(hx+4,hy-4),(hx+7*facing,hy-1),(hx+6,hy+4),
                   (hx+3,hy+7),(hx-4,hy+6),(hx-6,hy+2)],fill=SKIN)
        d.line((hx-5,hy+2,hx-3,hy+5,hx+3,hy+6),fill=SHADE_SKIN)
        d.point((hx-4,hy+3),fill="#e6a195")
        d.point((hx+4,hy+3),fill="#e6a195")
        if action in ("rest","meditate") or action=="idle" and frame==4:
            d.line((hx-3,hy+1,hx-1,hy+1),fill=INK)
            d.line((hx+2,hy,hx+4,hy),fill=INK)
        else:
            d.rectangle((hx-3,hy-1,hx-2,hy+1),fill=INK)
            d.rectangle((hx+2,hy-2,hx+3,hy),fill=INK)
        d.point((hx+facing,hy+4),fill="#a66e61")
    else:
        d.line((hx-5,hy-2,hx,hy-4,hx+5,hy-2),fill=shade(hair,36),width=2)
        d.line((hx-4,hy+3,hx+4,hy+3),fill=shade(hair,16))
    if appearance.cut=="cap":
        d.polygon([(hx-10,hy-5),(hx-5,hy-10),(hx+4,hy-10),(hx+10,hy-6),
                   (hx+7,hy-3),(hx-8,hy-3)],fill="#b29164",outline=INK)
        d.line((hx-7,hy-7,hx+6,hy-7),fill="#e2c38a",width=2)
    elif appearance.cut=="band":
        d.line((hx-8,hy-5,hx+8,hy-4),fill="#d99d66",width=2)
        d.line((hx-facing*7,hy-4,hx-facing*11,hy+2),fill=appearance.folded,width=2)
    elif appearance.cut=="twin":
        for side in (-1,1):
            d.ellipse((hx+side*7-3,hy-10,hx+side*7+3,hy-4),fill=hair,outline=INK)
            d.point((hx+side*7,hy-7),fill=appearance.trim)
    else:
        bun_height=3 if tall<1 else 5
        d.rectangle((hx-2,hy-9-bun_height,hx+2,hy-9),fill=hair,outline=INK)
        d.line((hx-6,hy-7,hx+5,hy-7),fill=appearance.trim)
        d.point((hx+5,hy-6),fill=LACE)

    tool(d,action,hand,facing,frame,x,y,appearance)
    return im


PAPER = "#f2d491"


def tool(d, action, hand, facing, frame, x, y, appearance):
    hx,hy=hand
    if action in ("plant","chop","mine","train","work"):
        swing=(-9,-12,-6,3,4,-3)[frame]
        ex=hx+facing*(3+frame%3)
        ey=hy+swing+(-3 if action=="train" else 1)
        wood="#b99160"
        d.line((hx,hy+3,ex,ey),fill=wood if action!="train" else "#d8e5d6",width=2)
        if action=="mine":
            d.line((ex-3,ey+1,ex,ey-2,ex+4,ey),fill="#c4d5c9",width=2)
        elif action=="chop":
            d.polygon([(ex,ey-2),(ex+5*facing,ey-4),(ex+4*facing,ey+3),(ex,ey+1)],fill="#cdd7bc",outline=INK)
        elif action=="plant":
            d.line((ex-3,ey+1,ex+2,ey),fill="#c1d39d",width=2)
        if frame in (3,4) and action in ("mine","chop"):
            d.point((ex+3*facing,ey-2),fill=PAPER)
            d.point((ex+2*facing,ey+3),fill="#ead2a6")
    elif action=="water":
        d.rectangle((hx-2,hy,hx+2,hy+4),fill="#6da5a7",outline=INK)
        d.line((hx+2*facing,hy+2,hx+7*facing,hy-1),fill="#abc9b5",width=2)
        for idx in range(frame%3):
            d.point((hx+8*facing+idx*facing,hy+2+2*idx),fill="#a5e2d1")
    elif action in ("harvest","carry"):
        d.rectangle((hx-4,hy+1,hx+4,hy+6),fill="#ab8453",outline=INK)
        d.line((hx-3,hy+2,hx+4,hy+2),fill="#e6c183")
        if action=="harvest":
            d.line((hx-2,hy,hx+3,hy-3),fill="#a4c975",width=2)
            d.point((hx+1,hy-3),fill="#e7a4ab")
        else:
            d.line((hx-2,hy+4,hx+3,hy+4),fill="#795e45")
    elif action=="brew":
        d.ellipse((hx-4,hy,hx+4,hy+5),fill="#986f8c",outline=INK)
        d.line((hx-3,hy+1,hx+2,hy+1),fill="#e7c5a5")
        d.point((hx+frame%3,hy-3),fill="#f4b37b")
    elif action=="eat":
        d.polygon([(hx-4,hy+2),(hx+5,hy+2),(hx+3,hy+6),(hx-2,hy+6)],fill="#d5a975",outline=INK)
        d.line((hx-3,hy+2,hx+3,hy+2),fill=LACE)
        d.line((hx-1,hy,hx+4,hy-4+frame%2),fill="#bf945e")
    elif action=="meditate":
        d.line((x-11,y-2,x,y+3,x+11,y-2),fill="#85cdb0")
        for side in (-1,1):
            d.point((x+side*12,y-6-frame%4),fill="#d0e9b0")
    elif action=="finish":
        d.point((x+facing*10,y-31-frame%3),fill=PAPER)
    elif action=="prepare":
        d.line((hx,hy,hx+facing*4,hy-6),fill=appearance.trim)


def sprite_sheet(appearance):
    sheet,_=rgba(FRAME[0]*FRAMES*4,FRAME[1]*len(ACTIONS))
    for row,action in enumerate(ACTIONS):
        for direction in range(4):
            for frame in range(FRAMES):
                image=character(appearance,action,direction,frame)
                sheet.paste(image,((direction*FRAMES+frame)*FRAME[0],row*FRAME[1]))
    return sheet


def portrait(appearance):
    im,d=rgba(52,56)
    d.polygon([(8,2),(43,2),(49,8),(49,46),(43,53),(8,53),(2,46),(2,8)],fill="#315c54",outline="#8ba788")
    d.polygon([(12,7),(41,7),(46,13),(46,42),(41,48),(12,48),(6,43),(6,13)],fill="#497469")
    image=character(appearance,"idle",0,0).crop((10,1,35,28)).resize((48,52),Image.Resampling.NEAREST)
    im.alpha_composite(image,(2,4))
    d.line((8,52,43,52),fill=appearance.trim)
    return im


RATE = 22050


def generate_wave(path, length, render):
    samples=array("h")
    for i in range(round(length*RATE)):
        t=i/RATE
        signal=max(-.96,min(.96,render(t)))
        samples.append(round(signal*32767))
    if byteorder!="little":
        samples.byteswap()
    with wave_open(str(path), "wb") as audio:
        audio.setparams((1,2,RATE,len(samples),"NONE","not compressed"))
        audio.writeframes(samples.tobytes())


def pluck(t, frequency, decay=9):
    if t < 0:
        return 0.0
    envelope=min(1.0,t*240)*exp(-decay*t)
    return envelope*(sin(tau*frequency*t)+.27*sin(tau*2.006*frequency*t)+.13*sin(tau*3.002*frequency*t))


def sound_assets(folder):
    events={
        "click": ([(0,560,39),(.035,802,30)],.15),
        "built": ([(0,330,10),(.09,440,10),(.20,660,9)],.63),
        "upgrade": ([(0,392,13),(.08,523,11),(.17,659,12),(.27,784,9)],.74),
        "gain": ([(0,659,21),(.055,880,17)],.28),
        "trade": ([(0,465,14),(.085,587,12),(.15,698,12)],.48),
        "rank": ([(0,330,8),(.06,493,10),(.13,660,8),(.28,990,8)],.95),
    }
    for name,(notes,length) in events.items():
        generate_wave(folder/f"{name}.wav",length,
                      lambda t: .30*sum(pluck(t-start,freq,decay) for start,freq,decay in notes))

    rng=Random(5159)
    noise=[rng.uniform(-1,1) for _ in range(RATE*4)]
    filtered=0.0
    for _ in range(2):
        for i,value in enumerate(noise):
            filtered=filtered*.83+value*.17
            if _==1:
                noise[i]=filtered
    generate_wave(folder/"river.wav",4,lambda t: .28*noise[int(t*RATE)]*(.78+.12*cos(tau*t/4)))
    def forest(t):
        birds=0.0
        for start, freq in ((.9,1610),(1.18,1390),(3.65,1890),(5.0,1120),(6.2,1750),(6.39,1500)):
            age=t-start
            if 0 <= age <= .19:
                birds+=sin(tau*(freq*age+1400*age*age))*sin(pi*age/.19)**2*.14
        return birds + .025*sin(tau*1.25*t)*sin(tau*104*t)
    generate_wave(folder/"forest.wav",8,forest)
    melody=(392,440,523,440,330,392,440,330,294,330,392,523,440,392,330,294,392,440,523,587,523,440,392,330)
    def music(t):
        index=int(t*2)
        note_time=t-index*.5
        melody_sound=pluck(note_time,melody[index],4.8)+.32*pluck(note_time+.5,melody[index-1],4.8)
        bass_time=t%2
        bass=pluck(bass_time,(98,110,131,110,98,146)[int(t/2)],2.8)
        return .12*melody_sound+.088*bass
    generate_wave(folder/"mountain_theme.wav",12,music)
