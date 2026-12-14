"""blender -b -t 2 -P tools/models/courtyard.py. Метры, ось Z вверх."""
from math import sin, cos, tau, pi
from random import Random
from pathlib import Path
import bpy
from mathutils import Vector, Matrix

WOOD, OAK, IRON, HEMP, ROCK, STRAW, CLAY, BLACK = range(8)
tones = [(112,66,38),(77,45,29),(87,82,73),(185,141,81),(178,148,114),(164,105,47),(170,74,40),(23,19,21)]
verts, faces, coords = [], [], []

def quad(points, tile):
    n = len(verts)
    verts.extend(points)
    faces.append((n,n+1,n+2,n+3))
    for u,v in [(0,0),(1,0),(1,1),(0,1)]:
        coords.append(((tile%4+.03+.94*u)/4,(tile//4+.03+.94*v)/2))

def box(x,y,z,w,d,h,t,angle=0):
    rot = Matrix.Rotation(angle,3,'Z')
    pts = [Vector((x,y,z))+rot@Vector((i*w/2,j*d/2,k*h/2))
           for k in (-1,1) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    for f in [(3,2,1,0),(4,5,6,7)]+[(i,(i+1)%4,(i+1)%4+4,i+4) for i in range(4)]:
        quad([pts[i] for i in f],t)

def lathe(profile,t,n=16,at=(0,0,0),axis='Z',start=0,arc=tau):
    rot = Matrix.Identity(3) if axis=='Z' else Matrix.Rotation(pi/2,3,'Y')
    def pt(i,p):
        a = start+arc*i/n
        return Vector(at)+rot@Vector((p[0]*cos(a),p[0]*sin(a),p[1]))
    for a,b in zip(profile,profile[1:]):
        for i in range(n):
            quad([pt(i,a),pt(i+1,a),pt(i+1,b),pt(i,b)],t)

def hoop(r,z,h,t,**kw):
    lathe([(r-.013,z),(r,z),(r,z+h),(r-.013,z+h),(r-.013,z)],t,**kw)

def save(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    layer = mesh.uv_layers.new()
    for loop, uv in zip(layer.data,coords):
        loop.uv = uv
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    rng = Random(166)
    tex = bpy.data.images.new(name,128,64,alpha=False)
    pixels = []
    for y in range(64):
        for x in range(128):
            t = y//32*4+x//32
            k = rng.uniform(-12,12)
            if t in (WOOD,OAK):
                k += sin(x*1.72+sin(y*.17))*13
            if t in (HEMP,STRAW):
                k += 18*sin((x+y)*1.3)
            if x%32 in (0,1,30,31) or y%32 in (0,1,30,31):
                k -= 20
            pixels.extend([*(max(0,c+k)/255 for c in tones[t]),1])
    tex.pixels[:] = pixels
    tex.pack()
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    node = mat.node_tree.nodes.new('ShaderNodeTexImage')
    node.image = tex
    mat.node_tree.links.new(node.outputs['Color'],mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
    mesh.materials.append(mat)
    bpy.ops.export_scene.gltf(filepath=str(Path.cwd()/'models'/('prop_'+name+'.glb')),export_format='GLB',export_yup=True)
    verts.clear()
    faces.clear()
    coords.clear()

# Три ряда кладки со смещёнными швами, тёмная вода и парные стойки.
for j in range(3):
    r = .61 if j==2 else .57
    z = j*.225
    for i in range(10):
        lathe([(.397,z),(r-.012,z),(r,z+.016),(r,z+.208),(r-.014,z+.224),(.397,z+.224),(.397,z)],
              ROCK,2,start=(i+.5*j)*tau/10,arc=tau/10-.008)
lathe([(.399,.032),(0,.032)],BLACK,20)
for side in [-1,1]:
    x = .49*side
    box(x,0,1.205,.12,.145,1.065,OAK)
    for z in [.74,1.44,1.67]:
        box(x,0,z,.138,.16,.048,IRON)
    for j in range(4):
        box(x,0,1.27+.024*j,.13,.154,.021,HEMP)
save('draw_well')

lathe([(0,-.64),(.088,-.64),(.088,.64),(0,.64)],WOOD,12,axis='X')
for x in [-.58,-.29,.26,.56]:
    hoop(.108,x,.035,IRON,axis='X')
for i in range(13):
    hoop(.119,-.24+i*.037,.035,HEMP,axis='X',n=12)
save('winch')
box(.02,0,-.125,.05,.058,.32,IRON)
lathe([(0,0),(.035,0),(.042,.05),(.032,.15),(.043,.19),(0,.2)],WOOD,10,(.02,0,-.26),'X')
save('handle')
lathe([(0,0),(.145,0),(.193,.28),(.175,.28),(.13,.21),(0,.21)],WOOD,12)
for r,z in [(.161,.035),(.196,.238)]:
    hoop(r,z,.033,IRON,n=12)
for i in range(2):
    box(.175*(-1)**i,0,.33,.016,.02,.19,IRON)
box(0,0,.42,.366,.02,.024,IRON)
save('pail')
# Сундук с щелью между верхними досками.
box(0,0,.042,1.45,.88,.084,OAK)
for j in range(5):
    for side in (-1,1):
        box(0,.429*side,.15+j*.15,1.46,.052,.147,WOOD if j%2 else OAK)
        box(.707*side,0,.15+j*.15,.051,.825,.147,WOOD)
for side in (-1,1):
    for x in [-.61,.61]:
        box(x,side*.462,.421,.069,.023,.803,IRON)
        for z in [.1,.45,.76]:
            box(x,side*.478,z,.029,.018,.028,HEMP)
    box(0,side*.468,.718,.11,.022,.18,IRON)
    box(0,side*.483,.72,.025,.014,.06,BLACK)
save('cedar_chest')
for j in range(6):
    box(0,.075+.15*j,.042,1.5,.148,.084,WOOD)
for x in [-.61,.61]:
    box(x,.45,.092,.068,.92,.026,IRON)
save('cedar_lid')
for j in range(10):
    hoop(.158+j*.009,j*.031,.03,STRAW if j%3 else HEMP,n=14)
for i in range(14):
    a = tau*i/14
    for j in range(3):
        r = .17+j*.03
        box(r*cos(a),r*sin(a),.052+.102*j,.021,.022,.104,OAK,a)
hoop(.26,.308,.038,HEMP,n=14)
lathe([(.151,.003),(0,.003)],OAK,14)
save('reed_hamper')
lathe([(0,0),(.07,0),(.076,.03),(.11,.145),(.104,.164),(.089,.164),(.062,.035),(0,.035)],CLAY,12)
hoop(.108,.118,.016,HEMP,n=12)
hoop(.115,.145,.018,OAK,n=12)
save('potter_cup')
