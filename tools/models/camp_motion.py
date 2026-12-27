"""python tools/models/camp_motion.py (NumPy, SciPy). Absolute targets in metres, +Z forward."""
import json,struct
def read(p):
 f=open(p+'.glb','rb');f.seek(12);a,b=struct.unpack('II',f.read(8));d=json.loads(f.read(a));f.read(8);return d,f.read()
import numpy as np
from scipy.spatial.transform import Rotation as R
def rest(d):
 pos,rot,parent={33:np.zeros(3)},{33:R.identity()},{}
 for i in range(33,-1,-1):
  for j in d['nodes'][i].get('children',[]):
   n=d['nodes'][j]
   parent[j]=i
   pos[j]=pos[i]+rot[i].apply(n['translation'])
   rot[j]=rot[i]*R.from_quat(n.get('rotation',[0,0,0,1]))
 return pos,rot,parent

from math import sin,cos,pi,tau,sqrt
from pathlib import Path
from numpy.linalg import norm
from scipy.interpolate import PchipInterpolator

def unit(v):
    return v/norm(v)

def align(a,b):
    a,b=unit(a),unit(b)
    return R.from_quat([*np.cross(a,b),1+np.dot(a,b)])

def tilt(x=0,y=0,z=0):
    return R.from_euler('xyz',[x,y,z],degrees=True)

def pose(name,t,duration,rig):
    if name in ("saint_run","edge_stand","bridge_fall"):
        from chase_acts import chase
        return chase(name,t,duration,rig)
    # Joint order of the project rigs (children precede parents).
    rest_pos,rest_rot,parent=rig
    offset={j:rest_pos[j]-rest_pos[p] for j,p in parent.items()}
    pos={33:np.zeros(3)}
    delta={33:R.identity()}
    def place(j,r=None):
        p=parent[j]
        pos[j]=pos[p]+delta[p].apply(offset[j])
        delta[j]=delta[p] if r is None else r
    def chain(j,goal,pole):
        place(j)
        v=np.asarray(goal)-pos[j]
        a,b=norm(offset[j-1]),norm(offset[j-2])
        dist=min(norm(v),a+b-.0001)
        along=(dist**2+a*a-b*b)/(2*dist)
        f=unit(v)
        side=unit(pole-f*np.dot(pole,f))
        upper=f*along+side*sqrt(max(0,a*a-along*along))
        delta[j]=align(offset[j-1],upper)
        place(j-1,align(offset[j-2],f*dist-upper))
        place(j-2)
    def curve(*pairs):
        return float(PchipInterpolator(*zip(*pairs))(t))
    u=t/duration
    w=tau*u
    lift=(1-cos(w-.33*sin(w)))/2
    cross=name.startswith('crucified')
    hammer=name=='hammer_feet'
    drag=name=='drag_body'
    hold=name=='hold_feet'
    lean=roll=yaw=0
    if cross:
        head=34-12*lift
        roll=15-5*lift
        if name=='crucified_scream':
            lift=curve((0,0),(.13,1.15),(.31,.82),(.52,.98),(1.2,-.18),(1.8,0))
            head=curve((0,34),(.21,-39),(.49,-27),(1.32,44),(1.8,34))
            roll=15-13*lift
        if name=='crucified_die':
            lift=curve((0,0),(.9,.64),(1.3,.51),(2.6,-.21),(3,-.38),(4.5,-.4),(5,-.4))
            head=curve((0,34),(1.2,17),(2.2,24),(2.76,62),(3.1,55),(4.6,61),(5,61))
            roll=15+11*u
        if name=='crucified_speak':
            head=34-33*lift+lift*(3*sin(5*w)+2*sin(8*w))
            yaw=11*lift
        pos[32]=np.array([.007*lift,1.663+.032*lift,.268+.019*lift])
        lean=4-4*lift
    elif hammer:
        strike=curve((0,.63),(.56,0),(.66,.035),(.9,1),(.98,.88),(1.13,.97),(1.6,.63))
        pos[32]=np.array([-.018*strike,.541-.014*strike,.071*strike])
        lean=7+13*strike
        head=13+5*sin(w-1)
    elif hold:
        pos[32]=np.array([.01*sin(w),.235+.013*lift,.02])
        lean=9+2*lift
        head=-8+6*sin(w-.4)
    elif drag:
        pos[32]=np.array([.045*sin(w),.746-.016*cos(2*w),0])
        lean=39+4*sin(2*w)
        head=-13+5*sin(w-.5)
        yaw=12*sin(w)
    else:
        rise=curve((0,.4),(.22,0),(1.22,0),(1.57,.28),(1.81,.26),(2.32,.56),(2.58,.51),(3.28,1),(3.5,.98))
        pos[32]=np.array([.075*sin(rise*pi),.393+.57*rise,.09-.09*rise])
        lean=curve((0,44),(.22,88),(1.22,88),(1.68,49),(1.9,54),(2.6,42),(3.35,6),(3.5,9))
        head=curve((0,-20),(.22,7),(1.22,7),(1.7,-23),(2.53,8),(3.39,-5),(3.5,2))
    bend=0 if cross or hammer or hold else (1-rise if not drag else .7)
    delta[32]=tilt(lean*(.24+.73*bend))
    for j,k in [(21,.55),(20,.83),(19,1),(2,1)]:
        place(j,tilt(lean*(k+(1-k)*bend)))
    place(1,tilt(lean+head,yaw,roll))
    for s,shoulder,leg in [(1,10,26),(-1,18,31)]:
        place(shoulder,tilt(z=s*(36-6*lift)) if cross else delta[19])
        foot_rot=tilt()
        if cross:
            wrist=(s*.439,2.447,.159)
            ankle=(s*.082,.85,.219)
            foot_rot=tilt(40,s*8)
        elif hammer:
            wrist=(-.045,1.13-.468*strike,.196+.13*strike) if s<0 else (.048,.837,.435)
            ankle=(s*.159,.219,-.108)
            foot_rot=tilt(70)
        elif hold:
            wrist=(s*.135,.897,.287)
            ankle=(s*.314,.09,.527)
        elif drag:
            phase=(u+(0 if s==1 else .5))%1
            swing=max(0,-sin(tau*phase))
            z=.7*duration*(phase-.25) if phase<.5 else .175*duration*cos(tau*(phase-.5))
            ankle=(s*.165,.109+.092*swing,z)
            wrist=(s*.113,.786+.018*sin(2*w),.425)
        else:
            a=min(1,rise*1.72)
            wrist=(s*.218,.055+.655*rise,.547-.446*rise)
            step=min(1,rise*(3 if s>0 else 1.15))
            ankle=(s*.171,.098+.12*(1-a)+.018*sin(pi*a)+.101*sin(pi*step),-.03-.027*(1-step))
            foot_rot=tilt(64*(1-a))
        chain(leg,ankle,np.array([s*.22,0.,1.]))
        delta[leg-2]=foot_rot
        chain(shoulder-1,wrist,np.array([s*.53,-1.,-.45]))
        hand=shoulder-3
        if cross:
            delta[hand]=align(offset[hand-1],np.array([s,.22,0]))
        elif hammer and s<0:
            delta[hand]=tilt(-65+76*strike)
        elif hold or drag or hammer:
            delta[hand]=align(offset[hand-1],np.array([-s*.42,-.22,1]))
        else:
            delta[hand]=tilt(-69*(1-rise))
    tracks={(32,'translation'):pos[32]}
    for j,r in delta.items():
        if j==33:continue
        local=(delta[parent[j]]*rest_rot[parent[j]]).inv()*r*rest_rot[j]
        tracks[j,'rotation']=local.as_quat()
    return tracks

