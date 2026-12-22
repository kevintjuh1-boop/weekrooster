# Ingelezen door make_cloth.py: driehoeken uit een glb en samenhangende stukken.
import json, struct, numpy as np
def read_mesh(f, name):
    b=open(f,'rb').read(); L=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+L]); B=b[28+L:]
    def acc(i):
        a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]; t={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']]
        return np.frombuffer(B,t,a['count']*n,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n)
    m=next((m for m in j['meshes'] if m['name'] in (name, name+'_L', name+'_R')), None)
    if m is None: return None
    p=m['primitives'][0]; return acc(p['attributes']['POSITION']),(acc(p['attributes']['TEXCOORD_0']) if 'TEXCOORD_0' in p['attributes'] else None),acc(p['indices']).reshape(-1,3)
def components(P,F):
    _,inv=np.unique(np.round(P,4),axis=0,return_inverse=True); inv=inv.ravel(); par=list(range(inv.max()+1))
    def fd(x):
        while par[x]!=x: par[x]=par[par[x]]; x=par[x]
        return x
    for t in inv[F]:
        a,b,c=map(fd,t); par[b]=a; par[fd(c)]=a
    r=np.array([fd(x) for x in range(len(par))]); return r[inv]
