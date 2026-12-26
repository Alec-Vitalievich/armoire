#!/usr/bin/env python3
"""Draws the category pictures into the asset catalog. Run it with names to redraw only those.

Needs pycairo, numpy, opencv-python-headless, pillow and imagequant."""
import json, sys
from multiprocessing import Pool
from pathlib import Path
from canvas import *
ASSETS = Path(__file__).resolve().parents[1]/'Assets.xcassets/Pictures'
PINK, ROSE, CREAM, SAGE, BLUE, LILAC, GOLD, WOOD, GLASS = 0xF2B3BF, 0xD9717F, 0xFFF4E4, 0x9DBB95, 0x9DBFD6, 0xB9A3D3, 0xE3BC68, 0xC08A58, 0xDDEBEA
PICTURES = {}
def picture(name):
    def keep(f): PICTURES[name] = f; return f
    return keep
def turned(p, x, y, a):
    """A shape turned about a point."""
    c, s = np.cos(a), np.sin(a); out = []
    for q in p:
        r = []
        for i in range(0, len(q), 2): u, v = q[i]-x, q[i+1]-y; r += [x+u*c-v*s, y+u*s+v*c]
        out.append(tuple(r))
    return out
def shine(c, *lines, w=5): c.pen(list(lines), 0xFFFDF8, w, .5, .8)
def shade(c, p, color=0x6B4636, a=.2): c.hatch(p, color, 7, .9, 1.2, a)
def label(c, x, y, w, h, color=CREAM):
    c.draw(box(x, y, w, h, 5), color, width=1.6); c.pen([[(x+w*.22,y+h*.62),(x+w*.78,y+h*.62)], [(x+w*.32,y+h*.8),(x+w*.68,y+h*.8)]], SOFT, 1.8, alpha=.6); c.flower(x+w/2, y+h*.3, min(w,h)*.15, ROSE, GOLD)
def ring(c, x, y, w, h, color): c.draw(ellipse(x, y, w, h), color, width=2.2)
def bow(c, x, y, k, color, line=INK, turn=0):
    T = lambda p: turned([tuple(v*k+(x if i % 2 == 0 else y) for i, v in enumerate(q)) for q in p], x, y, turn)
    for d in (-1, 1):
        M = lambda p: [tuple(v*(d if i % 2 == 0 else 1) for i, v in enumerate(q)) for q in p]
        c.draw(T(M([(2,4),(12,30,34,62),(38,54),(50,58),(34,24,8,0),(2,4)])), color, line)
        c.draw(T(M([(0,0),(26,-38,58,-34),(74,-30,66,2),(58,30,34,20),(12,12,0,0)])), color, line)
        c.pen([T(M([(8,-2),(28,-14,46,-14)])), T(M([(8,3),(26,4,38,8)]))], line, 1.6*max(1,k), alpha=.6)
    c.draw(T(ellipse(0, 0, 24, 26)), color, line)

def jar(c, x, y, w, h, color, lid=GOLD):
    q = [(x,y),(x+w,y),(x+w+6,y+h*.5,x+w-6,y+h),(x+w/2,y+h+12,x+6,y+h),(x-6,y+h*.5,x,y)]; c.draw(q, color, width=2.4); shade(c, box(x+w*.7,y,w*.3,h)); shine(c, [(x+12,y+12),(x+8,y+h*.4,x+14,y+h*.7)])
    c.draw(box(x-5, y-32, w+10, 38, 9), lid, width=2.4); c.pen([[(x+4,y-20),(x+w-4,y-20)]], 0xFFF6DC, 3, alpha=.7)
def dropper(c, x, y, k=1, color=0xD9A268):
    c.draw([(x-12*k,y-118*k),(x-14*k,y-150*k,x,y-150*k),(x+14*k,y-150*k,x+12*k,y-118*k),(x-12*k,y-118*k)], 0xF0D9D4); c.draw(box(x-19*k, y-120*k, 38*k, 26*k, 4), GOLD)
    q = [(x-14*k,y-94*k),(x+14*k,y-94*k),(x+16*k,y-82*k,x+34*k,y-72*k),(x+38*k,y-66*k,x+36*k,y-8*k),(x+34*k,y,x+26*k,y),(x-26*k,y),(x-34*k,y,x-36*k,y-8*k),(x-38*k,y-66*k,x-34*k,y-72*k),(x-16*k,y-82*k,x-14*k,y-94*k)]
    c.draw(q, color, width=2.4); shine(c, [(x-26*k,y-62*k),(x-28*k,y-36*k,x-25*k,y-14*k)]); label(c, x-17*k, y-60*k, 42*k, 44*k)
def tube(c, x, y, w, h, color, cap):
    q = [(x+4,y),(x+w-4,y),(x+w+2,y+h*.6,x+w-12,y+h),(x+12,y+h),(x-2,y+h*.6,x+4,y)]; c.draw(q, color, width=2.4); c.draw(box(x, y-6, w, 14, 3), color, width=2.2); c.draw(box(x+9, y+h-2, w-18, 34, 5), cap, width=2.4); shine(c, [(x+15,y+22),(x+13,y+h*.5,x+20,y+h*.8)])
