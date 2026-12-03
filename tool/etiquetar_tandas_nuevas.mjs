import fs from 'node:fs';
const path='assets/content/clinical.json', bank=JSON.parse(fs.readFileSync(path,'utf8'));
const versions=new Set(['clinical-neurologia-v1','clinical-cardiologia-v1','clinical-ginecologia-v1','clinical-obstetricia-v1','clinical-cirugia-v1']);
const target=bank.templates.filter(q=>versions.has(q.version)&&q.sourceMetadata?.analysisCategory==='Sin clasificar');
const groups={
  'Tratamiento':[2674,2685,2768,2924,2926,2930,2937,2952,2975,2976,3000,3007,3106,3111,3118,3119,3123,3126,3127,3131,3133,3136,3140,3143,3147,3151,3152,3155,3157,3161,3162,3163,3166,3169,3171,3323,3337,3388,3404,3436,3608,3615,3621],
  'Prevención y salud pública':[2784,2785,2786,2787,2788,2789,2790,2988,3145,3146,3164,3196,3219,3283,3295,3298,3413,3479,3481,3489,3510,3531,3534,3684],
  'Complicaciones':[2977,3116,3125,3149,3154,3219,3258,3314,3320,3389,3397,3403,3405,3406,3410,3414,3418,3434,3459,3491,3530,3541],
  'Pronóstico':[2896,3049,3529,3678],
  'Seguimiento':[2997,3479,3481,3489,3608],
  'Criterios y confirmación diagnóstica':[2601,2602,2619,2630,2633,2635,2638,2640,2663,2671,2692,2694,2699,2700,2703,2709,2718,2725,2735,2744,2746,2747,2748,2749,2750,2753,2756,2761,2766,2770,2772,2779,2780,2781,2796,2799,2800,2801,2803,2804,2806,2809,2814,2821,2822,2825,2828,2829,2831,2832,2834,2835,2836,2837,2841,2843,2846,2847,2852,2855,2862,2864,2865,2866,2870,2872,2873,2874,2875,2876,2877,2883,2884,2885,2886,2895,2906,2917,2921,2932,2942,2949,2964,2982,2992,2995,3008,3010,3011,3014,3024,3027,3032,3033,3052,3055,3068,3074,3091,3094,3121,3148,3174,3180,3220,3229,3231,3239,3254,3255,3260,3262,3263,3267,3278,3279,3282,3284,3286,3287,3289,3292,3293,3297,3299,3304,3324,3332,3344,3392,3395,3409,3421,3423,3424,3425,3429,3430,3435,3442,3453,3469,3475,3482,3505,3520,3521,3535,3539,3540,3550,3555,3563,3565,3577,3604,3605,3606,3613,3616,3622,3644,3646,3651,3689],
};
const overrides=new Map();
for(const [category, ids] of Object.entries(groups))for(const id of ids)if(!overrides.has(id))overrides.set(id,category);
const report=[];
for(const q of target){const code=q.sourceMetadata.shortCode,n=Number(code.slice(3)),category=overrides.get(n)??'Definiciones y mecanismos básicos';q.sourceMetadata.analysisCategory=category;q.sourceMetadata.analysisCategoryMethod='Revisión de categoría por tipo de pregunta';report.push({code,category,topic:q.clinicalPath[2],subtopic:q.clinicalPath[3],prompt:q.prompt});}
const issues={
 'CL-2782':'El enunciado hace referencia a una tabla que no figura en la pregunta.',
 'CL-3067':'Faltan los valores de lípidos; existe una copia corregida como CL-380.',
 'CL-3265':'Falta el diámetro del mioma en el enunciado.',
 'CL-2865':'El enunciado comienza con un fragmento ajeno antes de la pregunta.',
 'CL-3475':'El enunciado comienza con un fragmento ajeno antes de la pregunta.',
};
for(const [code,reason] of Object.entries(issues)){const q=bank.templates.find(x=>x.sourceMetadata?.shortCode===code);if(!q)throw Error(`No se encuentra ${code}`);q.status='pending';q.pendingReason=reason;if(code==='CL-3067'){const original=bank.templates.find(x=>x.sourceMetadata?.shortCode==='CL-380');original.sourceMetadata.allReferences??=[];for(const ref of q.sourceMetadata.allReferences??[])if(!original.sourceMetadata.allReferences.some(r=>r.bank===ref.bank&&r.compilationQuestionNumber===ref.compilationQuestionNumber))original.sourceMetadata.allReferences.push(ref);}}
fs.writeFileSync(path,JSON.stringify(bank,null,2)+'\n');fs.writeFileSync('build_today/nuevos_bancos/etiquetado_revision.json',JSON.stringify({classified:report,issues},null,2)+'\n');console.log(JSON.stringify({classified:report.length,categories:Object.fromEntries([...new Set(report.map(x=>x.category))].map(c=>[c,report.filter(x=>x.category===c).length])),issues},null,2));
