"""Read-only, bounded extraction of user-selected local VaM assets. No plugins run."""
import io, json, struct, zipfile, hashlib, re
from pathlib import Path

class Reader:
    def __init__(self,data): self.stream=io.BytesIO(data)
    def read(self,n):
        value=self.stream.read(n)
        if len(value)!=n: raise ValueError('Truncated VAB')
        return value
    def integer(self): return struct.unpack('<i',self.read(4))[0]
    def floats(self,n): return struct.unpack('<'+'f'*n,self.read(4*n))
    def text(self):
        size=0
        for shift in range(0,35,7):
            byte=self.read(1)[0]; size|=(byte&127)<<shift
            if byte<128: break
        if size>100000: raise ValueError('Invalid VAB string')
        return self.read(size).decode('utf-8')
    def count(self,maximum=1000000):
        count=self.integer()
        if not 0<=count<=maximum: raise ValueError('Invalid VAB array count')
        return count

def read_clothing(data):
    r=Reader(data)
    assert (r.text(),r.text(),r.text(),r.text())==('DynamicStore','1.0','DAZMesh','1.0')
    identifiers=[r.text() for _ in range(4)]
    positions=[r.floats(3) for _ in range(r.count())]
    materials=[r.text() for _ in range(r.count(1000))]
    count=r.count()
    def polygons():
        result=[]
        for _ in range(count):
            mat=r.integer(); n=r.count(32)
            assert 3<=n<=32 and 0<=mat<len(materials)
            result.append((mat,[r.integer() for _ in range(n)]))
        return result
    faces=polygons(); uv_faces=polygons()
    uvs=[r.floats(2) for _ in range(r.count())]
    duplicates=[tuple(r.integer() for _ in range(3)) for _ in range(r.count())]
    assert r.text()=='DAZSkinWrap' and r.text()=='1.0'
    wrap_name=r.text()
    assert r.text()=='DAZSkinWrapStore' and r.text()=='1.0'
    wrap=[(tuple(r.integer() for _ in range(4)),r.floats(6)) for _ in range(r.count())]
    assert len(wrap)>=len(positions)
    assert all(0<=v<len(positions) for _,face in faces for v in face)
    assert all(0<=v<len(uvs) for _,face in uv_faces for v in face)
    return dict(positions=positions,materials=materials,faces=faces,uv_faces=uv_faces,uvs=uvs,wrap=wrap,identifiers=identifiers)

def read_hair(data):
    r=Reader(data)
    assert (r.text(),r.text())==('DynamicStore','1.0')
    assert r.read(1)==b'\x01'
    assert r.text()=='RuntimeHairGeometryCreator' and r.text() in ['1.0','1.1']
    scalp=r.text(); segments=r.count(256); segment_length=r.floats(1)[0]
    mask_name=r.text(); r.read(r.count())
    strands=[]
    for _ in range(r.count()):
        index=r.integer()
        points=[r.floats(3) for _ in range(r.count(1000))]
        if len(points)>1: strands.append(points)
    return dict(scalp=scalp,segments=segments,strands=strands)

