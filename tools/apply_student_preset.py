"""Audit local preset references and apply equivalent source assets without rebaking geometry.
Reads ZIP data only. Never runs VaM plugins or copies its pose/physics into gameplay.
"""
import json, hashlib, zipfile, re
from pathlib import Path
from vam_heroine_assets import extract

ROOT=Path(__file__).resolve().parent.parent
BASE=ROOT/'assets/characters/custom_student'

def digest(data): return hashlib.sha256(data).hexdigest()

def storables(preset): return {s['id']:s for s in preset['atoms'][0]['storables']}

def run():
    config=json.loads((BASE/'source_preset.json').read_text(encoding='utf-8-sig'))
    vam=Path(config['vam_root'])
    current_bytes=(vam/config['preset_path']).read_bytes()
    prior_bytes=(vam/config['previous_preset_path']).read_bytes()
    current=storables(json.loads(current_bytes.decode('utf-8-sig')))
    prior=storables(json.loads(prior_bytes.decode('utf-8-sig')))
    same={key:current['geometry'][key]==prior['geometry'][key] for key in ['clothing','hair']}
    same['textures']=current['textures']==prior['textures']
    material_ids=[key for key in current if 'Material' in key or key in ['skin','irises','sclera','mouth','tongue','FemaleEyelashes']]
    same['material_options']=all(current[key]==prior.get(key) for key in material_ids)
    targets={}
    def add(uri,kind):
        if not isinstance(uri,str) or ':/' not in uri: return
        package,entry=uri.split(':/',1)
        if package=='SELF' or not re.fullmatch(r'[A-Za-z0-9_.()\[\]& -]+',package):
            raise ValueError('Unsupported preset URI: '+uri)
        targets[(package,entry)]=kind
    for kind in ['clothing','hair']:
        for item in current['geometry'][kind]:
            for extension in ['.vam','.vaj','.vab']: add(item['id'][:-4]+extension,kind)
    for morph in current['geometry']['morphs']:
        if ':/' in morph['uid']:
            add(morph['uid'],'morph metadata')
            add(morph['uid'][:-4]+'.vmb','morph data')
    for value in current.values():
        for key,item in value.items():
            if (key.endswith('Url') or key.startswith('customTexture_')) and isinstance(item,str) and ':/' in item:
                add(item,'texture')
    checked=[]; missing=[]; packages={}
    for (package,entry),kind in sorted(targets.items()):
        archive_path=vam/'AddonPackages'/(package+'.var')
        if not archive_path.is_file():
            missing.append(package+':/'+entry); continue
        with zipfile.ZipFile(archive_path) as archive:
            if entry not in archive.namelist():
                missing.append(package+':/'+entry); continue
            data=archive.read(entry)
            meta=json.loads(archive.read('meta.json'))
        packages[package]={key:meta.get(key,'') for key in ['creatorName','licenseType']}
        checked.append({'uri':package+':/'+entry,'kind':kind,'bytes':len(data),'sha256':digest(data)})
    changed=[key for key in current if current[key]!=prior.get(key)]
    report={'preset':config['preset_path'],'preset_sha256':digest(current_bytes),
            'compared_to':config['previous_preset_path'],'previous_sha256':digest(prior_bytes),
            'same_source_assets':same,'clothing_count':len(current['geometry']['clothing']),
            'hair_count':len(current['geometry']['hair']),'morph_count':len(current['geometry']['morphs']),
            'checked_references':len(checked),'missing':missing,'packages':packages,'references':checked,
            'changed_storable_ids':changed,'scope':'Source assets/materials only. Saved pose, wind, cloth forces and morph values are not applied as gameplay simulation.',
            'hair_geometry':config['hair_geometry']}
    audit_path=BASE/'vam_source'/('preset-'+Path(config['preset_path']).stem+'-audit.json')
    audit_path.write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf-8')
    if missing: raise ValueError('Missing referenced assets: '+str(missing))
    if not all(same.values()):
        raise ValueError('Changed source assets require a full geometry/material review; no existing assets overwritten.')
    protected=['heroine_skinned.glb','heroine_animations.res','dcc/heroine_editable.blend','hair_physics_profile.tres','portraits/student_neutral_v1.png']
    before={path:digest((BASE/path).read_bytes()) for path in protected}
    extract(vam,BASE,config['preset_path'])
    build=json.loads((BASE/'build_report.json').read_text(encoding='utf-8'))
    build['source_preset']=config['preset_path']
    build['preset_application']={'source_assets_identical':True,'geometry_rebuilt':False,'audit':str(audit_path.relative_to(BASE)).replace('\\','/')}
    (BASE/'build_report.json').write_text(json.dumps(build,indent=2,ensure_ascii=False),encoding='utf-8')
    report['protected_files_unchanged']=all(digest((BASE/path).read_bytes())==sha for path,sha in before.items())
    report['protected_hashes']=before
    assert report['protected_files_unchanged']
    audit_path.write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf-8')
    print('PRESET_APPLIED',json.dumps({key:report[key] for key in ['preset','same_source_assets','checked_references','missing','protected_files_unchanged']}))

if __name__=='__main__': run()