def pump(c, x, y, k, color, top=CREAM):
    c.draw([(x-6*k,y-150*k),(x-6*k,y-172*k),(x-46*k,y-172*k),(x-56*k,y-172*k,x-56*k,y-158*k),(x-48*k,y-156*k),(x-44*k,y-162*k,x-36*k,y-162*k),(x-18*k,y-160*k),(x-18*k,y-184*k),(x+20*k,y-184*k),(x+20*k,y-160*k),(x+8*k,y-160*k),(x+8*k,y-150*k),(x-6*k,y-150*k)], top)
    c.draw(box(x-7*k, y-160*k, 14*k, 26*k), top); c.draw(box(x-20*k, y-138*k, 40*k, 20*k, 4), top)
    q = [(x-20*k,y-118*k),(x+20*k,y-118*k),(x+44*k,y-112*k,x+44*k,y-86*k),(x+44*k,y-8*k),(x+44*k,y,x+34*k,y),(x-34*k,y),(x-44*k,y,x-44*k,y-8*k),(x-44*k,y-86*k),(x-44*k,y-112*k,x-20*k,y-118*k)]; c.draw(q, color, width=2.4); shine(c, [(x-34*k,y-84*k),(x-36*k,y-50*k,x-33*k,y-18*k)]); label(c, x-24*k, y-78*k, 54*k, 54*k)

@picture('skincare')
def _(c): dropper(c, 200, 268, 1.35); jar(c, 42, 196, 118, 72, PINK); c.flower(40, 128, 22, 0xF7C9D0, GOLD); c.leaf(58, 142, 34, .7); c.flower(70, 90, 15, 0xF3AAB6, GOLD)
@picture('cleanser')
def _(c):
    pump(c, 140, 276, 1.36, SAGE)
    for x, y, r in ((232,120,40),(254,176,26),(222,214,20),(244,74,18)): c.wash(ellipse(x,y,r), 0xDCEFF4, alpha=.85); c.outline(ellipse(x,y,r), 0x7F9FAE, 1.8); shine(c, [(x-r*.25,y-r*.1),(x-r*.2,y-r*.28,x,y-r*.3)], w=3)
@picture('cream')
def _(c):
    q = [(48,164),(252,164),(262,220,240,262),(150,284,60,262),(38,220,48,164)]; c.draw(q, 0xF7D3D3, width=2.6); shade(c, poly((190,170),(250,170),(240,262),(190,270))); label(c, 112, 190, 76, 62)
    ring(c, 150, 162, 206, 56, 0xFFFDF8); c.draw([(92,160),(96,128,140,132),(136,98,176,110),(204,116,190,138),(222,140,208,164),(150,184,92,160)], 0xFFFBF0); c.pen([[(120,152),(156,132,182,146)],[(148,124),(168,114,180,124)]], 0xCDB6A4, 2.4); shine(c, [(62,190),(60,216,68,244)])
    c.draw(turned(ellipse(236,90,92,24),236,90,-.5), GOLD, width=2.2)
@picture('sun')
def _(c):
    for i in range(12): a = i*np.pi/6; c.pen([[(94+np.cos(a)*58,92+np.sin(a)*58),(94+np.cos(a)*(82 if i%2 else 74),92+np.sin(a)*(82 if i%2 else 74))]], 0xE9A93E, 8, .35)
    c.draw(ellipse(94,92,100), 0xF7CE62, width=2.4); face(c, 94, 90); tube(c, 158, 76, 92, 164, 0xFBE9BE, 0xE8915F); c.draw(ellipse(204,142,42), 0xF3B552, width=1.6)
    for i in range(8): a = i*np.pi/4; c.pen([[(204+np.cos(a)*26,142+np.sin(a)*26),(204+np.cos(a)*34,142+np.sin(a)*34)]], 0xE8915F, 3.4)
def face(c, x, y, k=1):
    for d in (-1, 1): c.wash(ellipse(x+d*15*k, y, 6*k, 7*k), 0x3A2420, wob=0); c.glow(x+d*26*k, y+9*k, 20*k, 12*k, 0xEE7F88, .8)
    c.pen([[(x-5*k,y+5*k),(x,y+11*k,x+5*k,y+5*k)]], 0x3A2420, 2*k)
@picture('mask')
def _(c):
    q = [(150,38),(232,38,238,120),(240,196,196,240),(150,276,104,240),(60,196,62,120),(68,38,150,38)]; c.draw(q, 0xE9F2EC, width=2.6, wet=.3); shade(c, poly((190,60),(240,110),(210,230),(180,250)), 0x7E9C93, .3)
    for d in (-1, 1): c.draw(ellipse(150+d*40, 124, 46, 24), 0xFFF9F1, width=2.2); c.pen([[(150+d*24,126),(150+d*40,138,150+d*56,126)]], INK, 2.6); c.glow(150+d*52, 170, 46, 30, 0xF2A3AE, .7)
    c.draw([(126,204),(140,192,150,200),(160,192,174,204),(150,224,126,204)], 0xF3B7BE, width=2); c.pen([[(144,148),(138,172,152,174)]], SOFT, 2, alpha=.7); c.leaf(222, 60, 50, -.6); c.leaf(226, 66, 44, .3); c.flower(222, 58, 22, PINK, GOLD)

