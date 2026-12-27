"""Общий набор примитивов для двух независимых партий. Координаты Godot, метры."""
from math import sin,cos,tau,pi,sqrt
from mathutils import Vector
from random import Random
import bpy
import camp

WOOD,END,LEATHER,IRON,BRONZE,TRIM,LINEN,WHITE,RED,STAIN,CLAY,HAY,DARK,STONE,MARBLE,INK=range(16)
rng=Random(72)


def atlas(name):
    rnd=Random(190)
    colors=[(106,64,39),(130,85,49),(87,44,24),(69,68,67),(147,92,42),(190,141,72),
            (164,133,91),(196,177,142),(121,26,19),(72,12,8),(152,58,32),(160,117,54),
            (31,21,17),(106,88,68),(175,137,109),(55,36,23)]
    seeds=[(rnd.randrange(64),rnd.randrange(64),rnd.choice([-45,8,19,-9,32])) for _ in range(52)]
    pixels=[]
    for j in range(256):
        for i in range(256):
            x,y=i%64,j%64
            k=i//64+4*(j//64)
            c=colors[k]
            d=rnd.randrange(-3,4)*3
            if k in (WOOD,HAY):
                f=x+sin(y*.17+x*.2)+(2*sin(y*.26+x) if k==HAY else .1*y)
                d+=13*sin(f*2.7)+7*sin(f*.34)
                if (int(f)%17==1 and y<32) or (x<2 and k==WOOD):d-=29
            if k==END:d+=13*cos(sqrt((x-30)**2+1.6*(y-24)**2)*1.4)
            if k in (IRON,TRIM,BRONZE):
                d+=11*cos(x*.23)+6*sin(y*.21+x*.1)
                if min(x,y,63-x,63-y)<2:d+=28
                if k==BRONZE and sin(.18*x)+cos(y*.32)+d*.018>1.46:c=(69,86,61)
            if k in (WHITE,LINEN,RED):
                d+=4*(x%2+y%2)+8*sin(.45*x+.025*y)
                if x in (4,8,54,58):d-=34
            if k==LEATHER and x in (2,61):d+=45 if y%6<4 else -22
            if k==MARBLE:
                a,b=sorted(((x-u)**2+(y-v)**2,t) for u,v,t in seeds)[:2]
                d+=a[1] if b[0]-a[0]>13 else -88
            pixels.extend([*(max(4,min(249,int(v+d)))/255 for v in c),1])
    im=bpy.data.images.new(name,256,256,alpha=False)
    im.pixels[:]=pixels
    im.pack()
    return im

camp.atlas=atlas


def face(points,t,uv=None):
    n=len(points)
    camp.faces.append(tuple(range(len(camp.verts),len(camp.verts)+n)))
    camp.verts.extend((x,-z,y) for x,y,z in points)
    camp.weights.extend([0]*n)
    for u,v in uv or [(0,0),(1,0),(1,1),(0,1)][:n]:
        camp.texels.append(((64*(t%4)+1+62*u)/256,(64*(t//4)+1+62*v)/256))


def box(p,size,t=WOOD):
    v=[tuple(a+b*s*.5 for a,b,s in zip(p,size,(i,j,k))) for k in (-1,1) for j in (-1,1) for i in (-1,1)]
    for q in [(0,2,3,1),(4,5,7,6),(0,4,6,2),(1,3,7,5),(2,6,7,3),(0,1,5,4)]:
        axis=max(range(3),key=size.__getitem__)
        side=[v[i] for i in q]
        if side[0][axis]!=side[1][axis]:side=side[1:]+side[:1]
        face(side,END if t==WOOD and len({a[axis] for a in side})==1 else t)


def join(a,b,t):
    for i in range(len(a)):
        face([a[i-1],a[i],b[i],b[i-1]],t)


def cap(r,t):
    for i in range(1,len(r)-1):face([r[0],r[i],r[i+1]],t)


def tube(points,r,t=IRON,n=6,closed=True):
    pts=list(map(Vector,points))
    rings=[]
    for i,p in enumerate(pts):
        axis=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        if not i:u=axis.orthogonal().normalized()
        v=axis.cross(u).normalized()
        u=v.cross(axis)
        radius=r[i] if isinstance(r,list) else r
        ring=[p+radius*(u*cos(tau*k/n)+v*sin(tau*k/n)) for k in range(n)]
        if i:join(rings[-1],ring,t)
        rings.append(ring)
    if closed:
        cap(rings[0][::-1],END if t==WOOD else t)
        cap(rings[-1],END if t==WOOD else t)
    return rings


def rod(a,b,r,t=WOOD,n=6):
    tube([a,b],r,t,n)


def skin(p,w,d,t,amp=.006,n=10,m=5):
    x,y,z=p
    def point(i,j):
        return (x+w*(i/n-.5),y+amp*(sin(i*2.2+j*.37)+.33*cos(j+i)),z+d*(j/m-.5))
    for j in range(m):
        for i in range(n):
            q=[(i,j),(i,j+1),(i+1,j+1),(i+1,j)]
            face([point(a,b) for a,b in q],t,[(a/n,b/m)for a,b in q])


def save(name,limit=5000):
    if name not in ("price_board","lamp_red","scroll_rack","sponge_stick","cornu"):
        floor=min(v[2] for v in camp.verts)
        camp.verts[:]=[(x,y,z-floor) for x,y,z in camp.verts]
    lo,hi=zip(*[(min(a),max(a)) for a in zip(*[(x,y,-z)for x,z,y in camp.verts])])
    print('BOUNDS',name,*[round(x,3)for x in lo+hi])
    camp.save(name,limit)
