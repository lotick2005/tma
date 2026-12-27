"""blender -b -t 2 -P tools/models/camp_props_2.py"""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from camp_craft import *


def slab(x,w,d,y,h,t,jar=False):
    # Four quadrants, with vertices at the corners of the outer rectangle.
    outer=[]
    opening=[]
    for i in range(24):
        a=tau*i/24
        u,v=cos(a),sin(a)
        scale=.5/max(abs(u),abs(v))
        outer.append(Vector((x+w*u*scale,y,d*v*scale)))
        if jar:
            opening.append(Vector((x+.15*u,y,.15*v)))
        else:
            opening.append(Vector((x+.135*u,y,.125*v+.04)))
    if not jar:
        for i,u in enumerate([-.047,-.045,0,.045,.047]):
            opening[16+i]=Vector((x+u,y,[-.087,-.2,-.228,-.2,-.087][i]))
    drop=Vector((0,h,0))
    for i,p in enumerate(outer):
        q=outer[i-1]
        a,b=opening[i-1],opening[i]
        face([q,a,b,p],t)
        face([p-drop,b-drop,a-drop,q-drop],STONE if jar else WOOD)
        face([a,a-drop,b-drop,b],CLAY if jar else END)
        if abs(p.x-q.x)>.00001:
            face([q,p,p-drop,q-drop],t)
    if jar:
        # Recessed mouth with thick rolled rim.
        lip=[]
        for r,y in [(.164,.938),(.162,.977),(.15,.979),(.13,.979),(.132,.94),(.145,.856)]:
            ring=[(x+r*cos(tau*i/24),y,-r*sin(tau*i/24)) for i in range(24)]
            if lip:join(lip,ring,CLAY if y>.94 else INK)
            lip=ring
        rod((x,.847,0),(x,.858,0),.146,DARK,24)


for x in [-.8,-.18,.44]:
    slab(x,.62,.62,.94,.085,MARBLE,True)
for x,w in [(-1.155,.09),(.975,.45)]:
    box((x,.8975,0),(w,.085,.62),MARBLE)
box((0,.4275,0),(2.36,.855,.59),STONE)
for j in range(2):
    for i in range(5):
        box(((i-2)*.47,.252+j*.37,0),(.465,.36,.60),MARBLE)
for y in [.055,.438,.811]:
    box((0,y,0),(2.39,.027,.61),CLAY)
save("bar_counter",2500)


def scratches(y,z,scale):
    for j in range(4):
        for i in range(9):
            x=(i-4.4)*.06*scale
            h=y+(.128-j*.087)*scale
            face([(x,h,z),(x+.004*scale,h+rng.uniform(.023,.055)*scale,z),
                  (x+rng.uniform(.006,.017)*scale,h+.012*scale,z)],LINEN if i%3 else DARK)


for i in range(3):
    box((0,1.34+.16*i,-.023),(.68,.158,.046))
for x in [-.31,.31]:
    rod((x,1.5,-.047),(x,1.5,-.052),.012,IRON)
scratches(1.48,-.0461,1)
save("price_board",300)

tube([(0,2.12,0),(0,2.12,-.28),(0,2.09,-.323),(0,2.057,-.271),(0,2.083,-.249)],.012)
for i in range(3):
    a=tau*i/3
    rod((0,2.08,-.28),(.094*cos(a),1.946,-.24+.09*sin(a)),.004,BRONZE,5)
cup=tube([(0,y,-.24) for y in [1.84,1.855,1.93,1.951,1.967,1.969,1.933]],
         [.043,.06,.098,.092,.10,.085,.078],RED,18,False)
cap(cup[0][::-1],CLAY)
rod((0,1.93,-.24),(0,1.942,-.24),.082,DARK,16)
rod((0,1.94,-.24),(0,1.978,-.24),.008,INK)
save("lamp_red",600)

rod((0,0,-.05),(0,.014,-.05),.075,BRONZE,24)
rod((0,.014,-.05),(0,.016,-.05),.067,TRIM,24)
tube([(0,.01,z) for z in [.015,.037,.046,.09,.11,.122]],
     [.009,.01,.006,.008,.01,.005],BRONZE,8)
save("mirror",400)


def fold(y,w,d,h,t):
    box((0,y+h*.45,0),(w,h*.9,d),t)
    skin((0,y+h*.92,0),w,d,t,h*.05,6,3)
    rod((-.49*w,y+h*.5,-d*.49),(.49*w,y+h*.5,-d*.49),h*.46,t)


for i in range(4):fold(i*.03,.35,.246,.03,WHITE)
save("shroud_folded",300)

for i in range(5):
    box((.25*i-.5,.86,-.15),(.04,1.72,.3))
for j in range(7):
    box((0,.02+.28*j,-.15),(1,.04,.3))
box((0,.86,-.009),(1,.66*2.5,.018),INK)
for j in range(6):
    for i in range(4):
        if (j,i) in [(0,2),(4,1),(3,3),(2,0)]:continue
        x=(i-1.5)*.25
        r=rng.uniform(.057,.092)
        y=.04+.28*j+r
        z=rng.uniform(-.292,-.235)
        rod((x,y,-.025),(x,y,z),r,LINEN if (i+j)%3 else WHITE,10)
        rod((x,y,z),(x,y,z-.005),r*.44,END,8)
        rod((x,y,z-.005),(x,y,z-.007),r*.20,DARK,6)
        if (i+j)%2:
            box((x,y-r*.74,z-.011),(.047,.112,.008),WHITE)
            box((x,y-r*.74,z-.016),(.025,.013,.002),STAIN)