def export(name,duration,loop,pose=pose,actor='saint_a'):
    src,raw=read('models/'+('centurion' if name.startswith('crucified') else actor))
    rig=rest(src)
    doc,template=read('animations/idle')
    assert [n['name'] for n in src['nodes'][:34]]==[n['name'] for n in doc['nodes'][:34]]
    doc['nodes'][:34]=src['nodes'][:34]
    bind=src['bufferViews'][src['accessors'][src['skins'][0]['inverseBindMatrices']]['bufferView']]
    start=bind['byteOffset']
    doc['accessors']=doc['accessors'][:6]
    doc['bufferViews']=doc['bufferViews'][:6]
    data=bytearray(template[:doc['bufferViews'][5]['byteOffset']]+raw[start:start+bind['byteLength']])
    def add(arr,kind,**extra):
        buf=np.asarray(arr,dtype='<f4').tobytes()
        i=len(doc['accessors'])
        doc['bufferViews'].append(dict(buffer=0,byteOffset=len(data),byteLength=len(buf)))
        doc['accessors'].append(dict(bufferView=i,componentType=5126,count=len(arr),type=kind,**extra))
        data.extend(buf)
        return i
    clip=dict(name=name,channels=[],samplers=[])
    doc['animations']=[clip]
    times=np.arange(round(duration*30)+1)/30
    frames=[pose(name,t,duration,rig) for t in times]
    clock=add(times,'SCALAR',min=[0],max=[duration])
    for key in frames[0]:
        j,path=key
        values=np.array([f[key] for f in frames])
        if path=='rotation':
            for i in range(1,len(values)):
                if np.dot(values[i],values[i-1])<0:values[i]*=-1
        if loop:assert np.allclose(values[0],values[-1])
        out=add(values,'VEC4' if path=='rotation' else 'VEC3')
        clip['channels'].append(dict(sampler=len(clip['samplers']),target=dict(node=j,path=path)))
        clip['samplers'].append(dict(input=clock,output=out))
    doc['buffers']=[dict(byteLength=len(data))]
    js=json.dumps(doc,separators=(',',':')).encode()
    js+=b' '*(-len(js)%4)
    path=Path('animations/'+name+'.glb')
    path.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(js)+len(data),len(js),0x4e4f534a)+js+struct.pack('<I4s',len(data),b'BIN\0')+data)
    imp=Path(str(path)+'.import')
    if not imp.exists():
        header=Path('animations/idle.glb.import').read_text().split('_subresources=')[0]
        header='\n'.join(l for l in header.splitlines() if not l.startswith(('uid=','path=','dest_files=')))
        opts={'animations':{name:{'settings/loop_mode':int(loop)}},'nodes':{'PATH:Armature/Skeleton3D':{'retarget/bone_map':'MAP'}}}
        imp.write_text(header.replace('idle.glb',name+'.glb')+'\n_subresources='+json.dumps(opts).replace('"MAP"','Resource("res://models/mixamo_bone_map.tres")')+'\n')

if __name__=='__main__':
    for args in [('crucified',4,1),('crucified_scream',1.8,0),('crucified_speak',3,1),
                 ('crucified_die',5,0),('hammer_feet',1.6,1),('hold_feet',3,1),
                 ('drag_body',1,1),('drop_and_rise',3.5,0)]:
        export(*args)
