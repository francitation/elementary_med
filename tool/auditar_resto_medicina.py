import json, re, runpy
from difflib import SequenceMatcher
from pathlib import Path

base=runpy.run_path('tool/auditar_digestivo_fuentes.py')
indices=base['indices']; section=base['section']; clean=base['clean']; which=base['which']
mi='build_today/libro_medicina_original.txt'
extra={
 'gastro':(r'^III\) GASTROENTEROLOGÍA PRUEBAS$',r'^GASTROENTEROLOGÍA RESPUESTAS$',r'^IV\)'),
 'reuma':(r'^VII\) REUMATOLOGÍA PREGUNTAS$',r'^REUMATOLOGÍA RESPUESTAS$',r'^VIII\)'),
 'hemato':(r'^IX\) HEMATO-ONCOLOGÍA PRUEBAS$',r'^HEMATO-ONCOLOGÍA RESPUESTAS$',r'^X\)'),
 'mix':(r'^X\) MIX DE PREGUNTAS DE MEDICINA INTERNA$',r'^MIX DE MEDICINA INTERNA RESPUESTAS$',r'^XI\)'),
}
for k,parts in extra.items():
 try: indices[k]=section(mi,*parts)
 except StopIteration:print('No se encontró sección',k)
print('Nuevas secciones',[(k,len(indices[k][0]),len(indices[k][1])) for k in extra if k in indices])
def kind_for(s):
 s=clean(s)
 if 'gastroenterologia' in s:return 'gastro'
 if 'reumatologia' in s:return 'reuma'
 if 'hemato oncologia' in s or 'hemato oncologia' in s.replace('-',' '):return 'hemato'
 if 'mix de medicina interna' in s:return 'mix'
 return which(s)
bank=json.loads(Path('assets/content/clinical.json').read_text(encoding='utf8'));out=[];unmapped=[]
for q in bank['templates']:
 refs=[r for r in q.get('sourceMetadata',{}).get('allReferences',[]) if r.get('bank')=='Medicina_Interna_Resto_Guevara.docx']
 if not refs:continue
 for ref in refs:
  raw=ref.get('rawReference','');kind=kind_for(raw); match=re.search(r'prueba\s*(\d+)\s*,?\s*pregunta\s*(\d+)',raw,re.I)
  if not kind or kind not in indices or not match:unmapped.append({'code':q['sourceMetadata']['shortCode'],'source':raw});continue
  exam,num=map(int,match.groups());o=indices[kind][0].get((exam,num));key=indices[kind][1].get((exam,num));
  if not o or not key:out.append({'code':q['sourceMetadata']['shortCode'],'kind':kind,'exam':exam,'num':num,'issue':'sin pregunta o pauta'});continue
  answer=o['options'].get(key,''); prompt_score=SequenceMatcher(None,clean(q['prompt']),clean(o['prompt'])).ratio()
  pairs=sorted(((SequenceMatcher(None,clean(x),clean(answer)).ratio(),x) for x in q['options']),reverse=True);exact=[x for x in q['options'] if clean(x)==clean(answer)];chosen=exact[0] if exact else pairs[0][1]
  out.append({'code':q['sourceMetadata']['shortCode'],'kind':kind,'exam':exam,'num':num,'status':q['status'],'promptScore':round(prompt_score,3),'key':key,'sourcePrompt':o['prompt'],'sourceOptions':o['options'],'appPrompt':q['prompt'],'appOptions':q['options'],'sourceAnswer':answer,'appAnswer':q['answer'],'optionScore':round(pairs[0][0],3),'match':clean(q['answer'])==clean(chosen),'resolution':q.get('sourceMetadata',{}).get('answerKeyResolution')})
Path('build_today/auditoria_resto_medicina.json').write_text(json.dumps({'rows':out,'unmapped':unmapped},ensure_ascii=False,indent=2)+'\n',encoding='utf8')
safe=[x for x in out if x.get('promptScore',0)>.97 and x.get('optionScore',0)>.98];bad=[x for x in safe if not x['match']]
print('Filas',len(out),'identificación fuerte',len(safe),'diferencias',len(bad),'revisión manual',len(out)-len(safe),'otras fuentes',len(unmapped))
print('Diferencias por sección:',{k:sum(x['kind']==k for x in bad) for k in sorted({x['kind'] for x in bad})})