def extract(vam,base,preset_path):
    vam,base=Path(vam),Path(base)
    raw=base/'vam_source'; raw.mkdir(exist_ok=True); (raw/'.gdignore').write_text('')
    textures=base/'textures'; textures.mkdir(parents=True,exist_ok=True)
    preset_bytes=(vam/preset_path).read_bytes()
    (raw/'full_preset.json').write_bytes(preset_bytes)
    preset=json.loads(preset_bytes.decode('utf-8-sig'))
    storables=preset['atoms'][0]['storables']
    table={s['id']:s for s in storables}
    receipts=[]; packages={}
    def get(package,entry,label,dest):
        with zipfile.ZipFile(vam/'AddonPackages'/f'{package}.var') as archive:
            value=archive.read(entry)
            metadata=json.loads(archive.read('meta.json'))
        packages[package]={'creator':metadata.get('creatorName',''),'license':metadata.get('licenseType',''),'promotional_link':metadata.get('promotionalLink','')}
        dest.write_bytes(value)
        receipts.append(dict(package=package,entry=entry,file=str(dest.relative_to(base)),sha256=hashlib.sha256(value).hexdigest(),role=label))
        return value
    skin=table['textures']
    roles={'faceDiffuseUrl':'face_base.png','faceDecalUrl':'face_makeup.png','torsoDiffuseUrl':'torso_base.png','limbsDiffuseUrl':'limbs_base.png',
           'faceNormalUrl':'face_normal.png','limbsNormalUrl':'limbs_normal.png',
           'faceSpecularUrl':'face_specular.jpg','torsoSpecularUrl':'torso_specular.jpg','limbsSpecularUrl':'limbs_specular.png',
           'faceGlossUrl':'face_gloss.jpg','torsoGlossUrl':'torso_gloss.jpg','limbsGlossUrl':'limbs_gloss.png'}
    body_maps={}
    for key,filename in roles.items():
        package,entry=skin[key].split(':/',1)
        get(package,entry,key,textures/filename)
        body_maps[key]='textures/'+filename
    for s in storables:
        if s['id'] in ['mouth','tongue'] and s.get('customTexture_MainTex'):
            package,entry=s['customTexture_MainTex'].split(':/',1)
            get(package,entry,s['id'],textures/(s['id']+'.jpg'))
    iris_normal=''
    if table.get('irises',{}).get('customTexture_BumpMap'):
        package,entry=table['irises']['customTexture_BumpMap'].split(':/',1)
        get(package,entry,'iris normal',textures/'iris_normal.jpg')
        iris_normal='textures/iris_normal.jpg'
    geometry=table['geometry']
    chosen={
        'YameteOuji:Blouse_OL01LS_SE':'OriginalBlouse',
        'YameteOuji:U01_BowA':'OriginalRibbon',
        'maru01:skirt01m2':'OriginalSkirt',
        'YameteOuji:Shoes_LoaferA10':'OriginalShoes',
        'YameteOuji:Under_PantyhoseWaistReinforced':'OriginalStockings',
        'paledriver:Eyes upper shadow':'OriginalEyeUpper',
        'paledriver:Eyes side shadow':'OriginalEyeSide',
        'paledriver:Eyes bottom shadow':'OriginalEyeBottom',
        'paledriver:Eyes reflection':'OriginalEyeReflection'
    }
    clothes=[]
    for item in geometry['clothing']:
        if item.get('internalId') not in chosen or item.get('enabled')!='true': continue
        label=chosen[item['internalId']]
        package,entry=item['id'].split(':/',1)
        stem=entry[:-4]
        binary=get(package,stem+'.vab',label,raw/(label+'.vab'))
        settings=json.loads(get(package,stem+'.vaj',label,raw/(label+'.vaj')))
        mesh=read_clothing(binary)
        material_settings=[]
        for material in mesh['materials']:
            options=[s for s in settings['storables'] if 'Material' in s['id'] and any(k.startswith('customTexture') for k in s)]
            default=next((s for s in options if s['id'].endswith('Material'+material)),None)
            if default is None:
                default=next((s for s in options if s['id'].endswith('MaterialCombined')),None)
            if default is None and len(options)==1: default=options[0]
            if default is None: raise ValueError('Unresolved material settings: '+label+' / '+material)
            overrides=next((s for s in storables if s['id']==default.get('id')), {})
            merged={**default,**overrides}
            merged['maps']={}
            for prop,role in [('customTexture_MainTex','diffuse'),('customTexture_BumpMap','normal'),('customTexture_SpecTex','specular'),('customTexture_GlossTex','gloss'),('customTexture_AlphaTex','alpha'),('customTexture_DecalTex','decal')]:
                filename=merged.get(prop,'')
                if not filename: continue
                if ':/' in filename:
                    texture_package,texture_entry=filename.split(':/',1)
                    if texture_package=='SELF': texture_package=package
                else: texture_package,texture_entry=package,str(Path(entry).parent/filename).replace('\\','/')
                safe=re.sub(r'[^a-zA-Z0-9_.-]','_',material)
                destination=textures/(label+'_'+safe+'_'+role+Path(filename).suffix)
                get(texture_package,texture_entry,label+' '+role,destination)
                merged['maps'][role]='textures/'+destination.name
                merged['local_'+role]=str(destination)
            material_settings.append(merged)
        clothes.append(dict(label=label,mesh=mesh,materials=material_settings))
    hair=[]
    for index,item in enumerate(geometry['hair']):
        if item.get('enabled')!='true': continue
        package,entry=item['id'].split(':/',1)
        label='HairGuide_'+str(index)
        binary=get(package,entry[:-4]+'.vab',label,raw/(label+'.vab'))
        defaults=json.loads(get(package,entry[:-4]+'.vaj',label,raw/(label+'.vaj')))
        sim_id=item['internalId']+'Sim'
        settings={**next((s for s in defaults['storables'] if s['id']==sim_id),{}),**table.get(sim_id,{})}
        hair.append({'label':label,'source_id':item['internalId'],'settings':settings,**read_hair(binary)})
    profile={'preset':preset_path,'body_maps':body_maps,'iris_normal':iris_normal,'body_settings':{key:table[key] for key in ['skin','irises','sclera','mouth','tongue','FemaleEyelashes'] if key in table},
             'materials':{c['label']+'_'+name:{'maps':settings['maps'],'settings':{k:v for k,v in settings.items() if k not in ['maps'] and not k.startswith('local_')}} for c in clothes for name,settings in zip(c['mesh']['materials'],c['materials'])},
             'hair_settings':{h['source_id']:h['settings'] for h in hair},'morphs':geometry['morphs']}
    (base/'material_profile.json').write_text(json.dumps(profile,indent=2,ensure_ascii=False),encoding='utf-8')
    manifest={'preset':preset_path,'preset_sha256':hashlib.sha256(preset_bytes).hexdigest(),'packages':packages,'files':receipts,'scope':'visible outer clothes, stockings, four eye overlays, skin/makeup/PBR maps and groom data from full preset; no plugin code or physics executed'}
    (raw/'manifest.json').write_text(json.dumps(manifest,indent=2,ensure_ascii=False),encoding='utf-8')
    return {'clothes':clothes,'hair':hair}
