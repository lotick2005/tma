"""blender -b -t 2 -P tools/models/camp.py from project root. Godot XYZ in metres."""
import bpy
from math import pi, sin, cos, exp, tau
from mathutils import Vector
from random import Random
from pathlib import Path

verts, faces, texels, weights = [], [], [], []
# Upper 192 rows: sewn hide. Six swatches along the bottom.
WOOD, ROPE, IRON, GOLD, ROCK, RED = range(6)

def face(points, tile=WOOD, uv=None, wind=None):
    n = len(points)
    faces.append(tuple(range(len(verts), len(verts)+n)))
    verts.extend((x,-z,y) for x,y,z in points)
    weights.extend(wind or [0]*n)
    for u,v in uv or [(0,0),(1,0),(1,1),(0,1)][:n]:
        x,y = (u*254+1,65+190*v) if tile is None else (42*tile+1+40*u,1+62*v)
        texels.append((x/256,y/256))

def rod(a,b,r,t=WOOD,sides=6,end=None):
    a,b=Vector(a),Vector(b)
    axis=(b-a).normalized()
    u=axis.orthogonal().normalized()
    v=axis.cross(u)
    ring=[u*cos(tau*i/sides)+v*sin(tau*i/sides) for i in range(sides)]
    p=[a+r*d for d in ring]
    q=[b+(end if end is not None else r)*d for d in ring]
    for i in range(sides):
        face([p[i-1],p[i],q[i],q[i-1]],t)
    for cap in [p[::-1],q]:
        for i in range(1,sides-1):
            face([cap[0],cap[i],cap[i+1]],t)

