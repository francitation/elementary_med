import json,re,unicodedata
from difflib import SequenceMatcher
from pathlib import Path

def clean(s):
 return re.sub(r'[^a-z0-9+\-<>]+',' ',unicodedata.normalize('NFD',s.lower()).encode('ascii','ignore').decode()).strip()
def section(file,start,end,keyend):
 lines=Path(file).read_text(encoding='utf8').splitlines(); a=next(i for i,x in enumerate(lines) if i>100 and re.search(start,x,re.I)); b=next(i for i,x in enumerate(lines[a+1:],a+1) if re.search(end,x,re.I));
 originals={};exam=0; current=None
 for line in lines[a+1:b]:
  s=line.strip();m=re.match(r'Prueba\s*(\d+)',s,re.I)
  if m:exam=int(m.group(1));current=None;continue
  m=re.match(r'^(\d+)\)\s*(.+)',s)
  if m:
   current={'prompt':m.group(2),'options':{}};originals[(exam,int(m.group(1)))]=current;continue
  m=re.match(r'^([a-e])\)\s*(.+)',s,re.I)
  if m and current:current['options'][m.group(1).upper()]=m.group(2);continue
  if s and current:
   if current['options']: current['options'][list(current['options'])[-1]]+=' '+s
   else:current['prompt']+=' '+s
 keys={};exam=0;num=None
 for line in lines[b+1:]:
  s=line.strip()
  if re.search(keyend,s,re.I):break
  m=re.match(r'Prueba\s*(\d+)',s,re.I)
  if m:exam=int(m.group(1));num=None;continue
  if re.fullmatch(r'\d+',s):num=int(s);continue
  if re.fullmatch(r'[A-E]',s,re.I) and num is not None:keys[(exam,num)]=s.upper();num=None
 return originals,keys

mi='build_today/libro_medicina_original.txt';ci='build_today/libro_cirugia_original.txt';pe='build_today/libro_pediatria_original.txt'
configs=[
 ('cirugia',ci,r'^I\) CIRUGÍA PRUEBAS Y ANESTESIA',r'^CIRUGÍA RESPUESTAS$',r'^II\)'),
 ('cirugia_grandes',ci,r'^VIII\) PRUEBAS GRANDES CIRUGÍA',r'^PRUEBAS GRANDES CIRUGÍA.*RESPUESTAS$',r'^IX\)'),
 ('pediatria',pe,r'^II\) PEDIATRÍA PRUEBAS$',r'^RESPUESTAS PEDIATRÍA$',r'^IX\)'),
 ('neonato',pe,r'^I\) NEONATOLOGÍA PRUEBAS$',r'^RESPUESTAS NEONATOLOGÍA$',r'^II\)'),
 ('pediatria_grandes',pe,r'^IX\) PEDIATRÍA PRUEBAS GRANDES$',r'^RESPUESTAS PEDIATRÍA PRUEBAS GRANDES$',r'^X\)'),
 ('nefro',mi,r'^IV\) NEFROLOGÍA PRUEBAS$',r'^NEFROLOGÍA RESPUESTAS$',r'^V\)'),
 ('infecto',mi,r'^VIII\) INFECTOLOGÍA PRUEBAS$',r'^INFECTOLOGÍA RESPUESTAS$',r'^IX\)'),
 ('resp',mi,r'^II\) RESPIRATORIO PRUEBAS$',r'^RESPIRATORIO RESPUESTAS$',r'^III\)'),
 ('cardio',mi,r'^I\) CARDIOLOGÍA PRUEBAS$',r'^CARDIOLOGÍA RESPUESTAS$',r'^II\)'),
 ('neuro',mi,r'^V\) NEUROLOGÍA PRUEBAS$',r'^NEUROLOGÍA RESPUESTAS$',r'^VI\)'),
 ('endo',mi,r'^VI\) ENDOCRINOLOGÍA, DIABETES Y NUTRICIÓN PRUEBAS$',r'^ENDOCRINOLOGÍA, DIABETES Y NUTRICIÓN RESPUESTAS$',r'^VII\)'),
 ('mixto',pe,r'^III\) COMPILADO GINECOLOGÍA Y OBSTETRICIA PRUEBAS GRANDES$',r'^RESPUESTAS COMPILADO GINECOLOGÍA Y OBSTETRICIA$',r'^I\) NEONATOLOGÍA'),
]
indices={}
for name,f,a,b,c in configs:
 try:indices[name]=section(f,a,b,c)
 except StopIteration: print('SECCION NO ENCONTRADA:',name)
print('Índices:',[(k,len(v[0]),len(v[1])) for k,v in indices.items()])
def which(s):
 s=clean(s)
 if 'cirugia y anestesia' in s:return 'cirugia'
 if 'cirugia' in s and 'pruebas grandes' in s:return 'cirugia_grandes'
 if 'neonatologia' in s:return 'neonato'
 if 'pruebas grandes de pediatria' in s:return 'pediatria_grandes'
 if 'pediatria' in s and 'pediatria prueba' in s:return 'pediatria'
 if 'nefrologia' in s:return 'nefro'
 if 'infectologia' in s:return 'infecto'
 if 'respiratorio' in s:return 'resp'
 if 'cardiologia' in s:return 'cardio'
 if 'neurologia' in s:return 'neuro'
 if 'endocrinologia' in s:return 'endo'
 if 'compilado mixto' in s:return 'mixto'
 return None
bank=json.loads(Path('assets/content/clinical.json').read_text(encoding='utf8'));out=[]
for q in bank['templates']:
 if not any(re.search('digestiv|gastro',x,re.I) for x in q.get('clinicalPath',[])):continue
 for ref in q.get('sourceMetadata',{}).get('allReferences',[]):
  raw=ref.get('rawReference',''); kind=which(raw); match=re.search(r'prueba\s*(\d+)\s*,?\s*pregunta\s*(\d+)',raw,re.I)
  if not kind or kind not in indices or not match:continue
  exam,num=map(int,match.groups());o=indices[kind][0].get((exam,num)); k=indices[kind][1].get((exam,num));
  if not o or not k:out.append({'code':q['sourceMetadata']['shortCode'],'source':raw,'issue':'pregunta o pauta no encontrada'});continue
  source=o['options'].get(k,''); score=SequenceMatcher(None,clean(q['prompt']),clean(o['prompt'])).ratio()
  options=q['options']; exact=[x for x in options if clean(x)==clean(source)]; pairs=sorted(((SequenceMatcher(None,clean(x),clean(source)).ratio(),x) for x in options),reverse=True); chosen=exact[0] if exact else pairs[0][1]
  out.append({'code':q['sourceMetadata']['shortCode'],'source':raw,'id':q['id'],'status':q['status'],'score':round(score,3),'key':k,'sourcePrompt':o['prompt'],'sourceOptions':o['options'],'appPrompt':q['prompt'],'appOptions':options,'sourceAnswer':source,'appAnswer':q['answer'],'optionMatch':round(pairs[0][0],3),'match':clean(q['answer'])==clean(chosen)})
Path('build_today/auditoria_digestivo_fuentes.json').write_text(json.dumps(out,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
print('Referencias',len(out),'coincidentes fuertes',sum(x.get('score',0)>.92 and x.get('optionMatch',0)>.94 for x in out),'discrepancias',sum(x.get('score',0)>.92 and x.get('optionMatch',0)>.94 and not x['match'] for x in out),'por revisar',sum(x.get('score',0)<=.92 or x.get('optionMatch',0)<=.94 for x in out))
