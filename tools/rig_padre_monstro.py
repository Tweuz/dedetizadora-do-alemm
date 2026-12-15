# Esqueleto e animacoes do padre (sentado, levantar, em_pe) e do monstro (parado, andar, correr, atacar, atordoado).
# Rodar:  blender -b --factory-startup -P tools/rig_padre_monstro.py -- padre monstro
# Le assets/<nome>/fonte/<nome>_bruto.glb (malha parada, frente -Y, cima Z) e grava assets/<nome>/<nome>.glb.
# Para trocar a malha (ex.: o original do Meshy), ponha o .glb no lugar do _bruto e rode de novo: ele reduz,
# encaixa na mesma caixa e refaz pesos e clipes. Juntas em fracao da altura; lado L = +X; R e espelhado.
import bpy,sys,math,os
from mathutils import Vector as V,Matrix,Quaternion
RAIZ=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# juntas em unidades do modelo (altura 1, centro 0). Lado L = +X
MON=dict(H=2.1,ossos=[
 # nome, pai, cabeca, cauda
 ('quadril',None,(0,.30,.12),(0,.25,.23)),
 ('coluna','quadril',(0,.25,.23),(0,.13,.34)),
 ('peito','coluna',(0,.13,.34),(0,-.05,.395)),
 ('pescoco','peito',(0,-.05,.395),(0,-.15,.40)),
 ('cabeca','pescoco',(0,-.15,.40),(0,-.30,.40)),
 ('mandibula','cabeca',(0,-.165,.34),(0,-.25,.255)),
 ('ombro.L','peito',(.05,-.02,.38),(.18,-.04,.36)),
 ('braco.L','ombro.L',(.18,-.04,.36),(.33,.03,.075)),
 ('antebraco.L','braco.L',(.33,.03,.075),(.225,-.27,-.205)),
 ('mao.L','antebraco.L',(.225,-.27,-.205),(.22,-.36,-.42)),
 ('coxa.L','quadril',(.085,.30,.07),(.14,.10,-.125)),
 ('canela.L','coxa.L',(.14,.10,-.125),(.17,.375,-.39)),
 ('pe.L','canela.L',(.17,.375,-.39),(.18,.19,-.485))])
def padre(maos):
  return dict(H=2.0,ossos=[
 ('quadril',None,(0,0,.0),(0,0,.09)),('coluna','quadril',(0,0,.09),(0,.01,.19)),
 ('peito','coluna',(0,.01,.19),(0,.01,.31)),('pescoco','peito',(0,.01,.31),(0,-.02,.37)),
 ('cabeca','pescoco',(0,-.02,.37),(0,-.02,.49)),
 ('ombro.L','peito',(.03,.01,.29),(.10,.01,.29)),
 ('braco.L','ombro.L',(.10,.01,.29),maos[0]),('antebraco.L','braco.L',maos[0],maos[1]),('mao.L','antebraco.L',maos[1],maos[2]),
 ('coxa.L','quadril',(.06,0,-.01),(.06,-.015,-.235)),('canela.L','coxa.L',(.06,-.015,-.235),(.065,.02,-.46)),('pe.L','canela.L',(.065,.02,-.46),(.075,-.09,-.49))])