def lipstick(c, x, y, k, color=0xCF4C5E):
    c.draw([(x-15*k,y-88*k),(x-15*k,y-128*k),(x-10*k,y-146*k,x+13*k,y-154*k),(x+17*k,y-140*k,x+15*k,y-88*k),(x-15*k,y-88*k)], color, width=2.4); shine(c, [(x-7*k,y-126*k),(x-8*k,y-108*k,x-7*k,y-96*k)], w=4)
    c.draw(box(x-19*k, y-92*k, 38*k, 34*k, 3), GOLD, width=2.4); c.draw(box(x-25*k, y-60*k, 50*k, 60*k, 5), 0x6E3B4B, width=2.4); c.pen([[(x-14*k,y-48*k),(x-14*k,y-12*k)]], 0xC590A0, 4*k, alpha=.7)
@picture('makeup')
def _(c):
    c.draw(ellipse(186,112,164,164), 0xF0C3C8, width=2.6); c.draw(ellipse(186,112,132,132), 0xE1EEF1, width=2); shine(c, [(146,116),(156,74,186,66)],[(160,130),(170,100,194,86)], w=7)
    c.draw(ellipse(196,216,178,92), 0xF0C3C8, width=2.6); c.draw(ellipse(196,210,146,68), 0xF3B9A4, width=2); c.flower(196, 210, 26, 0xE88F86, GOLD); lipstick(c, 74, 272, 1.35)
@picture('lips')
def _(c): lipstick(c, 98, 274, 1.5); lipstick(c, 204, 274, 1.2, 0xE8909B)
def brush_(c, x, y, a, L, w, hair, handle, round_=True):
    P = lambda p: turned(shift(p, x, y), x, y, a)
    c.draw(P([(-7,0),(7,0),(9,L*.4,4,L),(0,L+6,-4,L),(-9,L*.4,-7,0)]), handle, width=2.2); c.draw(P([(-w*.3,-34),(w*.3,-34),(9,2),(-9,2),(-w*.3,-34)]), 0xD9DCE0, width=2.2)
    c.draw(P([(-w*.3,-34),(-w*.75,-66,-w*.42,-92),(0,-116 if round_ else -98,w*.42,-92),(w*.75,-66,w*.3,-34),(-w*.3,-34)]), hair, width=2.2); c.pen([P([(d*w*.14,-40),(d*w*.3,-70,d*w*.22,-94)]) for d in (-1.4,-.5,.5,1.4)], INK, 1.5, alpha=.45)
@picture('brushes')
def _(c):
    brush_(c, 108, 134, -.3, 100, 54, 0xF2A8B4, 0x7B4A58); brush_(c, 206, 146, .3, 90, 38, 0xB98A6C, 0x7B4A58); brush_(c, 156, 122, 0, 100, 46, 0x5B3A34, 0x7B4A58)
    c.draw([(84,170),(224,170),(214,280),(94,280),(84,170)], CREAM, width=2.6); shade(c, poly((180,174),(222,174),(212,278),(180,278))); c.draw(ellipse(154,170,140,24), 0xEAD9C6, width=2); c.flower(154, 226, 28, ROSE, GOLD); c.leaf(178, 238, 30, .4); c.leaf(130, 238, 30, 2.7)
