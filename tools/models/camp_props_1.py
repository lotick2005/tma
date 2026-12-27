"""blender -b -t 2 -P tools/models/camp_props_1.py"""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from camp_craft import *

# Корну. Внутренность раструба с тёмным горлом и завальцованным краем.
def arc(a):
    return Vector((.44*cos(a),.5+.44*sin(a),0))

pts=[arc(-1.318+5.34*i/52)for i in range(53)]
pts[0]=Vector((.11,.07,0))
pts[-1]=Vector((-.28,.16,0))
pts[-2]=Vector((-.328,.190,0))
radii=[.012+.033*(i/52)**1.35 for i in range(53)]
radii[-6:]=[.047,.051,.056,.069,.101,.18]
rings=tube(pts,radii,BRONZE,16,False)
inside=tube(pts[-6:],[r-.006 for r in radii[-6:]],DARK,16,False)
for i in range(5):join(inside[i+1],inside[i],BRONZE if i>=3 else DARK)
cap(inside[0],DARK)
join(rings[-1],inside[-1],TRIM)
for i in (0,5,14,24,33,40,46,49,51,52):
    v=(pts[min(52,i+1)]-pts[max(i-1,0)]).normalized()
    tube([pts[i]-.006*v,pts[i]+.006*v],radii[i]+.004,TRIM,16,False)
tube([(.11,.07,0),(.098,.067,0),(.091,.065,0)],[.016,.025,.024],TRIM,12)
rod((-.36,.26,0),(.30,.8,0),.026,WOOD,10)
for x in (-.35,-.18,-.15,-.12,-.09,-.06,-.03,.0,.27):
    a=Vector((x,.26+(x+.36)*.54/.66,0))
    rod(a,a+Vector((.021,.0172,0)),.03,LEATHER if -.2<x<.1 else TRIM,8)
save('cornu',3000)


def trestle(x,h,d):
    for s in (-1,1):
        rod((x,.01,s*d),(x,h,-s*.068),.042,WOOD,6)
    rod((x-.064,h*.81,0),(x+.064,h*.81,0),.022,IRON)
    box((x,.21,0),(.06,.046,1.56*d))

for s in (-1,1):trestle(s*.362,1.01,.24)
box((0,.97,0),(.86,.06,.085))
box((0,.19,0),(.79,.07,.07))
for x in (-.3,.3):box((x,.982,0),(.125,.068,.10),LEATHER)
save('cornu_stand',600)

# Парные калиги. Ремешки — двусторонние полосы, подошва цельная.
for s in (-1,1):
    x=.066*s
    base=[(-.053,-.103),(-.035,-.14),(.034,-.14),(.06,-.09),(.046,.107),(.031,.14),(-.035,.14),(-.046,.1)]
    sole=[(x+a,.024,z)for a,z in base]
    low=[(x+a,0,z)for a,z in base]
    cap(sole[::-1],DARK)
    cap(low,LEATHER)
    join(sole,low,LEATHER)
    for i in range(4,7):
        a,b=base[i],base[(i+1)%8]
        face([(x+p[0],y,p[1]) for p,y in [(a,.023),(a,.15),(b,.15),(b,.023)]],LEATHER)
    for z,h in ((-.092,.059),(-.05,.076),(-.009,.095),(.043,.142),(.087,.157)):
        strip=[(x+cos(pi*i/4)*.05,.021+(h-.021)*sin(pi*i/4),z)for i in range(5)]
        for a,b in zip(strip,strip[1:]):
            c=Vector((0,0,.019))
            face([a,b,Vector(b)+c,Vector(a)+c],LEATHER)
    for side in (-1,1):
        for z in (-.105,-.051,.004,.079):
            a=x+side*.043
            face([(a-.006,.026,z),(a,.026,z+.012),(a+.006,.026,z),(a,.026,z-.012)],TRIM)
        rod((x+side*.048,.02,.105),(x+side*.048,.144,.048),.01,LEATHER,4)
save('boots',300)

for z in (-.193,.193):
    for s in (-1,1):
        tube([(s*.23,.013,z),(s*.14,.16,z),(0,.255,z),(-s*.14,.35,z),(-s*.225,.461,z)],.034,WOOD,8)
    rod((0,.255,z-.032),(0,.255,z+.032),.037,TRIM,8)
for x in (-.235,.235):rod((x,.457,-.225),(x,.457,.225),.032)
for i in range(14):
    def sling(i,z):return ((i/14-.5)*.49,.484-.04*sin(i*pi/14),z)
    face([sling(i,-.21),sling(i,.21),sling(i+1,.21),sling(i+1,-.21)],LEATHER)
save('sella',900)

rod((0,0,0),(0,2.77,0),.032)
rod((-.39,2.62,0),(.39,2.62,0),.029,TRIM)
tube([(0,2.72,0),(0,2.78,0),(0,2.9,0)],[.018,.06,.002],BRONZE,6)
def flag(i,j):
    return ((i/20-.5)*.703,2.62-j*.09-.034*sin(i*pi/20),-.027+.023*sin(i*1.72+j*.42))