CFG=dict(monstro=MON,padre=padre([(.145,.03,.12),(.09,-.10,.01),(.01,-.15,-.03)]))
CX=dict(padre=(-.005,.002),monstro=(.001,-.002))   # centro da caixa no modelo em que as juntas foram medidas
def montar(nome):
  c=CFG[nome];H=c['H'];P=lambda p:V((p[0]*H,p[1]*H,(p[2]+.5)*H))
  bpy.ops.wm.read_factory_settings(use_empty=True)
  bpy.ops.import_scene.gltf(filepath=f'{RAIZ}/assets/{nome}/fonte/{nome}_bruto.glb')
  me=[o for o in bpy.data.objects if o.type=='MESH'][0]
  mw=me.matrix_world.copy();me.parent=None;me.matrix_world=Matrix.Identity(4)
  for v in me.data.vertices:v.co=mw@v.co
  for o in list(bpy.data.objects):
    if o!=me:bpy.data.objects.remove(o)
  # caixa do modelo: altura H, pes no chao, centro em x/y (assim outro .glb do mesmo personagem tambem encaixa)
  mn=[min(v.co[i] for v in me.data.vertices) for i in range(3)];mx=[max(v.co[i] for v in me.data.vertices) for i in range(3)];k=H/(mx[2]-mn[2])
  for v in me.data.vertices:v.co=V(((v.co.x-(mn[0]+mx[0])/2+CX[nome][0])*k,(v.co.y-(mn[1]+mx[1])/2+CX[nome][1])*k,(v.co.z-mn[2])*k))
  bpy.context.view_layer.objects.active=me;me.select_set(True)
  bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.remove_doubles(threshold=.0005);bpy.ops.object.mode_set(mode='OBJECT');bpy.ops.object.shade_smooth()
  me.data.calc_loop_triangles();n=len(me.data.loop_triangles)
  if n>30000:
    m=me.modifiers.new('d','DECIMATE');m.ratio=26000/n;bpy.ops.object.modifier_apply(modifier='d')
  me.name=me.data.name=nome.capitalize()
  if nome=='monstro':   # alisa o volume entre as pernas (sobra do modelo)
    g=me.vertex_groups.new(name='liso')
    for v in me.data.vertices:
      d=max(abs(v.co.x)/(.085*H),abs(v.co.z-.57*H)/(.10*H))
      if d<1 and v.co.y>.02*H:g.add([v.index],min(1,(1-d)*3),'REPLACE')
    m=me.modifiers.new('s','SMOOTH');m.factor=.5;m.iterations=60;m.vertex_group='liso';bpy.ops.object.modifier_apply(modifier='s');me.vertex_groups.remove(me.vertex_groups['liso'])
  a=bpy.data.armatures.new('Esq');ao=bpy.data.objects.new('Esq',a);bpy.context.scene.collection.objects.link(ao)
  bpy.context.view_layer.objects.active=ao;bpy.ops.object.mode_set(mode='EDIT')
  L=[]
  for n,p,h,t in c['ossos']:
    L.append((n,p,h,t))
    if n.endswith('.L'):
      f=lambda q:(-q[0],q[1],q[2]);L.append((n[:-1]+'R',p[:-1]+'R' if p.endswith('.L') else p,f(h),f(t)))
  for n,p,h,t in L:
    b=a.edit_bones.new(n);b.head=P(h);b.tail=P(t);b.parent=a.edit_bones[p] if p else None
  bpy.ops.object.mode_set(mode='OBJECT')
  return me,ao,H
def pesos(nome,me,ao):
  bpy.ops.object.select_all(action='DESELECT');me.select_set(True);ao.select_set(True);bpy.context.view_layer.objects.active=ao
  bpy.ops.object.parent_set(type='ARMATURE_AUTO')
  n=[v.index for v in me.data.vertices if sum(g.weight for g in v.groups)<.01]
  print('INFO',nome,'verts',len(me.data.vertices),'sem peso',len(n))
  return n