@picture('eyes')
def _(c):
    c.draw(box(30, 142, 184, 122, 10), 0x6E4A5A, width=2.6)
    for i, col in enumerate((0xF3CDB8,0xE2A08E,0xB8707A,0xE9C77E,0x9A7A9E,0x6C4A44)): x, y = 66+(i%3)*56, 176+(i//3)*54; c.draw(ellipse(x,y,44,42), col, width=1.8); c.pen([[(x-10,y-6),(x,y-13,x+9,y-8)]], 0xFFF8EE, 3, alpha=.6)
    c.draw(turned(box(216,36,40,150,8), 236,110,.18), 0xD9717F, width=2.6); c.draw(turned(box(214,178,42,14,3), 236,110,.18), GOLD); c.pen([turned([(236,192),(236,214)],236,110,.18)], INK, 4)
    w = turned([(228,214),(244,214),(248,240,240,268),(234,270,228,262),(222,240,228,214)],236,110,.18); c.draw(w, 0x4A3236); c.pen([turned([(220,220+i*8),(252,216+i*8)],236,110,.18) for i in range(6)], 0x3A2420, 2.2); c.pen([[(52,98),(100,40,158,96)],[(58,76),(44,62)],[(80,60),(72,42)],[(106,54),(106,34)],[(130,62),(140,44)],[(150,78),(166,66)]], INK, 5, .3)
@picture('nails')
def _(c):
    def polish(x, y, k, color):
        c.draw([(x-16*k,y-78*k),(x-13*k,y-164*k),(x,y-172*k,x+13*k,y-164*k),(x+16*k,y-78*k),(x-16*k,y-78*k)], 0x4F3840, width=2.4); shine(c, [(x-5*k,y-150*k),(x-7*k,y-92*k)], w=4)
        c.draw([(x-18*k,y-78*k),(x+18*k,y-78*k),(x+46*k,y-68*k,x+44*k,y-20*k),(x+42*k,y,x+26*k,y),(x-26*k,y),(x-42*k,y,x-44*k,y-20*k),(x-46*k,y-68*k,x-18*k,y-78*k)], color, width=2.6); shine(c, [(x-30*k,y-48*k),(x-34*k,y-26*k,x-26*k,y-12*k)])
    polish(94, 270, 1.3, 0xE58C9C); polish(214, 274, 1.02, 0xA78CC4)
@picture('perfume')
def _(c):
    c.draw(ellipse(150,74,58,54), 0xF3C6CC, width=2.4); shine(c, [(136,72),(138,58,150,56)]); c.draw(box(128,96,44,28,4), GOLD, width=2.4)
    q = [(104,124),(196,124),(260,136,256,204),(254,272,196,272),(104,272),(46,272,44,204),(40,136,104,124)]; c.draw(q, 0xF3DEE0, width=2.6)
    with c.clip(q): c.wash([(30,186),(150,172,270,190),(270,280),(30,280),(30,186)], 0xEFA9B4, alpha=.85)
    c.outline(q, INK, 2.4); label(c, 108, 176, 84, 70); shine(c, [(66,160),(54,204,68,244)]); bow(c, 150, 128, .62, ROSE)

@picture('hair')
def _(c):
    a = .62; P = lambda p: turned(p, 150, 150, a)
    c.draw(P([(134,176),(166,176),(172,240,164,292),(150,304,136,292),(128,240,134,176)]), 0xC98A62, width=2.6); q = P(ellipse(150, 100, 132, 178)); c.draw(q, 0xC98A62, width=2.6); c.draw(P(ellipse(150, 98, 98, 142)), 0xF7D9CF, width=2)
    for i in range(5):
        for j in range(8):
            x, y = 114+i*18, 42+j*16
            if ((x-150)/42)**2+((y-98)/62)**2 < 1: p = P([(x,y)])[0]; c.wash(ellipse(p[0],p[1],7), 0x7A4A3E, wob=0); c.pen([[p,(p[0]-7,p[1]-9)]], 0x7A4A3E, 2.4)
    bow(c, 80, 218, .84, ROSE, turn=-.1)
@picture('shampoo')
def _(c):
    pump(c, 196, 278, 1.18, 0xF1B7BE); c.draw([(40,150),(114,150),(122,154,122,166),(122,268),(122,278,112,278),(42,278),(32,278,32,268),(32,166),(32,154,40,150)], BLUE, width=2.6); c.draw(box(52,122,50,32,5), CREAM, width=2.4); label(c, 48, 186, 58, 62); shine(c, [(42,174),(40,220,43,258)])
    for x, y, r in ((62,84,30),(96,60,20),(40,54,16)): c.wash(ellipse(x,y,r), 0xDCEFF4); c.outline(ellipse(x,y,r), 0x7F9FAE, 1.8)
@picture('styling')
def _(c):
    c.draw([(128,142),(172,150),(162,262),(150,274,138,262),(120,170),(128,142)], 0xE5949F, width=2.6); q = [(64,64),(120,42,184,66),(272,82),(272,142),(184,156),(120,186,66,156),(38,110,64,64)]; c.draw(q, 0xF2B3BF, width=2.6); c.draw(poly((250,78),(278,72),(278,152),(250,146)), 0x6B4A56, width=2.4)
    c.draw(ellipse(96,110,72,76), CREAM, width=2.2); c.pen([[(76,96),(116,96)],[(72,110),(120,110)],[(76,124),(116,124)]], SOFT, 3); c.draw(box(136,176,22,28,5), CREAM, width=1.8); shine(c, [(140,68),(180,72,226,86)]); c.pen([[(150,270),(140,296,186,288),(226,280,250,290)]], 0x6B4A56, 6, .3)
@picture('bow')
def _(c): bow(c, 150, 118, 2, 0xE58C9C)
@picture('sewing')
def _(c):
    M = 0xF0B9BF
    c.draw(box(24,232,252,40,10), WOOD, width=2.6); c.hatch(box(24,232,252,40,10), SOFT, 8, 0, 1.2, .35)
    c.draw([(48,72),(48,58,62,58),(226,58),(262,60,260,96),(256,234),(192,234),(190,140),(188,124,170,124),(108,124),(104,160),(56,160),(48,72)], M, width=2.6); c.draw(box(60,160,40,14,3), 0xD9DCE0); c.pen([[(80,174),(80,222)]], 0x5A5560, 4, .25); c.draw([(66,214),(94,214),(98,224),(62,224),(66,214)], 0xD9DCE0, width=1.8)
    ring(c, 266, 104, 26, 62, 0xD9A268); c.draw(box(196,30,34,30,3), LILAC); c.draw(box(191,24,44,9,2), WOOD, width=1.8); c.draw(box(191,56,44,8,2), WOOD, width=1.8); c.pen([[(196,40),(130,24,80,74)]], 0x8C73B3, 2.4)
    c.flower(150, 92, 24, 0xFFF6EE, GOLD); c.leaf(172, 96, 26, .2); c.leaf(128, 96, 26, 2.9); c.draw(ellipse(224,150,28), CREAM, width=2); c.wash([(30,228),(80,216,130,228),(200,240),(30,240),(30,228)], BLUE); c.outline([(30,228),(80,216,130,228),(200,240),(30,240),(30,228)], INK, 2)
@picture('thread')
def _(c):
    def spool(x, y, k, color, dark):
        c.draw(box(x-38*k,y-104*k,76*k,88*k,5), color, width=2.4); c.pen([[(x-38*k,y-(96-i*11)*k),(x,y-(89-i*11)*k,x+38*k,y-(98-i*11)*k)] for i in range(8)], dark, 2.2, alpha=.7); c.draw([(x-48*k,y-18*k),(x+48*k,y-18*k),(x+48*k,y-2*k),(x,y+6*k,x-48*k,y-2*k),(x-48*k,y-18*k)], WOOD, width=2.4); c.draw(ellipse(x,y-108*k,96*k,28*k), 0xD9A878, width=2.4); c.draw(ellipse(x,y-109*k,20*k,8*k), 0x7A5140, width=1.4)
    spool(212, 196, 1.05, BLUE, 0x5D87A6); spool(96, 270, 1.35, ROSE, 0x9A4353); c.pen([[(148,200),(196,220,180,250),(166,284,220,272),(262,262,250,214)]], 0xB65468, 3, .25); c.pen([[(236,292),(252,196)]], 0x8A8F98, 5, .15, taper=(0,.6))
@picture('buttons')
def _(c):
    for x, y, r, col, n in ((104,108,128,ROSE,4),(212,176,116,0xF3D08A,2),(102,224,96,BLUE,4),(216,72,70,SAGE,2)):
        c.draw(ellipse(x,y,r), col, width=2.6); c.outline(ellipse(x,y,r*.74), INK, 1.6, 1, alpha=.55); d = r*.12
        for u, v in (((-1,-1),(1,-1),(-1,1),(1,1)) if n == 4 else ((-1,0),(1,0))): c.wash(ellipse(x+u*d,y+v*d,r*.13), 0x5A342C, wob=.3)
        shine(c, [(x-r*.4,y-r*.05),(x-r*.36,y-r*.32,x-r*.1,y-r*.41)])
@picture('fabric')
def _(c):
    for i, (y, col) in enumerate(((228,0x9DB8D2),(180,0xF7E3B8),(132,0xE9A3AC),(84,0xA9C39C))):
        x = 40+i%2*8; q = [(x,y+6),(x+4,y,x+16,y),(x+206,y),(x+226,y+22,x+206,y+44),(x+14,y+44),(x-6,y+40,x,y+6)]; c.draw(q, col, width=2.6)
        with c.clip(q):
            for j in range(7):
                u = x+20+j*32
                if i == 0: c.pen([[(u,y),(u,y+46)]], 0xFFF8EC, 6, alpha=.7)
                elif i == 1: c.flower(u, y+14+(j%2)*16, 9, ROSE, GOLD)
                elif i == 2: c.wash(ellipse(u, y+14+(j%2)*18, 10), 0xFFF8EC)
                else: c.pen([[(u-8,y),(u+18,y+46)],[(u+18,y),(u-8,y+46)]], 0xE4EFD9, 2.6, alpha=.8)
        c.outline(q, INK, 2.4); c.pen([[(x+14,y+22),(x+206,y+22)]], INK, 1.8, alpha=.6)
@picture('scissors')
def _(c):
    for d in (1, -1):
        M = lambda p: [tuple(150+(v-150)*d if i % 2 == 0 else v for i, v in enumerate(q)) for q in p]
        c.draw(M([(140,160),(196,30),(206,34,200,60),(164,170),(140,160)]), 0xD5DBE0, width=2.4)
        c.pen([M(ellipse(106,226,58,74,.35))], INK, 21, .2, 1, (0,0)); c.pen([M(ellipse(106,226,58,74,.35))], 0xDD7F8C, 15, .25, 1, (0,0)); c.draw(M([(126,184),(142,154),(164,166),(146,200),(126,184)]), 0xDD7F8C, width=2)
    c.draw(ellipse(150,166,18), GOLD, width=2); shine(c, [(176,92),(192,54)])
@picture('pins')
def _(c):
    c.draw([(48,214),(60,128,150,128),(240,128,252,214),(230,268,150,268),(70,268,48,214)], 0xDD7480, width=2.6); c.pen([[(150,130),(104,190,112,264)],[(150,130),(196,190,188,264)],[(150,130),(150,266)]], 0x8A3344, 2.6, alpha=.7); c.draw([(150,140),(116,120,92,128),(118,146,104,166),(138,160,150,182),(162,160,196,166),(182,146,208,128),(184,120,150,140)], SAGE, width=2)
    for x, y, a, col in ((92,176,-.5,0xF7D27A),(206,170,.5,BLUE),(150,134,.05,CREAM),(122,146,-.25,LILAC),(182,142,.3,PINK)): x1, y1 = x+np.sin(a)*92, y-np.cos(a)*92; c.pen([[(x,y),(x1,y1)]], 0x7E838C, 3.4, .1, taper=(0,0)); c.draw(ellipse(x1,y1,22), col, width=1.8)
@picture('pattern')
def _(c):
    c.draw([(48,40),(236,34),(244,150,238,262),(46,268),(54,150,48,40)], 0xF4E3C3, width=2.6); q = [(98,76),(128,90,156,74),(186,82),(212,124),(188,140),(182,126),(188,232),(92,236),(98,128),(88,142),(66,124),(98,76)]; c.draw(q, 0xF6BFC5, width=2.4); inner = [(104,90),(130,102,152,86),(178,94),(174,220),(104,224),(104,90)]; pts = points(inner, 2); c.pen([pts[i:i+5] for i in range(0,len(pts)-5,9)], 0x8A4A55, 2.4, .2)
    c.pen([[(52,254),(236,248)]]+[[(60+i*14,254-i*.4),(60+i*14,(244 if i%4 else 236)-i*.4)] for i in range(13)], 0x8C6A48, 1.8); c.draw(turned(box(206,170,18,104,2),215,220,-.6), 0xE9B64C, width=2.2); t = turned([(206,274),(224,274),(215,296),(206,274)],215,220,-.6); c.draw(t, 0xF7DDBB, width=1.8)

def ball(c, x, y, r, color, dark):
    c.draw(ellipse(x,y,r*2), color, width=2.8)
    with c.clip(ellipse(x,y,r*2-3)):
        L = []
        for i in range(-3,4): o = i*r*.26; L += [[(x-r*1.1,y+o-r*.5),(x+o*.2,y+o-r*.15,x+r*1.1,y+o+r*.5)]]
        c.pen(L[:4], dark, 3, alpha=.75); c.pen([[(x-r*.2+i*r*.22,y-r*1.1),(x+r*.55+i*r*.2,y,x+r*.1+i*r*.22,y+r*1.1)] for i in range(4)], dark, 3, alpha=.75); c.pen([[(x-r*1.05,y+r*(.15+i*.2)),(x-r*.4,y+r*(.3+i*.24),x+r*.15,y+r*(1.0+i*.05))] for i in range(4)], dark, 3, alpha=.75)
    c.outline(ellipse(x,y,r*2), INK, 2.4); shine(c, [(x-r*.68,y-r*.2),(x-r*.58,y-r*.6,x-r*.2,y-r*.72)])
def needle(c, x0, y0, x1, y1, color=0xD9A268, knob=ROSE): c.pen([[(x0,y0),(x1,y1)]], INK, 13, .1, 1, (0,.12)); c.pen([[(x0,y0),(x1,y1)]], color, 9, .2, 1, (0,.12)); c.draw(ellipse(x0,y0,26), knob, width=2.2)
@picture('knitting')
def _(c): needle(c, 50, 46, 214, 238); needle(c, 250, 46, 86, 238); ball(c, 150, 178, 94, 0xE99AA6, 0xA84F62); c.pen([[(220,236),(262,250,256,274),(244,294,196,282),(120,276,64,288)]], 0xA84F62, 7, .2); c.pen([[(220,236),(262,250,256,274),(244,294,196,282),(120,276,64,288)]], 0xE99AA6, 4, .2)
@picture('yarn')
def _(c): ball(c, 202, 118, 62, BLUE, 0x5D87A6); ball(c, 92, 142, 62, 0xF3D08A, 0xB58A3A); ball(c, 164, 210, 72, 0xB7A0D2, 0x7C62A0); c.pen([[(226,248),(262,262,250,280),(200,298,60,284)]], 0x7C62A0, 5, .2)
@picture('needles')
def _(c):
    needle(c, 62, 40, 226, 262, 0xD9A268, SAGE); needle(c, 238, 40, 74, 262, 0xD9A268, SAGE)
    q = [(92,120),(208,120),(204,168,212,214),(88,214),(96,168,92,120)]; c.draw(q, 0xF2B3BF, width=2.6)
    with c.clip(q): c.pen([L for j in range(7) for i in range(9) for L in ([(90+i*15,122+j*14),(97+i*15,134+j*14)],[(104+i*15,122+j*14),(97+i*15,134+j*14)])], 0xB8596C, 2.6, .3)
    c.outline(q, INK, 2.4)
@picture('hook')
def _(c):
    def hook(x, y, a, col):
        P = lambda p: turned(p, 0, 0, a); S = lambda p: shift(P(p), x, y); c.draw(S([(-9,0),(-8,-74),(-12,-96,2,-104),(14,-106,16,-92),(4,-94),(2,-84,9,-74),(9,0),(-9,0)]), 0xD5DBE0, width=2.4); c.draw(S([(-11,0),(11,0),(15,60,10,122),(0,132,-10,122),(-15,60,-11,0)]), col, width=2.4); c.pen([S([(-4,14),(-6,60,-4,106)])], 0xFFFDF8, 4, alpha=.7)
    hook(96, 146, -.35, ROSE); hook(150, 128, 0, SAGE); hook(204, 146, .35, 0xE3BC68)
    c.flower(60, 252, 24, 0xF7C9D0, GOLD); c.flower(242, 254, 24, 0xDCCDEB, GOLD)
@picture('basket')
def _(c):
    c.pen([[(66,164),(70,30,150,30),(230,30,234,164)]], INK, 19, .1, 1, (0,0)); c.pen([[(66,164),(70,30,150,30),(230,30,234,164)]], 0xC99A66, 13, .3, 1, (0,0)); c.draw([(78,150),(70,96,120,104),(150,72,186,104),(236,96,222,150),(78,150)], 0xF7D9DC, width=2.4); q = [(40,146),(260,146),(246,262),(150,282,54,262),(40,146)]; c.draw(q, 0xD9AE74, width=2.8)
    with c.clip(q): c.pen([[(30,166+i*22),(150,178+i*22,270,166+i*22)] for i in range(6)], 0x8A5A3E, 2.6, alpha=.7); c.pen([[(60+i*30,140),(64+i*28.5,290)] for i in range(7)], 0x8A5A3E, 2.4, alpha=.55)
    c.draw(box(34,138,232,24,10), 0xC99A66, width=2.4); bow(c, 150, 170, .66, ROSE)
@picture('box')
def _(c): c.draw(box(48,132,204,140,6), 0xF1C9C4, width=2.8); shade(c, box(200,134,50,136)); c.draw(box(36,92,228,52,8), 0xE9A3AC, width=2.8); c.draw(box(134,94,32,178), CREAM, width=2.2); [c.flower(x,y,15,ROSE,GOLD) for x,y in ((86,184),(214,186),(90,240),(210,240))]; bow(c, 150, 88, .95, CREAM)
@picture('candle')
def _(c):
    c.glow(150, 62, 170, 150, 0xFBD67C, .7); c.draw([(150,24),(184,66,164,92),(150,102,136,92),(116,66,150,24)], 0xF5B34C, width=2.4); c.wash([(150,58),(164,78,150,92),(136,78,150,58)], 0xFFF1B8); c.pen([[(150,92),(150,126)]], INK, 4, .1); q = [(66,122),(234,122),(232,268),(150,284,68,268),(66,122)]; c.draw(q, 0xF4D8CC, width=2.8); c.draw(ellipse(150,122,168,36), 0xFFF9EE, width=2.4); c.pen([[(150,92),(150,122)]], INK, 4, .1); label(c, 106, 166, 88, 76); shine(c, [(80,150),(78,200,82,250)])
@picture('bath')
def _(c):
    c.draw(turned(box(54,150,192,112,26),150,200,-.05), 0xBFD9C0, width=2.8); c.draw(turned(ellipse(150,204,120,56),150,200,-.05), 0xD6E8D3, width=1.8); c.flower(150, 204, 28, PINK, GOLD)
    for x, y, r in ((86,138,56),(134,118,72),(190,132,58),(228,150,34),(112,86,30),(170,70,22),(212,86,18)): c.wash(ellipse(x,y,r), 0xEAF5F8); c.outline(ellipse(x,y,r), 0x7F9FAE, 2); shine(c, [(x-r*.26,y-r*.05),(x-r*.22,y-r*.3,x,y-r*.32)], w=3)
@picture('medicine')
def _(c):
    c.draw([(96,96),(100,44,150,44),(200,44,204,96),(184,96),(182,64,150,64),(118,64,116,96),(96,96)], 0xB9705F, width=2.4); c.draw(box(36,92,228,172,22), 0xF8EFE4, width=2.8); shade(c, box(214,100,46,156,18)); c.draw([(132,130),(168,130),(168,160),(198,160),(198,196),(168,196),(168,226),(132,226),(132,196),(102,196),(102,160),(132,160),(132,130)], SAGE, width=2.4)
@picture('jewellery')
def _(c):
    c.pen([[(70,44),(56,176,150,190),(244,176,230,44)]], 0x9A7434, 3, .1, taper=(0,0)); r = points([(70,44),(56,176,150,190),(244,176,230,44)], 17)
    for p in r: c.draw(ellipse(p[0],p[1],19), 0xFFF6EA, width=1.8)
    c.draw([(150,196),(176,232,168,254),(150,272,132,254),(124,232,150,196)], 0xE58C9C, width=2.4); shine(c, [(142,232),(138,246,146,256)], w=4); c.draw(ellipse(150,196,22), GOLD, width=2)
@picture('paint')
def _(c):
    c.draw([(150,54),(262,54,266,154),(262,214,204,204),(172,200,178,226),(182,264,130,258),(34,246,36,150),(42,54,150,54)], 0xDCAF7E, width=2.8); c.hatch([(150,54),(262,54,266,154),(262,214,204,204),(172,200,178,226),(182,264,130,258),(34,246,36,150),(42,54,150,54)], SOFT, 9, .1, 1.2, .3)
    for x, y, col in ((90,112,0xDD7480),(144,88,0xF3C95F),(200,104,0x8FB585),(226,150,0x82ABC9),(72,170,0xA78CC4)): c.draw([(x-22,y),(x-20,y-20,x+2,y-19),(x+26,y-16,x+21,y+4),(x+16,y+22,x-4,y+17),(x-24,y+18,x-22,y)], col, width=1.8, wet=.35)
    brush_(c, 214, 196, .7, 70, 26, 0x82ABC9, 0x9A5F48)

@picture('bag')
def _(c):
    c.pen([[(104,116),(100,34,150,34),(200,34,196,116)]], 0x7A4A3E, 8, .2, 1, (0,0)); q = [(62,108),(238,108),(256,268),(44,268),(62,108)]; c.draw(q, 0xF4DDBE, width=2.8); shade(c, poly((200,112),(236,112),(252,266),(206,266))); c.draw([(150,226),(100,190,104,164),(114,140,150,164),(186,140,196,164),(200,190,150,226)], 0xDD7480, width=2.4)

def cupboard(c, x, y, k):
    """The wardrobe in the app icon and on empty screens, with a shelf for each hobby."""
    B = lambda a, b, w, h, r=0: box(x+a*k, y+b*k, w*k, h*k, r*k); Q = lambda p: [tuple(v*k+(x if i % 2 == 0 else y) for i, v in enumerate(q)) for q in p]
    body, edge, inside = 0xF1BCC2, 0xE5A2AB, 0x9C5F62
    for a in (40, 238): c.draw(Q([(a,372),(a+34,372),(a+28,400),(a+6,400),(a,372)]), edge, width=2.6*k)
    c.draw(Q([(24,48),(60,44,84,26),(120,2,156,2),(192,2,228,26),(252,44,288,48),(288,64),(24,64),(24,48)]), edge, width=3*k); c.draw(B(30,60,252,318,4), body, width=3*k); c.draw(B(48,76,216,234,3), inside, width=2.4*k)
    for b in (150, 230): c.draw(B(48,b,216,11), 0xE9C9A4, width=2*k)
    # Top shelf: bottles. Middle: fabric and buttons. Bottom: yarn.
    c.draw(Q([(64,118),(110,118),(113,134,106,149),(68,149),(61,134,64,118)]), 0xFBE3DE, width=2*k); c.draw(B(60,104,54,16,4), GOLD, width=2*k); shine(c, Q([(68,124),(67,132,70,142)]), w=2.5*k); c.draw(B(124,96,24,53,4), SAGE, width=2*k); c.draw(B(129,84,14,14,2), GOLD, width=1.8*k); lipstick(c, x+176*k, y+149*k, .42*k); c.draw(Q([(202,104),(244,104),(250,130,240,149),(206,149),(196,130,202,104)]), LILAC, width=2*k); c.draw(B(210,92,26,14,2), CREAM, width=1.8*k)
    for i, col in enumerate((BLUE,0xF7E3B8,0xE9909C)): c.draw(B(62+i*3,212-i*17,84,17,6), col, width=2*k)
    c.draw(B(166,190,32,32,2), 0xDD7480, width=2*k); c.pen([Q([(166,196+i*7),(198,194+i*7)]) for i in range(4)], 0x9A4353, 1.6*k); c.draw(B(161,184,42,8,2), GOLD, width=1.6*k); c.draw(B(161,220,42,9,2), GOLD, width=1.6*k); c.draw(Q(ellipse(230,210,34)), 0xF3D08A, width=2*k); [c.wash(Q(ellipse(230+d*6,210,5)), 0x5A342C, wob=0) for d in (-1,1)]
    ball(c, x+92*k, y+280*k, 27*k, 0xE99AA6, 0xA84F62); ball(c, x+148*k, y+283*k, 25*k, BLUE, 0x5D87A6); needle(c, x+240*k, y+252*k, x+196*k, y+304*k) if k > 1.2 else None; ball(c, x+208*k, y+280*k, 28*k, 0xF3D08A, 0xB58A3A)
    c.draw(B(44,320,224,46,5), body, width=2.6*k); c.pen([Q([(156,322),(156,364)])], INK, 2*k, alpha=.7); [c.draw(Q(ellipse(a,343,13)), GOLD, width=1.8*k) for a in (100,212)]
    for d in (-1, 1):
        M = lambda p: Q([tuple(156+d*(v) if i % 2 == 0 else v for i, v in enumerate(q)) for q in p]); c.draw(M([(126,62),(190,40),(190,340),(126,318),(126,62)]), body, width=3*k); c.draw(M([(138,82),(178,68),(178,180),(138,184),(138,82)]), 0xF9DDDD, width=2*k); c.draw(M([(138,202),(178,198),(178,314),(138,300),(138,202)]), 0xF9DDDD, width=2*k); fx, fy = M([(158,126)])[0]; c.flower(fx, fy, 19*k, ROSE, GOLD); c.leaf(fx+4*k, fy+16*k, 24*k, 1.1); c.leaf(fx-4*k, fy+16*k, 24*k, 2.0); hx, hy = M([(180,190)])[0]; c.draw(ellipse(hx, hy, 11*k), GOLD, width=1.8*k)
@picture('armoire')
def _(c): cupboard(c, 150-156*.72, 6, .72)

def icon():
    c = Canvas(512, 512, 2, 3, 0xFFFAF0); c.wash(box(-20,-20,552,552), 0xC9DCC3, wet=.45, grain=.12, edge=0, wob=0); c.glow(256, 240, 560, 540, 0xFDF6E3, .75); c.glow(256, 474, 440, 60, 0x5E7355, .55)
    cupboard(c, 256-156*1.1, 36, 1.1); return c
def finish(c, size):
    a = c.px[..., 3:]; rgb_ = np.where(a > 1e-4, c.px[..., :3]/np.maximum(a,1e-4), 0); im = Image.fromarray((np.clip(np.concatenate([rgb_,a],2),0,1)*255+.5).astype('uint8'), 'RGBA'); return im.resize((size,size), Image.LANCZOS)
def make(name):
    c = Canvas(300, 300, 2, 7+len(name)); PICTURES[name](c); im = finish(c, 480)
    import imagequant; im = imagequant.quantize_pil_image(im, dithering_level=1.0, max_colors=256, min_quality=0, max_quality=100)
    d = ASSETS/f'{name}.imageset'; d.mkdir(parents=True, exist_ok=True); im.save(d/f'{name}.png'); (d/'Contents.json').write_text(json.dumps({'images':[{'filename':f'{name}.png','idiom':'universal'}],'info':{'author':'xcode','version':1}}))
if __name__ == '__main__':
    names = sys.argv[1:] or list(PICTURES)+['icon']
    if 'icon' in names:
        names.remove('icon'); d = ASSETS.parent/'AppIcon.appiconset'; d.mkdir(parents=True, exist_ok=True); finish(icon(), 1024).convert('RGB').save(d/'AppIcon.png'); (d/'Contents.json').write_text(json.dumps({'images':[{'filename':'AppIcon.png','idiom':'universal','platform':'ios','size':'1024x1024'}],'info':{'author':'xcode','version':1}}))
    with Pool(4) as pool: pool.map(make, names, 1)
    print(len(names), 'pictures')
