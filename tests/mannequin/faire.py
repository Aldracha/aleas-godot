# Mannequin d'essai fait maison (aucun rapport avec un pack acheté) : mêmes conventions d'os qu'Epic et Mixamo.
import bpy, math, sys
from mathutils import Vector
def faire(ue, femme, sortie, cape=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=1.0 if not femme else .94
    a=math.radians(45 if ue else 0)          # A-pose chez Epic, T-pose chez Mixamo
    J={"root":(0,0,0),"pelvis":(0,0,.98),"s1":(0,.01,1.10),"s2":(0,.02,1.24),"s3":(0,.01,1.38),"neck":(0,-.01,1.53),"head":(0,-.02,1.62),"top":(0,-.02,1.84)}
    for c,x in (("l",1),("r",-1)):          # vers l'avant = -Y (Blender) ; la gauche du personnage est en +X
        J["clav_"+c]=(x*.03,0,1.48); J["ua_"+c]=(x*.19,.01,1.47)
        d=Vector((x*math.cos(a),0,-math.sin(a)))
        e=Vector(J["ua_"+c])+d*.29; h=e+d*.26+Vector((0,-.01,0)); J["la_"+c]=tuple(e); J["ha_"+c]=tuple(h); J["hb_"+c]=tuple(h+d*.09); J["f1_"+c]=tuple(h+d*.09); J["f2_"+c]=tuple(h+d*.13); J["f3_"+c]=tuple(h+d*.17)
        J["th_"+c]=(x*.10,0,.93); J["ca_"+c]=(x*.115,-.01,.50); J["fo_"+c]=(x*.12,.02,.08); J["ba_"+c]=(x*.13,-.13,.02); J["bt_"+c]=(x*.13,-.2,.02)
    U={"pelvis":"pelvis","s1":"spine_01","s2":"spine_02","s3":"spine_03","neck":"neck_01","head":"head"}
    M={"pelvis":"mixamorig:Hips","s1":"mixamorig:Spine","s2":"mixamorig:Spine1","s3":"mixamorig:Spine2","neck":"mixamorig:Neck","head":"mixamorig:Head"}
    for c,n in (("l","Left"),("r","Right")):
        U.update({k+c:v+c for k,v in {"clav_":"clavicle_","ua_":"upperarm_","la_":"lowerarm_","ha_":"hand_","f1_":"index_01_","f2_":"index_02_","th_":"thigh_","ca_":"calf_","fo_":"foot_","ba_":"ball_"}.items()})
        M.update({k+c:"mixamorig:"+n+v for k,v in {"clav_":"Shoulder","ua_":"Arm","la_":"ForeArm","ha_":"Hand","f1_":"HandIndex1","f2_":"HandIndex2","th_":"UpLeg","ca_":"Leg","fo_":"Foot","ba_":"ToeBase"}.items()})
    N=U if ue else M
    ch=[("pelvis",None,"s1"),("s1","pelvis","s2"),("s2","s1","s3"),("s3","s2","neck"),("neck","s3","head"),("head","neck","top")]
    for c in "lr": ch+=[(p%c,q%c if "%" in q else q,r%c) for p,q,r in [("clav_%s","s3","ua_%s"),("ua_%s","clav_%s","la_%s"),("la_%s","ua_%s","ha_%s"),("ha_%s","la_%s","hb_%s"),("f1_%s","ha_%s","f2_%s"),("f2_%s","f1_%s","f3_%s"),("th_%s","pelvis","ca_%s"),("ca_%s","th_%s","fo_%s"),("fo_%s","ca_%s","ba_%s"),("ba_%s","fo_%s","bt_%s")]]
    arm=bpy.data.objects.new("Armature",bpy.data.armatures.new("A")); bpy.context.collection.objects.link(arm); bpy.context.view_layer.objects.active=arm
    bpy.ops.object.mode_set(mode="EDIT"); eb=arm.data.edit_bones
    if ue:
        r=eb.new("root"); r.head=(0,0,0); r.tail=(0,.1,0)
    for i,(b,p,t) in enumerate(ch):
        e=eb.new(N[b]); e.head=Vector(J[b])*s; e.tail=Vector(J[t])*s; e.roll=(i*0.7)%3.0      # rotations propres quelconques
        if p: e.parent=eb[N[p]]
        elif ue: e.parent=eb["root"]
    bpy.ops.object.mode_set(mode="OBJECT")
    R={"pelvis":.15,"s1":.14,"s2":.15,"s3":.16,"neck":.06,"head":.11,"clav":.07,"ua":.055,"la":.045,"ha":.045,"f1":.014,"f2":.012,"th":.085,"ca":.06,"fo":.05,"ba":.045}
    mats=[bpy.data.materials.new(x) for x in (["M_Cloth","M_Organic","M_Other"] if femme else ["M_Armor","M_Cloth","M_Organik"])]
    V=[];F=[];W=[];MI=[];uvs=[]
    for b,p,t in ch:
        if cape and b not in("s3","s2"): continue
        h=Vector(J[b])*s; q=Vector(J[t])*s; ax=(q-h); r=R[b.split("_")[0]]*(1.25 if cape else 1)
        z=ax.normalized(); x=z.orthogonal().normalized(); y=z.cross(x); base=len(V); n=10; an=6
        for k in range(an+1):
            f=k/an; rr=r*(.75+.25*math.sin(math.pi*min(1,max(0,f))))
            for m in range(n):
                g=2*math.pi*m/n; V.append(h+ax*(f*1.08-.04)+(x*math.cos(g)+y*math.sin(g))*rr); W.append(N[b])
        for k in range(an):
            for m in range(n):
                F.append((base+k*n+m,base+k*n+(m+1)%n,base+(k+1)*n+(m+1)%n,base+(k+1)*n+m)); MI.append((1 if not femme else 0) if b[:2] in("s1","s2","s3","th","ua","pe") else (2 if not femme else 1))
        F.append(tuple(base+m for m in range(n))[::-1]); MI.append(0); F.append(tuple(base+an*n+m for m in range(n))); MI.append(0)
    if not cape:                              # un nez, pour voir où il regarde
        b0=len(V); c=Vector((0,-.12,1.72))*s; V+= [c+Vector((-.02,0,0)),c+Vector((.02,0,0)),c+Vector((0,0,.05)),c+Vector((0,-.05,0))]; W+=[N["head"]]*4; F+=[(b0,b0+1,b0+3),(b0+1,b0+2,b0+3),(b0+2,b0,b0+3)]; MI+=[0]*3
    me=bpy.data.meshes.new("Corps"); me.from_pydata(V,[],F); me.update()
    for m in mats: me.materials.append(m)
    for i,p in enumerate(me.polygons): p.material_index=MI[i]; p.use_smooth=True
    uv=me.uv_layers.new(); 
    for l in me.loops: uv.data[l.index].uv=((l.vertex_index%10)/10,(l.vertex_index//10%7)/7)
    ob=bpy.data.objects.new("SM_"+("Cape" if cape else "Corps"),me); bpy.context.collection.objects.link(ob); ob.parent=arm
    for i,w in enumerate(W):
        g=ob.vertex_groups.get(w) or ob.vertex_groups.new(name=w); g.add([i],1,"REPLACE")
    ob.modifiers.new("A","ARMATURE").object=arm
    if not cape:
        ob.shape_key_add(name="Basis"); k=ob.shape_key_add(name="Sourire"); k.data[0].co.x+=.01
    bpy.ops.export_scene.fbx(filepath=sortie,add_leaf_bones=False,object_types={"ARMATURE","MESH"},apply_scale_options="FBX_SCALE_NONE" if ue else "FBX_SCALE_ALL")
faire(False,False,"Mixamo/SM_FantasyMale.fbx"); faire(False,True,"Mixamo/SM_FantasyFemale.fbx"); faire(False,False,"Mixamo/SM_FantasyMale_Cloak.fbx",True)
faire(True,False,"UE/SM_StylizedMale_UE.fbx"); faire(True,True,"UE/SM_StylizedFemale_UE.fbx"); faire(True,False,"UE/SM_StylizedMale_Cloak_UE.fbx",True)
