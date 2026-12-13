"""blender -b -t 2 -P tools/models/household.py (из корня проекта)."""
from math import cos, sin, tau
from pathlib import Path
from random import Random

import bpy
from mathutils import Matrix, Vector

OUT = Path.cwd() / 'models'


def vessel(name, profile, colors, pestle=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    verts, faces, uv = [], [], []

    def turn(rings, xf, n):
        base = len(verts)
        for j, (radius, z) in enumerate(rings):
            for i in range(n):
                a = tau * i / n
                verts.append(xf @ Vector((radius*cos(a), radius*sin(a), z)))
                if not j:
                    continue
                k = base + (j-1)*n
                l, r = k+i, k+(i+1) % n
                faces.append((l, r, r+n, l+n))
                uv.extend(((i/n, (j-1)/(len(rings)-1)), ((i+1)/n, (j-1)/(len(rings)-1)),
                           ((i+1)/n, j/(len(rings)-1)), (i/n, j/(len(rings)-1))))

    turn(profile, Matrix.Identity(4), 20)
    if pestle:
        turn([(0,.0),(.032,.01),(.039,.035),(.028,.08),(.022,.24),(.027,.27),(.02,.29),(0,.3)],
             Matrix.Translation((-.048,0,.053)) @ Matrix.Rotation(.84,4,'Y'), 10)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    layer = mesh.uv_layers.new()
    for loop, value in zip(layer.data, uv):
        loop.uv = value
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    tex = bpy.data.images.new(name, width=128, height=128, alpha=False)
    rng = Random(737)
    pixels = []
    for y in range(128):
        for x in range(128):
            grain = rng.uniform(-.054,.054) + .022*sin(y*1.72) + .014*sin(x*.42+y*.2)
            band = y in (23,24,44,45,48,66,67) or (29 <= y <= 40 and abs((x%16)-8) == (y-29)*2//3)
            c = colors[1] if band else colors[0]
            shade = .64 if y > 89 and pestle else 1
            pixels.extend([*(shade*v+grain for v in c), 1])
    tex.pixels[:] = pixels
    tex.pack()
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    node = nodes.new('ShaderNodeTexImage')
    node.image = tex
    mat.node_tree.links.new(node.outputs['Color'], nodes['Principled BSDF'].inputs['Base Color'])
    mesh.materials.append(mat)
    bpy.ops.export_scene.gltf(filepath=str(OUT / ('prop_'+name+'.glb')), export_format='GLB', export_yup=True)


vessel('mortar', [(0,0),(.095,0),(.12,.012),(.12,.03),(.114,.038),(.146,.145),(.155,.15),
                  (.155,.173),(.136,.18),(.119,.172),(.096,.096),(.06,.055),(0,.055)],
       ((.57,.52,.45),(.34,.30,.24)), True)
vessel('spice_jar', [(0,0),(.08,0),(.088,.012),(.086,.024),(.116,.08),(.12,.137),(.104,.182),
                     (.085,.198),(.093,.206),(.093,.22),(.099,.224),(.097,.234),(.022,.26),
                     (.021,.276),(.034,.283),(.03,.297),(0,.303)], ((.68,.37,.22),(.93,.75,.49)))
vessel('unguent', [(0,0),(.055,0),(.064,.014),(.06,.024),(.089,.09),(.092,.15),(.073,.2),
                    (.031,.234),(.024,.274),(.025,.326),(.041,.33),(.04,.347),(.02,.35),
                    (.016,.335),(.015,.24),(0,.218)], ((.76,.66,.49),(.35,.19,.12)))
