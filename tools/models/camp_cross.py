"""blender -b -t 2 -P tools/models/camp_cross.py"""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
from camp import face, rod, save, WOOD, IRON, ROPE, Random

def beam(start,end,width,depth,axis=1,center=(0,0,0),tile=WOOD,n=6):
    rng=Random(axis)
    corners=[(-1,-.83),(-.78,-1),(.89,-1),(1,-.86),(1,.82),(.8,1),(-.85,1),(-1,.78)]
    for j in range(n+1):
        ring=[]
        for x,z in corners:
            p=[x*width*.5*rng.uniform(.945,1),z*depth*.5*rng.uniform(.94,1)]
            p.insert(axis,start+(end-start)*j/n)
            ring.append(tuple(a+b for a,b in zip(p,center)))
        if j:
            for i in range(8):
                face([prev[i-1],prev[i],ring[i],ring[i-1]],tile)
        if j in (0,n):
            for i in range(1,7):
                face([ring[0],ring[i],ring[i+1]],tile)
        prev=ring

if __name__=='__main__':
    beam(-.4,3.1,.17,.17,n=10)
    beam(-.95,.95,.17,.17,0,(0,2.45,0))
    for i in range(4):
        for s in (-1,1):
            rod((-.117,2.45+s*.116,.065-i*.027),(.117,2.45-s*.116,.077-i*.027),.009,ROPE,4)
    save('cross',600)
    rod((0,0,0),(0,.337,0),.018,WOOD,8,.014)
    beam(-.076,.064,.057,.049,2,(0,.321,0),IRON,2)
    rod((0,.321,.059),(0,.321,.085),.027,IRON,8,.032)
    save('hammer',350)
    rod((0,0,0),(0,.133,0),.001,IRON,4,.008)
    rod((0,.133,0),(0,.14,0),.015,IRON,7,.017)
    save('nail',80)