for x in [-.12,.14]:
    rod((x,.105,-.038),(x+.048,.052,-.288),.047,WHITE,8)
save("scroll_rack",2500)

for x in [-.55,.55]:
    box((x,.95,.021),(.09,1.9,.058))
for j in range(5):
    box((0,1.09+j*.18,-.029),(1.4,.176,.042))
    for x in [-.55,.55]:rod((x,1.09+j*.18,-.05),(x,1.09+j*.18,-.056),.018,IRON)
for x in [-.29,.29]:
    box((x,1.45,-.053),(.49,.57,.004),LINEN)
    for j in range(8):
        box((x,1.62-j*.048,-.056),(rng.uniform(.17,.38),.009,.001),INK)
    rod((x,1.69,-.056),(x,1.69,-.059),.034,STAIN)
save("notice_camp",700)

for j,count in enumerate([4,3]):
    for i in range(count):
        z=.238*(i-(count-1)*.5)
        y=.099+j*.198
        box((0,y,z),(1.9,.198,.183))
        for k in range(6):
            x=rng.uniform(-.86,.86)
            face([(x,y+.1,z-.091),(x+.025,y+.1,z+.02),(x+.04,y+.1,z-.091)],INK)
        if j==1:
            for k in range(8):
                x=.6+rng.uniform(-.14,.11)
                box((x,.397,z+rng.uniform(-.05,.05)),(.065,.003,.036),STAIN)
rod((.6,.395,0),(.6,.418,0),.006,IRON)
rod((.6,.418,0),(.6,.425,0),.014,IRON)
save("cross_beams",1200)

for i,t in enumerate([RED,LINEN,STAIN,RED,RED]):
    fold(.058*i,.44,.333,.058,t)
box((0,.297,0),(.07,.014,.35),LEATHER)
for x in [-.036,.036]:box((x,.31,-.07),(.009,.009,.06),TRIM)
for z in [-.098,-.042]:box((0,.31,z),(.076,.009,.008),TRIM)
save("tunics_folded",600)


def bale(x,y,z,w,h,d,n):
    rings=[]
    for elevation,r in [(0,.87),(.28,1),(.72,.76),(1,.32)]:
        ring=[]
        for i in range(n):
            a=-tau*i/n
            k=r*rng.uniform(.85,1.04)
            ring.append(Vector((x+w*k*cos(a),y+elevation*h*rng.uniform(.91,1),z+d*k*sin(a))))
        if rings:join(rings[-1],ring,HAY)
        rings.append(ring)
    cap(rings[0][::-1],HAY)
    cap(rings[-1],HAY)
    for i in range(n):
        base=rings[1][i]
        for j in range(3):
            tip=rings[2][i]+Vector((w*cos(-tau*i/n)*.34,h*.16,d*sin(-tau*i/n)*.32))
            tip+=Vector((w*rng.uniform(-.25,.25),0,d*rng.uniform(-.25,.25)))
            blade=[base,base.lerp(rings[1][i-1],.27),tip]
            face(blade,HAY)
            face(blade[::-1],LINEN if j==2 else HAY)


bale(0,0,0,1.09,.86,.82,18)
for i in [-1,0,1]:bale(i*.42,.47,i*.12,.45,.57-abs(i)*.07,.42,10)
for i in range(8):
    a=tau*i/8
    bale(.78*cos(a),0,.56*sin(a),.38,rng.uniform(.42,.85),.30,9)
# Keep stray stalks inside the allocated hiding spot.
xs, zs, _ = zip(*camp.verts)
def fit(a, coords, width):
    return width*((a-min(coords))/(max(coords)-min(coords))-.5)
camp.verts[:]=[(fit(x,xs,2.35),fit(z,zs,1.73),y) for x,z,y in camp.verts]
save("hay_pile",2000)

for x in [-.54,.54]:
    for s in [-1,1]:
        rod((x,.025,s*.227),(x,.625,-s*.235),.045)
    rod((x-.06,.32,0),(x+.06,.32,0),.026,IRON)
rod((-.63,.25,0),(.63,.25,0),.041)
box((0,.39,0),(1.4,.046,.33))
for s in [-1,1]:
    box((0,.50,s*.185),(1.4,.223,.037))
    box((s*.68,.50,0),(.04,.22,.35))
for i in range(4):bale((i-1.5)*.298,.475,0,.205,.26,.18,12)
save("manger",1200)

for x in [-.88,0,.88]:
    slab(x,.88,.52,.46,.075,WOOD)
for x in [-1.335,1.335]:box((x,.4225,0),(.03,.075,.52))
for x in [-1.302,-.44,.44,1.302]:
    box((x,.1925,0),(.09,.385,.49),STONE)
box((0,.175,.237),(2.6,.35,.042))
save("latrine_bench",900)

rod((0,.004,0),(.18,.64,.05),.012)
tube([(.18+.28*(y-.64),y,.05) for y in [.571,.59,.63,.684,.71]],
     [.031,.051,.056,.05,.024],HAY,10)
for j in range(9):
    a=tau*j/9
    y=rng.uniform(.61,.673)
    p=Vector((.18+.28*(y-.64),y,.05))
    rod(p,p+Vector((.054*cos(a),0,.054*sin(a))),.01,END,4)
save("sponge_stick",300)