X,Y,Z=V((1,0,0)),V((0,1,0)),V((0,0,1));FPS=30
def S1(u):return math.sin(2*math.pi*u)
def ease(t):t=max(0,min(1,t));return t*t*(3-2*t)
class Rig:
  def __init__(s,nome):
    s.nome=nome;s.me,s.ao,s.H=montar(nome);pesos(nome,s.me,s.ao);s.b={b.name:b for b in s.ao.data.bones};s.ordem=[b.name for b in s.ao.data.bones]
    bpy.context.scene.render.fps=FPS;bpy.context.scene.render.fps_base=1   # senao exporta a 24 e os clipes ficam lentos
    s.ao.animation_data_create()
    s.rest={n:s.b[n].matrix_local.copy() for n in s.ordem}
    for p in s.ao.pose.bones:p.rotation_mode='QUATERNION'
  # pose = {osso:(rotacao no espaco do modelo, relativa ao pai)}, raiz = deslocamento do quadril; ik = {osso_ponta:(alvo, rot mundo do pe/mao)}
  def calc(s,rot,raiz=V((0,0,0)),ik={}):
    G={}
    def fk(n,q):
      b=s.b[n];R=s.rest[n]
      if b.parent: pg=G[b.parent.name];base=pg@s.rest[b.parent.name].inverted()@R
      else: base=Matrix.Translation(raiz)@R
      h=base.translation;G[n]=Matrix.Translation(h)@(q.to_matrix().to_4x4())@Matrix.Translation(-h)@base
    feito=set()
    for n in s.ordem:
      if n in feito:continue
      alvo=next((k for k in ik if s.b[k].parent.parent.name==n),None)
      if not alvo: fk(n,rot.get(n,Quaternion()));continue
      m=s.b[alvo].parent.name;t,qw=ik[alvo]
      fk(n,Quaternion());fk(m,Quaternion());fk(alvo,Quaternion())
      A,B,C=[G[k].translation.copy() for k in(n,m,alvo)]
      la,lb=(B-A).length,(C-B).length;d=t-A;D=max(abs(la-lb)+1e-3,min(la+lb-1e-3,d.length))
      eixo=d.normalized();dob=(B-A)-eixo*(B-A).dot(eixo);dob=dob.normalized()
      c=(la*la+D*D-lb*lb)/(2*la*D);J=A+eixo*la*c+dob*la*math.sqrt(max(0,1-c*c));T=A+eixo*D
      q1=(B-A).rotation_difference(J-A);fk(n,q1)
      C2=(G[n]@s.rest[n].inverted()@s.rest[m]);c2=(C2@s.rest[m].inverted()@s.rest[alvo]).translation
      q2=(c2-J).rotation_difference(T-J);fk(m,q2)
      h=G[m]@s.rest[m].inverted()@s.rest[alvo];h=h.translation
      G[alvo]=Matrix.Translation(h)@qw.to_matrix().to_4x4()@s.rest[alvo].to_3x3().to_4x4()
      feito|={n,m,alvo}
    return G
  def clipe(s,nome,dur,f,loop):
    ac=bpy.data.actions.new(nome);s.ao.animation_data.action=ac;N=round(dur*FPS);ant={}
    for i in range(N+1):
      u=i/N
      if loop and i==N:u=0
      G=s.calc(*f(u))
      for n in s.ordem:
        b=s.b[n];P=b.parent
        loc=(s.rest[P.name].inverted()@s.rest[n]).inverted()@G[P.name].inverted()@G[n] if P else s.rest[n].inverted()@G[n]
        pb=s.ao.pose.bones[n];q=loc.to_quaternion()
        if n in ant and ant[n].dot(q)<0:q.negate()
        ant[n]=q;pb.rotation_quaternion=q;pb.keyframe_insert('rotation_quaternion',frame=i)
        if not P:pb.location=loc.translation;pb.keyframe_insert('location',frame=i)
    tr=s.ao.animation_data.nla_tracks.new();tr.name=nome;st=tr.strips.new(nome,0,ac);st.name=nome;tr.mute=True;s.ao.animation_data.action=None
    s.clips=getattr(s,'clips',{});s.clips[nome]=(tr,N)
  def exporta(s):
    for t,_ in s.clips.values():t.mute=False
    for o in list(bpy.data.objects):
      if o not in(s.me,s.ao):bpy.data.objects.remove(o)
    bpy.ops.export_scene.gltf(filepath=f'{RAIZ}/assets/{s.nome}/{s.nome}.glb',export_format='GLB',export_animation_mode='NLA_TRACKS',export_image_format='WEBP',export_image_quality=88,export_force_sampling=True)
    print('INFO',s.nome,os.path.getsize(f'{RAIZ}/assets/{s.nome}/{s.nome}.glb'))
