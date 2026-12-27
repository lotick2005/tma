"""Запуск из корня проекта через python tools/models/chase_acts.py."""
from camp_motion import np, R, tilt, align, norm, unit, sin, cos, tau, export


def chase(name,t,duration,rig):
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
    run=name=='saint_run'
    fall=name=='bridge_fall'
    def ease(a,b):
        x=np.clip((u-a)/(b-a),0,1)
        return x*x*(3-2*x)
    buckle=ease(.03,.38)
    flail=ease(.13,.5)
    if run:
        # Два шага за цикл. Максимум высоты между опорами.
        hips=(.026*sin(w),.859-.061*cos(2*w),-.06)
        lean=22+2*sin(2*w)
        turn=10*sin(w+.4)
        head=-lean+2*sin(2*w-.53)
    elif fall:
        hips=(.07*buckle,.915-.30*buckle+.093*flail,-.05-.153*buckle)
        lean=13+19*buckle-53*flail
        turn=11*sin(w)*flail
        head=-9-24*ease(.22,.62)
    else:
        hips=(.038+.009*sin(w),.844+.013*cos(w),-.142+.018*sin(w))
        lean=-7+3*sin(w)
        turn=9+4*sin(w)
        head=17+4*cos(w-.4)
    pos[32]=np.array(hips)
    delta[32]=tilt(lean*.22,-turn*.37)
    for j,k in [(21,.55),(20,.84),(19,1),(2,1)]:
        place(j,tilt(lean*k,turn*k))
    place(1,tilt(lean+head,turn*.19 if run else 12*sin(w-.4),0 if run else 7))
    for s,shoulder,leg in [(1,10,26),(-1,18,31)]:
        if run:
            # Стопа проходит 5,6 м/с в опоре, затем пятка поднимается.
            phase=(u+(0 if s==1 else .5)+.07)%1
            q=(phase-.07+.5)%1-.5
            z=-.437*sin(tau*q)-.095*sin(2*tau*q)-.067
            airborne=max(0,(abs(q)-.066)/.434)
            h=sin(airborne*1.570796)**2
            toe=12+48*max(0,sin(tau*q))**2
            ankle=(s*.106,.129+h*(.38+.175*sin(tau*q)),z)
            swing=.5+.5*s*sin(w+.79)
            wrist=(s*(.22+.055*swing),1.142+.14*swing-.064*cos(2*w),.205+.221*swing)
            fingers=[-.17*s,-.3,1]
        elif fall:
            air=ease(.39,.89)
            ankle=(s*(.14+.09*air),.097+air*(.21+.08*s),-.14*s-.29*air)
            toe=air*55
            lift=ease(.1+.07*s,.48+.08*s)
            wrist=(s*(.36+.133*sin(w*1.5+s)*lift),.92+.702*lift+.087*sin(w*2+s)*lift,.27-.18*lift)
            fingers=[s*.24,lift*1.65-.67,1]
        else:
            ankle=(s*.161,.101,-.19*s-.081)
            toe=0
            wrist=(s*(.408+.031*sin(w+s)),.962+.048*cos(w+s),.02+.03*sin(w))
            fingers=[s*.49,-1,.3]
        reach(leg,ankle,np.array([s*.14,0,1]))
        delta[leg-2]=tilt(toe,4*s)
        place(shoulder)
        reach(shoulder-1,wrist,np.array([s*.68,-1.,-.51]))
        delta[shoulder-3]=align(offset[shoulder-4],np.array(fingers))
    tracks={(32,'translation'):pos[32]}
    for j,r in delta.items():
        if j==33:continue
        p=parent[j]
        tracks[j,'rotation']=((delta[p]*rot[p]).inv()*r*rot[j]).as_quat()
    return tracks

if __name__ == "__main__":
    for name, duration in [('saint_run', 0.7), ('edge_stand', 4.6), ('bridge_fall', 1.3)]:
        export(name,duration,name!="bridge_fall")
