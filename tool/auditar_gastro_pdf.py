import json, re, unicodedata, sys
from difflib import SequenceMatcher
from pypdf import PdfReader

bank=json.load(open('assets/content/clinical.json',encoding='utf-8'))
pdf=PdfReader(r'C:\Users\Fran\Documents\Universidad\7mo año\Guevara\GUEVARA 100% REAL FULL NO FAKE.pdf')
cache={}
def text(page):
    if page not in cache: cache[page]=pdf.pages[page-1].extract_text() or ''
    return cache[page]
def norm(s):
    return re.sub(r'[^a-z0-9+\-]+',' ',unicodedata.normalize('NFD',s.lower()).encode('ascii','ignore').decode()).strip()
rows=[]
for q in bank['templates']:
    resto = '--resto' in sys.argv
    if resto:
        if not any(x.get('bank')=='Medicina_Interna_Resto_Guevara.docx' for x in q.get('sourceMetadata',{}).get('allReferences',[])): continue
    elif not any(re.search('digestiv|gastro',x,re.I) for x in q.get('clinicalPath',[])): continue
    refs=q.get('sourceMetadata',{}).get('allReferences',[])
    refs=[x for x in refs if re.search('Guevara 100',x.get('rawReference',''),re.I) and re.search(r'p[aá]gina PDF\s*(\d+)',x.get('rawReference',''),re.I)]
    if not refs: continue
    ref=refs[0]; page=int(re.search(r'p[aá]gina PDF\s*(\d+)',ref['rawReference'],re.I).group(1))
    chunks='\n'.join(text(i) for i in range(max(1,page-1),min(len(pdf.pages),page+2)+1))
    # Accented characters in this PDF sometimes extract as replacement glyphs.
    lines=chunks.splitlines(); target=norm(q['prompt'])[:85]; best=(-1,0)
    for i in range(len(lines)):
        window=norm(' '.join(lines[i:i+3]))[:len(target)+18]
        ratio=SequenceMatcher(None,target,window).ratio()
        if ratio>best[0]:best=(ratio,i)
    area='\n'.join(lines[best[1]:best[1]+55]); prompt_pdf=area.split('Seleccione una:')[0]; m=re.search(r'La respuesta correcta es:\s*(.+?)(?=\n(?:Pregunta\s+\d+|\d+/\d+/\d+|Page \d+|Seleccione una:)|\n\s*\n|$)',area,re.I|re.S)
    answer=re.sub(r'\s+',' ',m.group(1)).strip() if m else None
    score=SequenceMatcher(None,norm(q['answer']),norm(answer or '')).ratio()
    appprompt=norm(q['prompt']); pdfprompt=norm(prompt_pdf); prompt_ratio=len(appprompt)/max(1,len(pdfprompt));
    rows.append({'code':q.get('sourceMetadata',{}).get('shortCode'),'status':q['status'],'page':page,'promptMatch':round(best[0],3),'promptLengthRatio':round(prompt_ratio,3),'appPrompt':q['prompt'],'pdfPrompt':re.sub(r'\s+',' ',prompt_pdf).strip(),'answer':q['answer'],'pdfAnswer':answer,'answerMatch':round(score,3)})
json.dump(rows,open('build_today/auditoria_resto_pdf.json' if '--resto' in sys.argv else 'build_today/auditoria_gastro_pdf.json','w',encoding='utf-8'),ensure_ascii=False,indent=2)
print('Fichas con referencia al PDF:',len(rows),'coincidencias de enunciado fuertes:',sum(x['promptMatch']>=.72 for x in rows),'con respuesta textual recuperada:',sum(x['promptMatch']>=.72 and x['pdfAnswer'] is not None for x in rows))
print('Respuestas con inicio coincidente:',sum(bool(x['pdfAnswer']) and norm(x['pdfAnswer']).startswith(norm(x['answer'])) for x in rows))