R=lambda e,a:Quaternion(e,a)
# frente = -Y. rotacao + em X: topo vai para -Y?  (Z -> -Y) : R(X,+a) leva Z para -Y. inclina para a frente
def anima_padre():
  r=Rig('padre');H=r.H;hip=r.rest['quadril'].translation.z
  ASS=.58
  def corpo(k,u,tr=0):   # k=1 sentado, 0 em pe
    s_=math.sin(2*math.pi*u);rot={}
    rot['quadril']=R(X,.10*k);rot['coluna']=R(X,.16*k);rot['peito']=R(X,.12*k+.02*s_);rot['pescoco']=R(X,.18*k+.05)
    rot['cabeca']=R(X,.30*k+.02+.015*s_)@R(Y,.10*k+tr)@R(Z,.26*(1-k))   # o modelo olha 15 graus de lado: em pe, encara de frente
    for l,sg in(('.L',1),('.R',-1)):
      rot['coxa'+l]=R(X,-(1.45+.10)*k);rot['canela'+l]=R(X,1.50*k);rot['pe'+l]=R(X,-(-.05)*k)
      rot['braco'+l]=R(X,-.12*k)
    return rot,V((0,.06*k*H/2,(ASS-hip)*k))
  def sent(u):   # respira; uma vez por ciclo a cabeca da um estalo curto e cai de novo
    rot,d=corpo(1,(u*3)%1);j=0
    if u>.7:j=.22*math.exp(-(u-.7)*40)*min(1,(u-.7)*80)
    rot['cabeca']=rot['cabeca']@R(Y,-j)@R(X,-j*.6);rot['peito']=rot['peito']@R(Z,j*.2);return rot,d
  r.clipe('sentado',12,sent,True)
  def lev(u):
    k=1-ease((u-.1)/.6);rot,d=corpo(k,0)
    f=math.sin(math.pi*max(0,min(1,(u-.05)/.6)))   # joga o tronco para a frente ao subir
    rot['coluna']=rot['coluna']@R(X,.35*f)
    j=0
    for t0,a in((.74,.35),(.86,-.3)):
      if u>t0:j+=a*math.exp(-(u-t0)*22)*min(1,(u-t0)*60)
    rot['cabeca']=rot['cabeca']@R(Y,j)@R(X,-.25*f);return rot,d
  r.clipe('levantar',2.3,lev,False)
  def pe(u):
    t=.22*math.sin(math.pi*min(1,max(0,(u-.6)/.06)))*(1 if u<.63 else 1) if .6<u<.66 else 0
    rot,d=corpo(0,(u*2)%1,t+.10*S1(u));rot['pescoco']=rot['pescoco']@R(X,.10*ease((u-.6)*12)*(1-ease((u-.85)*8)));return rot,d
  r.clipe('em_pe',6,pe,True)
  r.exporta()