for i in range(20):
    for j in range(9):
        q=[(i,j),(i+1,j),(i+1,j+1),(i,j+1)]
        face([flag(a,b) for a,b in q],TRIM if j==7 or i in (1,18) else RED,[(a/20,b/9)for a,b in q])
    p=Vector(flag(i,9))
    rod(p,p+Vector((.006,-rng.uniform(.063,.093),0)),.008,TRIM,4)
save('vexillum',1200)

for x in (-.724,.724):trestle(x,1.23,.339)
for y,z in ((.109,0),(1.17,.071)):box((0,y,z),(1.62,.093,.091))
for i in range(6):
    x=(i-2.5)*.231
    for s in (-1,1):rod((x+s*.05,1.19,.07),(x+s*.05,1.21,-.073),.012,IRON)
    if i==4:continue
    rod((x,.005,-.103),(x,1.39,0),.021)
    box((x,1.34,0),(.052,.126,.055))
    rod((x,1.368,0),(x,1.967,.044),.012,IRON)
    tube([(x,1.94,.04),(x,1.974,.043),(x,2.05,.05)],[.011,.03,.001],IRON,4)
save('pila_rack',1800)

rod((0,0,0),(0,1.98,0),.071,WOOD,9)
for y in (.1,1.76,1.88):rod((0,y,0),(0,y+.056,0),.079,IRON,9)
for i in range(10):
    def polar(j,y,r):return (r*cos(tau*j/10),y,r*sin(tau*j/10))
    rod(polar(i,1.92,.055),polar(i,2.25,.182),.013,IRON,5)
    for y,r in [(2.09,.12),(2.24,.177)]:rod(polar(i,y,r),polar(i+1,y,r),.013,IRON,4)
    rod(polar(i,1.99,.039),polar(i,rng.uniform(2.2,2.292),.106),.031,DARK,5)
save('torch_post',700)

for name,w,d,h,levels in [('bunk',.88,1.98,1.7,[.52,1.38]),('cot',.85,1.9,.47,[.4]),('pallet',.78,1.96,.14,[.09])]:
    if name!='pallet':
        for s in (-1,1):
            for l in (-1,1):
                box((s*(w-.056)/2,h/2,l*(d-.056)/2),(.056,h,.056))
            for y in levels:
                box((s*(w-.045)/2,y-.134,0),(.045,.082,d))
                box((0,y-.134,s*(d-.05)/2),(w,.082,.05))
                for i in range(7):
                    box((s*(w-.05)/2,y-.13,(i-3)*.255),(.053,.093,.043),LEATHER)
    for y in levels:
        box((0,y-.045,0),(w if name=="pallet" else w-.066,.09,d if name=="pallet" else d-.074),LINEN)
        skin((0,y+(.0 if name=="pallet" else .004),0),w if name=="pallet" else w-.055,d if name=="pallet" else d-.06,WHITE if name=='cot' else LINEN,.003 if name=="pallet" else .005,9,10)
        rod((-.29,y+.019,.168-d/2),(.29,y+.019,.168-d/2),.034,WHITE,9)
        if name=='cot':
            for j in range(5):
                skin((-.046,y+.013+j*.006,.46+j*.064),.67,.099,WHITE,.009,14,2)
            for i in range(12):
                a=tau*i/12
                p=(.081,.417,-.206)
                face([p,(.08+.115*cos(a),.418,-.206+.15*sin(a)),(.08+.115*cos(a+.53),.418,-.206+.15*sin(a+.53))],STAIN)
    save(name,dict(cot=1500,pallet=400,bunk=2200)[name])

box((0,.004,0),(.42,.008,.27),LEATHER)
for x in (-.136,.135):
    rod((x-.062,.016,-.095),(x+.057,.016,-.095),.007,TRIM)
for i in range(6):
    x=(i-2.5)*.065
    rod((x,.016,.112),(x,.016,-.029),.009,BRONZE,7)
    if i==0:
        for s in (-1,1):rod((x,.017,.09),(x+.025*s,.017,-.089),.004,IRON)
    elif i==5:
        face([(x-.009,.018,0),(x+.012,.018,.002),(x+.016,.018,-.064),(x-.009,.018,-.112)],IRON)
    else:
        tube([(x,.016,0),(x,.016,-.075),(x+.016,.016,-.093),(x+.024,.016,-.068)],.003,TRIM,5)
save('medic_tools',900)
for x in (-.155,0,.155):
    rod((x-.063,.05,-.067),(x+.063,.05,-.067),.05,WHITE,12)
    for s in (-1,1):rod((x+s*.063,.05,-.067),(x+s*.065,.05,-.067),.012,DARK)
skin((.155,.008,.043),.12,.157,WHITE,.004,8,4)
save('bandages',500)
