"""Запуск из корня проекта через python tools/models/camp_acts.py."""
from camp_motion import np, R, tilt, align, norm, unit, sin, cos, tau, export


def pose(name,t,duration,rig):
    rest,rot,parent=rig
    offset={j:rest[j]-rest[p] for j,p in parent.items()}
    pos={33:np.zeros(3)}
    delta={33:R.identity()}

    def place(j,r=None):
        p=parent[j]
        pos[j]=pos[p]+delta[p].apply(offset[j])
        delta[j]=delta[p] if r is None else r

    def reach(j,target,pole):
        place(j)
        v=np.asarray(target)-pos[j]
        a,b=norm(offset[j-1]),norm(offset[j-2])
        d=np.clip(norm(v),abs(a-b)+.002,a+b-.0003)
        f=unit(v)
        side=unit(pole-f*np.dot(pole,f))
        x=(d*d+a*a-b*b)/(2*d)
        upper=f*x+side*np.sqrt(max(0,a*a-x*x))
        delta[j]=align(offset[j-1],upper)
        place(j-1,align(offset[j-2],f*d-upper))
        place(j-2)

    u=t/duration
    w=tau*u
    def move(a,b):
        x=max(0,min(1,(u-a)/(b-a)))
        return x*x*(3-2*x)
    def arc(a,b,c,d):
        return move(a,b)-move(c,d)

    rank=name.startswith('rank')
    rinse=name=='wring_cloth'
    tuck=name=='tuck_blanket'
    wash=name=='wash_body'
    bow=name=='kneel_light_b'
    nod=yaw=roll=lean=shift=0
    pulse=sin(w*2-.5)+.28*sin(w*3)
    if rank:
        raise_head=arc(.12,.49,.59,.94) if name.endswith('_b') else 0
        lean=2+.23*pulse
        nod=29-34*raise_head+.52*sin(w-.4)
        yaw=17*arc(.28,.61,.68,.94)*int(name.endswith('_b'))
    elif rinse:
        bend=arc(.02,.23,.42,.64)
        twist=arc(.62,.69,.79,.87)*sin(6*w)
        shake=arc(.82,.87,.94,.99)*sin(10*w)
        lean=16+66*bend
        nod=19-39*bend
    elif tuck:
        reach_in=arc(.01,.19,.56,.74)
        spread=arc(.19,.42,.62,.84)
        fold=arc(.42,.54,.56,.68)
        lean=42+39*reach_in+21*fold
        nod=12-27*reach_in+8*arc(.68,.77,.91,1)
    elif wash:
        squeeze=arc(.42,.54,.66,.76)
        rub=sin(w*2.0-.65)
        lean=64-27*squeeze+4*rub
        shift=.064*rub
        nod=-12+9*squeeze
        yaw=11*rub
    elif bow:
        down=arc(.04,.34,.62,.94)
        lean=14+128*down
        nod=19+9*down
    elif name.endswith('_a'):
        lean=13+10*sin(2*w)+4*sin(w)
        nod=-13-6*sin(2*w-.45)
    else:
        stretch=arc(.02,.34,.55,.68)
        ear=arc(.55,.74,.85,1)
        lean=14+18*stretch+22*ear
        yaw=58*ear
        roll=-23*ear
        nod=-12*stretch
    # Жёсткая опора. На коленях таз и голени остаются на месте.
    scale=rest[32][1]/.954
    hips=[0,.54*scale,-.012]
    if rank: hips=[0,.939,-.07]
    if rinse: hips=[0,.917-.274*bend,-.06+.05*bend]
    pos[32]=np.array(hips)
    delta[32]=tilt(lean*.24 if rinse else 0)
    for j,k in [(21,.9),(20,1),(19,1),(2,1)]:
        place(j,tilt(lean*(1.12 if bow and j==21 else k),0,-shift*170))
    place(1,tilt(lean+nod+.9*sin(w-.6),yaw,roll))
    for s,shoulder,leg in [(1,10,26),(-1,18,31)]:
        if rank or rinse:
            reach(leg,[s*(.071 if rank else .173),.093 if rank else .098,-.07],np.array([.08*s,0,1]))
            delta[leg-2]=tilt(0,s*5)
        else:
            reach(leg,[s*.161,.216*scale,(-.14 if tuck else (-.208 if wash else -.19))*scale],np.array([.14*s,0,1]))
            delta[leg-2]=tilt(71)
        place(shoulder)
        fingers=[0,-1,.16]
        if rank:
            wrist=(s*.238,.999,-.045)
        elif rinse:
            wrist=(s*(.085+.08*bend),1.054-.595*bend+s*.052*twist+.086*shake,.30+.145*bend)
            fingers=[-s,-bend,.36]
        elif tuck:
            wrist=(s*(.079+.237*spread),.454-.203*reach_in-.145*fold,.295+.167*reach_in-.142*fold)
            fingers=[s*.26,-.36-fold,.91]
        elif wash:
            wrist=(.052+.153*rub*(1-squeeze)+s*(.108-.054*squeeze),.442+.208*squeeze+s*.046*squeeze*sin(w*5),.484+.052*sin(2*w))
            fingers=[-s*(.21+squeeze),-.33,1]
        elif bow:
            wrist=(s*.225,.69-.611*down,.31+.197*down)
            fingers=[0,-.36,1]
        elif name.endswith('_a'):
            wrist=(s*.237,1.01+.043*pulse,.32+.087*sin(w*2))
            fingers=[s*.28,1,.43]
        else:
            arm=stretch if s<0 else 0
            wrist=(s*.198,.554+.463*arm+.009*arm*sin(24*w),.264+.299*arm)
            fingers=[0,-1+1.35*arm,.36+arm]
        reach(shoulder-1,wrist,np.array([s*.75,-1.,-.42]))
        delta[shoulder-3]=align(offset[shoulder-4],np.array(fingers))
    tracks={(32,'translation'):pos[32]}
    for j,r in delta.items():
        if j==33:continue
        p=parent[j]
        tracks[j,'rotation']=((delta[p]*rot[p]).inv()*r*rot[j]).as_quat()
    return tracks

if __name__ == "__main__":
    for name, duration in [('tuck_blanket', 7.6), ('wash_body', 5.6), ('wring_cloth', 5.8), ('kneel_light_a', 9), ('kneel_light_b', 12), ('kneel_light_c', 7.8), ('rank_stand_a', 10), ('rank_stand_b', 10.6)]:
        export(name,duration,True,pose,{'tuck_blanket':'saint_c','wash_body':'saint_b'}.get(name,'saint_a'))