def atlas(name):
    rng=Random(892)
    image=bpy.data.images.new(name,256,256,alpha=False)
    pixels=[]
    for y in range(256):
        for x in range(256):
            k=rng.gauss(0,7)+4*sin(.25*x+.13*y)+5*sin(y*.08-x*.11)
            if y>=64:
                i,j=x//64,(y-64)//48
                u,v=x%64,y%48
                base=(118,71,42)
                k+=((i*37+j*17+i*j*5)%27)-13+6*sin(x*.32+sin(y*.19))
                k-=max(0,22-(y-64)*.6)
                if min(u,v)<2 or u==63 or v==47:k-=37
                if u==2 or v==2:k+=19
                if (u==1 and v%5<3) or (v==1 and u%5<3):k+=58
                if (i,j) in [(0,1),(3,2),(2,0)] and 15<=u<=38 and 12<=v<=30:
                    k+=16 if min(u-15,38-u,v-12,30-v)>1 else (-27 if (u+v)%4 else 42)
                for a in [9,20,47]:
                    k-=32*max(0,1-abs(u-a-sin(.12*y))*.65)*max(0,1-(47-v)/(9+(a*j+11*i)%30))
            else:
                i=min(5,x//42)
                base=[(108,64,33),(170,125,70),(76,73,69),(176,127,59),(161,142,116),(122,35,22)][i]
                if i==0:k+=15*sin(x*2+sin(y*.12))+8*sin(x*.7+y*.05)
                if i==1:k+=22*sin((x+y)*1.1)
                if i in (2,3):k+=13*cos(x*.3)+10*sin(y*.4)
                if i==4:k-=max(0,y-48)*6
            pixels.extend([*(max(3,c+k)/255 for c in base),1])
    image.pixels[:]=pixels
    image.pack()
    return image

def save(name,limit):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    name='prop_'+name
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    layer=mesh.uv_layers.new()
    for loop,uv in zip(layer.data,texels):loop.uv=uv
    if any(weights):
        col=mesh.color_attributes.new(name='COLOR_0',type='FLOAT_COLOR',domain='POINT')
        for c,w in zip(col.data,weights):c.color=(w,1,1,1)
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    mat.use_backface_culling=False
    node=mat.node_tree.nodes.new('ShaderNodeTexImage')
    node.image=atlas(name)
    node.interpolation='Closest'
    mat.node_tree.links.new(node.outputs['Color'],mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
    mesh.materials.append(mat)
    count=sum(len(f)-2 for f in faces)
    print(name,count)
    assert count<=limit
    bpy.ops.export_scene.gltf(filepath=str(Path.cwd()/'models'/(name+'.glb')),export_format='GLB',export_yup=True,export_vertex_color='ACTIVE')
    for arr in [verts,faces,texels,weights]:arr.clear()

def sheet(m,n,fn):
    for i in range(m):
        for j in range(n):
            uv=[(a/m,b/n) for a,b in [(i,j),(i+1,j),(i+1,j+1),(i,j+1)]]
            p,w=zip(*(fn(u,v) for u,v in uv))
            face(p,None,uv,w)

def tent(kind):
    command=kind=='tent_command'
    closed=kind=='tent_closed'
    a,b,h=(2,3,2.8) if command else (1.5,1.5,2)
    e=.97 if command else .46
    for side in (-1,1):
        def roof(u,v):
            z=b*(2*u-1)
            y=e+(h-e)*v-sin(pi*v)*(.08+.033*cos(u*tau*4))
            return (side*a*(1-v),y,z),.32*sin(pi*v)
        sheet(16 if command else 8,6,roof)
        sheet(8,3,lambda u,v:((side*(a-.04*sin(u*8*pi)*sin(v*pi)),e*v,b*(2*u-1)),.27*sin(v*pi)))
        for front in (False,True):
            z=-b if front else b
            def flap(u,v):
                opening=front and not closed
                gap=(.81 if command else .62)*max(0,1-v**4) if opening else 0
                x=side*(gap+(a-gap)*u)
                y=v*(h-(h-e)*u)
                fold=sin(u*23+v*3)*.06*(1-u)*sin(v*pi)
                return (x,y,z+fold),(.95 if opening else .15)*(1-u)*sin(pi*v)
            sheet(6,8,flap)
            rod((side*a,e,z),(side*(a+.32),.1,z*1.12),.014,ROPE,4)
            rod((side*(a+.35),.014,z*1.12),(side*(a+.29),.23,z*1.12),.04,WOOD,5,.029)
        rod((side*a,0,0),(side*a,e,0),.035)
        if not closed:
            rod((side*.55,.57,-b-.025),(side*1.25,.84,-b-.014),.018,ROPE)
    rod((0,h-.049,-b),(0,h-.049,b),.047)
    rod((0,0,b-.06),(0,h-.07,b-.06),.05)
    if closed:
        for i in range(10):
            for s in (-1,1):
                rod((s*.092,.08+i*.17,-b-.014),(-s*.092,.245+i*.17,-b-.014),.012,ROPE,4)
    if command:
        for s in (-1,1):
            rod((s*.83,0,-b-.035),(s*.83,1.99,-b-.035),.05)
            face([(0,h,-b-.02),(s*a,e,-b-.02),(s*a,e-.11,-b-.02),(0,h-.11,-b-.02)],RED)
    save(kind,3500 if command else 1500 if closed else 2500)

def fallen(u,v):
    x,z=3*u-1.5,3*v-1.5
    y=.05+.55*exp(-7*(x+.2)**2-2*(z+.05)**2)+.32*exp(-17*((x+.1)**2+(z-.87)**2))
    y+=.24*exp(-4*(x-.85)**2-3*(z+.3)**2)+.08*sin(x*15+z*4)**2
    return (x,max(0,y*min(1,12*min(u,v,1-u,1-v))),z),.19*sin(u*pi)*sin(v*pi)

if __name__=='__main__':
    for name in ['tent','tent_closed','tent_command']:tent(name)
    sheet(27,25,fallen)
    for s in (-1,1):
        rod((s*.93,.05,s*1.32),(s*.59,.54,s*.4),.05,WOOD,5,.034)
        rod((s*.93,.06,s*1.32),(s*1.55,.05,s*.5),.016,ROPE)
        rod((s*1.55,0,s*.5),(s*1.55,.17,s*.5),.037)
    save('tent_fallen',2000)