def anima_monstro():
  r=Rig('monstro');T={n:r.rest[n].translation.copy() for n in r.ordem};Q=Quaternion()
  S=lambda u:math.sin(2*math.pi*u)
  def passo(u,comp,alt,ap):  # devolve deslocamento (y,z,fase de voo) de um pe/mao
    u%=1
    if u<ap:return -comp/2+comp*u/ap,0,0
    k=(u-ap)/(1-ap);return comp/2-comp*ease(k),alt*math.sin(math.pi*k),math.sin(math.pi*k)
  def base(y=0,z=0,f=0,lado=0):return {},V((lado,y,z))
  def mem(ik,n,d,q=Q):ik[n]=(T[n]+d,q)
  def parado(u):
    b=S(u);rot={'quadril':R(X,.02*b),'coluna':R(X,.03*b),'peito':R(X,.03*S(u-.1)),'cabeca':R(X,-.05*b)@R(Y,.10*S(u)),'mandibula':R(X,-.10+.08*b)}
    ik={}
    for l in('.L','.R'):mem(ik,'pe'+l,V((0,0,0)))
    for l,sg in(('.L',1),('.R',-1)):
      rot['braco'+l]=R(X,.05*S(u-.15));rot['antebraco'+l]=R(X,-.05*S(u-.2*sg));rot['mao'+l]=R(X,.12*S(u*2+.25*sg))
    return rot,V((.015*S(u),0,-.02+.02*b)),ik
  def andar(u):
    rot={'quadril':R(Z,.10*S(u))@R(Y,.05*S(u)),'coluna':R(Z,-.08*S(u)),'peito':R(Z,-.12*S(u))@R(Y,-.05*S(u)),'cabeca':R(Z,.10*S(u))@R(X,.05*S(2*u)),'mandibula':R(X,.05*S(2*u))}
    ik={}
    for l,f in(('.L',0),('.R',.5)):
      y,z,v=passo(u+f,1.15,.22,.6);mem(ik,'pe'+l,V((0,y-.16,z)),R(X,.5*v))
    for l,f in(('.L',.5),('.R',0)):
      a=S(u+f+.25);rot['braco'+l]=R(X,-.24*a-.04);rot['antebraco'+l]=R(X,-.16*S(u+f+.15)-.12);rot['mao'+l]=R(X,.2*a)
    return rot,V((.05*S(u+.25),0,-.05+.03*math.cos(4*math.pi*u))),ik
  def correr(u):   # de quatro: maos e pes puxam o chao
    rot={'quadril':R(X,.14*S(u)),'coluna':R(X,.16*S(u+.1)),'peito':R(X,.12+.12*S(u+.2)),'pescoco':R(X,-.18),'cabeca':R(X,-.22-.12*S(u+.2)),'mandibula':R(X,.35)}
    ik={}
    for l,f in(('.L',0),('.R',.12)):
      y,z,v=passo(u+f,1.25,.28,.42);mem(ik,'pe'+l,V((0,y-.25,z)),R(X,.7*v))
    for l,f in(('.L',.45),('.R',.60)):
      y,z,v=passo(u+f,1.15,.34,.42);mem(ik,'mao'+l,V((0,y+.02,z+.02)),R(X,.8*v-.15))
    return rot,V((0,0,-.12+.09*S(u+.05))),ik
  def atacar(u):
    k=ease(u/.35);g=ease((u-.35)/.2);rot={'quadril':R(X,-.14*k+.16*g),'coluna':R(X,-.10*k+.14*g),'peito':R(X,-.10*k+.14*g),'cabeca':R(X,.25*k-.3*g)@R(Y,.35*g),'mandibula':R(X,.5*k)}
    ik={}
    for l in('.L','.R'):mem(ik,'pe'+l,V((0,0,0)))
    for l,sg in(('.L',1),('.R',-1)):
      rot['braco'+l]=R(X,-.55*k-.15*g)@R(Y,-sg*.40*k+sg*.45*g);rot['antebraco'+l]=R(X,-.25*k+.1*g);rot['mao'+l]=R(X,-.3*k+.2*g)
    return rot,V((0,-.18*g,.02*k-.05*g)),ik
  def ator(u):
    k=ease(u/.15)*(1-.35*ease((u-.5)/.5));t=.12*math.sin(u*60)*math.exp(-u*3);rot={'quadril':R(X,-.05*k),'coluna':R(X,-.07*k),'peito':R(X,-.08*k)@R(Z,.3*k),'cabeca':R(X,-.35*k)@R(Z,.7*k+t),'mandibula':R(X,.45*k)};ik={}
    for l in('.L','.R'):mem(ik,'pe'+l,V((0,0,0)))
    rot['braco.L']=R(X,-.75*k)@R(Y,.35*k);rot['antebraco.L']=R(X,-.75*k);rot['braco.R']=R(X,-.45*k);rot['antebraco.R']=R(X,-.45*k)
    return rot,V((0,.12*k,-.05*k)),ik
  r.clipe('parado',4,parado,True);r.clipe('andar',1.2,andar,True);r.clipe('correr',.56,correr,True);r.clipe('atacar',.9,atacar,False);r.clipe('atordoado',1.6,ator,False)
  r.exporta()

for n in sys.argv[sys.argv.index('--')+1:]:
  dict(padre=anima_padre,monstro=anima_monstro)[n]()
