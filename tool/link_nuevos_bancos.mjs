import fs from 'node:fs';
const path='assets/content/clinical.json',bank=JSON.parse(fs.readFileSync(path,'utf8'));
const norm=s=>s.normalize('NFKD').replace(/[\u0300-\u036f]/g,'').toLowerCase().replace(/[^a-z0-9]+/g,' ').trim().replace(/\s+/g,' ');
const aliases={'ACV':'Accidente cerebrovascular','Cefalea':'Cefaleas','Pares craneales y neurooftalmología':'Pares craneales','Neuropatías periféricas y radiculopatías':'Neuropatías periféricas'};
let linked=0;
for(const batch of ['neurologia','cardiologia','cardio2','ginecologia','obstetricia','cirugia']){
 const folder=bank.folders.find(f=>f.id===(batch==='cardio2'?'cardiologia':batch));
 const audit=JSON.parse(fs.readFileSync(`build_today/nuevos_bancos/${batch}_revision.json`));
 for(const g of audit.groups){if(g.conflict||!g.hits.length)continue;const item=bank.templates.find(x=>x.id===g.hits[0].id);if(!item)throw Error('Ficha existente no encontrada');
  for(const q of g.copies){const name=aliases[q.subtheme]??q.subtheme;let id=folder.themeIds.find(id=>norm(bank.themes.find(t=>t.id===id)?.name??'')===norm(name));if(!id){id=`${folder.id}_${norm(name).replace(/ /g,'_')}`;if(bank.themes.some(t=>t.id===id))throw Error('Tema duplicado');bank.themes.push({id,name});folder.themeIds.push(id)}if(folder.id==='cirugia'&&name==='Urología quirúrgica'){const sub=folder.subfolders.find(f=>f.id==='urologia');if(!sub.themeIds.includes(id))sub.themeIds.push(id)}const old=item.clinicalThemes??[item.clinicalTheme];if(!old.includes(id)){item.clinicalThemes=[...old,id];linked++}}
 }
}
fs.writeFileSync(path,JSON.stringify(bank,null,2)+'\n');console.log(`Vínculos temáticos añadidos: ${linked}`);
