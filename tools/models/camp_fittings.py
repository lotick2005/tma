"""blender -b -t 2 -P tools/models/camp_fittings.py"""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from camp import rod,face,save,WOOD,IRON,GOLD,ROCK,RED,pi,sin,cos
from camp_cross import beam

def band(y,h,r,t,end=None):
    rod((0,y,0),(0,y+h,0),r,t,10,end)

def disc(x,y,z,r,thickness,t):
    rod((x,y,z),(x,y,z-thickness),r,t,10)

band(0,2.5,.034,WOOD)
band(0,.23,.04,IRON)
for y in (1.21,1.32,2.17,2.44):
    band(y,.058,.052,GOLD)
for y in (1.46,1.72,1.98):
    disc(0,y,-.021,.116,.032,GOLD)
    disc(0,y,-.053,.091,.012,IRON)
    disc(0,y,-.065,.077,.014,GOLD)
    disc(0,y,-.079,.032,.016,GOLD)
rod((-.29,2.18,0),(.29,2.18,0),.021,GOLD)
for s in (-1,1):
    for i in range(4):
        x=s*(.21+.014*i)
        rod((x,2.18,0),(x+s*.021,1.68+.037*i,-.023*sin(i)),.015,RED,4,.023)
band(2.51,.062,.059,GOLD,.076)
beam(2.564,2.74,.184,.061,tile=GOLD,n=1)
for i,length in enumerate((.142,.177,.16,.118)):
    x=(i-1.5)*.045
    rod((x,2.718,0),(x*1.24,2.738+length,-.016),.024,GOLD,6,.016)
rod((-.073,2.61,0),(-.157,2.738,-.048),.035,GOLD,6,.019)
save('signum',1200)

for y,top,size in [(0,.106,.5),(.106,.154,.456),(.154,.187,.412),
                   (.187,.804,.377),(.804,.844,.418),(.844,.888,.459),(.888,.971,.5)]:
    beam(y,top,size,size,tile=ROCK,n=1)
# A soot-blackened centre with a broken, mottled border.
for j in range(3):
    for i in range(18):
        def point(k,m):
            a=pi*k/9
            r=[0,.114,.163,.202][m]*(1+.078*sin(a*7))
            return r*cos(a),.972+.009*m,r*sin(a)
        poly=[point(i,j),point(i,j+1),point(i+1,j+1),point(i+1,j)]
        face(poly[1:] if j==0 else poly,IRON if j==0 or (j==1 and i%3) else ROCK)
save('camp_altar',800)

band(0,.477,.218,WOOD,.184)
for y,r in [(.067,.22),(.378,.197)]:band(y,.044,r,IRON)
beam(.477,.532,.332,.238,tile=IRON,n=1)
band(.532,.103,.119,IRON,.078)
band(.635,.056,.078,IRON,.121)
beam(-.183,.223,.087,.164,0,(0,.73,0),IRON,1)
rod((-.166,.724,0),(-.355,.747,0),.066,IRON,8,.014)
for x in (-.132,.132):
    rod((x,.532,0),(x,.559,0),.017,IRON)
save('anvil',600)
