import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

const [sourcePath, outputPath = 'assets/content/clinical.json', reportPath = 'docs/clinica_importacion.md'] = process.argv.slice(2);
if (!sourcePath) {
  throw new Error('Uso: node tool/import_clinical_bank.mjs <recopilación.md> [clinical.json] [informe.md]');
}

const source = fs.readFileSync(sourcePath, 'utf8').replace(/^\uFEFF/, '');
const lines = source.split(/\r?\n/);
const rawEntries = [];
let current = null;
let bank = '';
let theme = '';
const themeNames = new Map([
  ['asma', 'Asma'],
  ['epoc', 'EPOC'],
  ['diagnostico_funcional', 'Diagnóstico funcional'],
]);

function flush() {
  if (current) rawEntries.push(current);
  current = null;
}

for (const line of lines) {
  if (/^#{1,3}\s/.test(line)) flush();
  if (/^## DOCX\b/.test(line)) bank = 'docx';
  else if (/^## PDF\b/.test(line)) bank = 'pdf';
  const themeHeading = line.match(/^### (.+?)(?:\s+\(\d+\))?$/);
  if (themeHeading) {
    const name = themeHeading[1].trim();
    const normalizedHeading = name
      .normalize('NFKD')
      .replace(/[\u0300-\u036f]/g, '')
      .toLowerCase();
    theme = normalizedHeading.startsWith('asma')
      ? 'asma'
      : normalizedHeading.startsWith('epoc')
        ? 'epoc'
        : normalizedHeading.startsWith('diagnostico funcional')
          ? 'diagnostico_funcional'
          : normalizedHeading.replace(/[^a-z0-9]+/g, '_').replace(/^_|_$/g, '');
    if (!themeNames.has(theme)) themeNames.set(theme, name);
  }
  const questionHeading = line.match(/^#### (\d+)\. (.*)$/);
  if (questionHeading) {
    flush();
    current = {
      bank,
      theme,
      sequence: Number(questionHeading[1]),
      header: questionHeading[2].trim(),
      lines: [],
    };
  } else if (current) {
    current.lines.push(line);
  }
}
flush();

const normalize = value => value
  .normalize('NFKD')
  .replace(/[\u0300-\u036f]/g, '')
  .toLowerCase()
  .replace(/[^a-z0-9]+/g, ' ')
  .trim()
  .replace(/\s+/g, ' ');
const cleanText = value => value
  .replace(/\b(?:Correcta|Incorrecta|Sin contestar)\b/gi, ' ')
  .replace(/\bsobre\s+1,00\b/gi, ' ')
  .replace(/https?:\/\/\S+/gi, ' ')
  .replace(/\s+/g, ' ')
  .trim();
const slug = value => normalize(value).replace(/ /g, '_').slice(0, 64);
const formatBankName = id => id === 'docx'
  ? 'Libro de banco de preguntas MEDICINA INTERNA.docx'
  : 'GUEVARA 100% REAL FULL NO FAKE.pdf';
const userAnswerOverrides = [
  { theme: 'asma', section: 'X) MIX DE PREGUNTAS DE MEDICINA INTERNA', exam: 'Prueba 6', questionNumber: 47, letter: 'c' },
  { theme: 'epoc', section: 'X) MIX DE PREGUNTAS DE MEDICINA INTERNA', exam: 'Prueba 3', questionNumber: 22, letter: 'a' },
  { theme: 'epoc', section: 'X) MIX DE PREGUNTAS DE MEDICINA INTERNA', exam: 'Prueba 5', questionNumber: 51, letter: 'a' },
  { theme: 'diagnostico_funcional', section: 'X) MIX DE PREGUNTAS DE MEDICINA INTERNA', exam: 'Prueba 2', questionNumber: 28, letter: 'c' },
  { theme: 'diagnostico_funcional', section: 'X) MIX DE PREGUNTAS DE MEDICINA INTERNA', exam: 'Prueba 3', questionNumber: 52, letter: 'b' },
];
const userQuestionOverrides = [
  {
    bank: 'pdf', theme: 'epoc', section: 'Revisión del intento',
    exam: 'Cuestionario Respiratorio 4.5', questionNumber: 10, letter: 'e',
    prompt: 'El EPOC se diagnostica mediante:',
    options: {
      a: 'La clínica sola',
      b: 'La radiografía de tórax',
      c: 'La tomografía axial computada de tórax',
      d: 'La broncoscopía',
      e: 'La clínica más la espirometría',
    },
    explanation: 'El diagnóstico de EPOC (enfermedad pulmonar obstructiva crónica) se realiza con la clínica (disnea de esfuerzo al menos) más la espirometría (que muestra un patrón obstructivo: VEF1/CVF menor a 70%, que no mejora con broncodilatador; si mejorara, sería asma). Además, la espirometría indica el grado de severidad con el VEF1. La radiografía sí se pide, pero para descartar cáncer, ya que si fumó lo suficiente como para tener EPOC, también puede tener cáncer. La respuesta correcta es: La clínica más la espirometría.',
  },
  {
    bank: 'pdf', theme: 'epoc', section: 'Revisión del intento',
    exam: 'Cuestionario Respiratorio 4.4', questionNumber: 11, letter: 'd',
    prompt: 'Un paciente de 61 años, con antecedente de EPOC, en tratamiento con corticoides y broncodilatadores inhalados presenta aumento de su disnea basal, asociado a fiebre y expectoración abundante. Al examen se aprecia orientado, taquipneico, con FR: 27x\', FC: 91x\', PA: 140/100 mmHg, SatO2: 80% a FiO2 ambiental. Se ausculta disminución del murmullo pulmonar, sibilancias intensas y estertores bilaterales. La conducta más adecuada es:',
    options: {
      a: 'Administrar salbutamol y corticoides inhalados, oxígeno a bajas dosis e iniciar antibióticos de amplio espectro',
      b: 'Realizar nebulización con salbutamol, administrando oxígeno a bajas dosis, sin necesidad de corticoides ni de antibióticos',
      c: 'Administrar oxígeno en alta concentración, realizar nebulización con corticoides e iniciar antibióticos orales',
      d: 'Administrar oxígeno al 24%, realizar nebulización con salbutamol, administrar corticoides sistémicos e iniciar antibióticos de amplio espectro endovenosos',
      e: 'Administrar oxígeno a 2 litros por minuto, realizar nebulización con corticoides y broncodilatadores de corta acción e iniciar antibióticos endovenosos',
    },
    explanation: 'Tiene un EPOC descompensado, que se trata con 4 pilares: 1. O2 en baja concentración (24%), 2. BD de corta acción nebulizados (salbutamol, a veces mezclado con ipatropio), 3. Corticoides sistémicos (preferentemente vía oral y si no tolera, pues IM o EV) y 4. Antibióticos EV (ceftriaxona por lo general, ya que la primera causa de descompensación del EPOC son las infecciones bacterianas). Además, es necesario pedir gases arteriales, para definir si requiere de ventilación mecánica. La D es la única que calza con este tratamiento. La respuesta correcta es: Administrar oxígeno al 24%, realizar nebulización con salbutamol, administrar corticoides sistémicos e iniciar antibióticos de amplio espectro endovenosos.',
  },
  {
    bank: 'pdf', theme: 'epoc', section: 'Revisión del intento',
    exam: 'Cuestionario Respiratorio 4.3', questionNumber: 9, letter: 'c',
    prompt: 'Un paciente EPOC crónico, en tratamiento con broncodilatadores, consulta por la opción de uso de oxígeno domiciliario. Lo más correcto es indicarle que:',
    options: {
      a: 'Está indicado en todos los pacientes con EPOC',
      b: 'Está indicado solo en aquellos pacientes que continúan fumando',
      c: 'Está indicado solo en pacientes con insuficiencia respiratoria crónica grave, o con comorbilidades específicas',
      d: 'Está indicado solo en pacientes con síntomas a pesar del uso de corticoides y broncodilatadores',
      e: 'Está indicado solo en pacientes con disnea de reposo',
    },
    explanation: 'El oxígeno domiciliario está indicado para aumentar la sobrevida en los pacientes con EPOC estable y presión arterial de oxígeno (PaO2) menor a 55 mmHg o menor a 60 mmHg, pero con 1. Poliglobulia, 2. Hipertensión pulmonar o 3. Corazón pulmonar. En los demás pacientes, se debe suspender el cigarrillo (aumenta la sobrevida) y se indican broncodilatadores de larga acción c/12h y corta acción SOS para los síntomas. La respuesta correcta es: Está indicado solo en pacientes con insuficiencia respiratoria crónica grave, o con comorbilidades específicas',
  },
  {
    bank: 'docx', theme: 'diagnostico_funcional', section: 'X) MIX DE PREGUNTAS DE MEDICINA INTERNA',
    exam: 'Prueba 2', questionNumber: 28, letter: 'c',
    prompt: 'Paciente de 18 años consulta por episodios recurrentes de tos, expectoración y en ocasiones respiración sibilante. Actualmente asintomático y con examen físico normal. Flujo espiratorio máximo (PEF) normal. ¿Cuál es la conducta más adecuada?',
    options: {
      a: 'Indicar broncodilatador por vía inhalatoria',
      b: 'Pedir radiografía de tórax',
      c: 'Pedir prueba de provocación bronquial con metacolina',
      d: 'Solicitar espirometría basal y con broncodilatador',
      e: 'Solicitar test cutáneo',
    },
    explanation: '',
  },
  {
    bank: 'docx', theme: 'epoc', section: 'X) MIX DE PREGUNTAS DE MEDICINA INTERNA',
    exam: 'Prueba 3', questionNumber: 22, letter: 'a',
    prompt: 'Paciente de 75 años, fumador importante, con enfermedad pulmonar obstructiva crónica, secundaria a tabaquismo. Continúa fumando 5 cigarrillos diarios y presenta disnea al caminar 1 cuadra. Se solicitan gases en sangre arterial, que muestran Bic: 25mEq/, pH: 7,40, pO2: 63mmHg, pCO2: 37mmHg. El tratamiento más adecuado, de entre los siguientes, es:',
    options: {
      a: 'Dejar de fumar, vacunar contra la influenza y asociar broncodilatadores inhalados, y corticoides inhalados',
      b: 'Dejar de fumar, vacunar contra la influenza, asociando broncodilatadores inhalados, corticoides orales y oxígeno domiciliario',
      c: 'Dejar de fumar y asociar broncodilatadores inhalados, corticoides inhalados y oxígeno domiciliario',
      d: 'Dejar de fumar, asociar corticoides orales, teofilina, broncodilatadores y vacunar contra la gripe',
      e: 'Dejar de fumar, vacunar contra la gripe y asociar broncodilatadores inhalados, corticoides inhalados, teofilina y oxigenoterapia domiciliaria',
    },
    explanation: '',
  },
  {
    bank: 'pdf', theme: 'epoc', section: 'Revisión del intento',
    exam: 'Cuestionario Respiratorio 4.5', questionNumber: 15, letter: 'd',
    prompt: 'En un paciente con EPOC estable, ¿qué criterio es el más adecuado para determinar la severidad?',
    options: {
      a: 'Respuesta a corticoides inhalados',
      b: 'Respuesta a broncodilatadores',
      c: 'Relación VEF1/CVF',
      d: 'VEF1',
      e: 'Gases en sangre arterial',
    },
    explanation: 'El VEF1, como porcentaje del valor teórico, clasifica al EPOC de acuerdo a la severidad: Leve: mayor o igual a 80%; moderado: menor a 80%; severo: menor a 50%; muy severo: menor a 30%. La relación VEF1/CVF sirve para el diagnóstico (patrón obstructivo: si es menor a 70%). Los gases arteriales determinan el uso de O2 domiciliario. La respuesta correcta es: VEF1',
  },
  {
    bank: 'pdf', theme: 'asma', section: 'Revisión del intento',
    exam: 'Cuestionario Respiratorio 4.1', questionNumber: 8, letter: 'b',
    prompt: 'Un paciente asmático consulta por disnea de reposo, que no ha cedido a pesar del uso frecuente de salbutamol. Al examen físico está taquipneico a 28 rpm, con aumento del diámetro anteroposterior. Presenta sibilancias espiratorias intensas, bilaterales y uso de musculatura accesoria. Su saturación arterial es de 88% a FiO2 ambiental. La conducta más adecuada es:',
    options: {
      a: 'Administrar oxígeno al 24%, nebulizar con salbutamol y administrar corticoides y antibióticos por vía endovenosa',
      b: 'Administrar oxígeno hasta normalizar la saturación arterial, nebulizar con salbutamol y administrar corticoides por vía endovenosa',
      c: 'Administrar oxígeno al 100% y conectar a ventilación mecánica no invasiva',
      d: 'Administrar oxígeno a 2 L/min, administrar adrenalina racémica y corticoides en nebulización',
      e: 'Administrar oxígeno hasta normalizar la saturación arterial, nebulizar con salbutamol, administrar corticoides orales e iniciar ceftriaxona endovenosa',
    },
    explanation: 'Es una crisis asmática, que se trata con 3 pilares: 1. O2 para saturar sobre 93%, 2. Salbutamol en nebulizaciones y 3. Corticoides sistémicos (vía oral si es posible). La A sería correcta para el tratamiento del EPOC descompensado (se trata con oxígeno en bajas concentraciones, salbutamol, corticoides y antibióticos). La respuesta correcta es: Administrar oxígeno hasta normalizar la saturación arterial, nebulizar con salbutamol y administrar corticoides por vía endovenosa',
  },
  {
    bank: 'pdf', theme: 'epoc', section: 'Revisión del intento',
    exam: 'Cuestionario Respiratorio 4.2', questionNumber: 12, letter: 'b',
    prompt: '¿Cuál de las siguientes medidas incide más en el pronóstico de un paciente diagnosticado de EPOC?',
    options: {
      a: 'Realizar actividad física',
      b: 'Abandonar el hábito tabáquico',
      c: 'Usar corticoides inhalados',
      d: 'Usar broncodilatadores de corta acción',
      e: 'Usar broncodilatadores de larga acción',
    },
    explanation: 'Las únicas medidas que aumentan la sobrevida en el EPOC son: 1. Dejar de fumar y 2. Indicar O2 domiciliario, si es que cursa con ciertos criterios. El ejercicio físico podría mejorar la sobrevida, pero aún no hay certeza y su eficacia es menor, en comparación a dejar de fumar. Las demás opciones (inhaladores de todo tipo) solo sirven para los síntomas. La respuesta correcta es: Abandonar el hábito tabáquico',
  },
  {
    bank: 'pdf', theme: 'epoc', section: 'Revisión del intento',
    exam: 'Cuestionario Respiratorio 4.4', questionNumber: 5, letter: 'd',
    prompt: 'Un paciente de 70 años, diagnosticado de EPOC severo, en tratamiento con broncodilatadores de larga y corta acción, acude al servicio de urgencia, por gran deterioro de la función respiratoria. Al examen está muy taquipneico, con cianosis y sibilancias que se escuchan, sin necesidad del fonendoscopio. Se solicitan gases arteriales, que muestran una PaO2 de 45, PCO2 de 66 y pH de 7,28. La conducta más adecuada es:',
    options: {
      a: 'Administrar corticoides y antibióticos, iniciar oxígeno por naricera a 2 litros/min y nebulizar con salbutamol',
      b: 'Administrar corticoides y antibióticos, iniciar oxígeno por mascarilla al 50% y realizar nebulizaciones con salbutamol',
      c: 'Administrar corticoides y antibióticos, iniciar oxígeno al 100% y realizar nebulizaciones con salbutamol e ipatropio',
      d: 'Administrar corticoides y antibióticos y conectar a ventilación asistida (con BiPAP)',
      e: 'Administrar corticoides y antibióticos y nebulizar con salbutamol e ipatropio',
    },
    explanation: 'Es un EPOC descompensado, asociado a hipercarbia severa (mayor a 60 mmHg), por lo que debe ser conectado al ventilador mecánico no invasivo (VMNI con BiPAP). Si tuviese desorientación o compromiso de conciencia (encefalopatía hipercárbica), debería conectar ventilación mecánica invasiva (VMI con tubo orotraqueal). Si no tuviese la hipercarbia severa se trataría básicamente con oxígeno en dosis bajas (24%), salbutamol nebulizado, corticoides sistémicos (vía oral si es posible; o parenteral) y antibióticos. La respuesta correcta es: Administrar corticoides y antibióticos y conectar a ventilación asistida (con BiPAP)',
  },
  {
    bank: 'pdf', theme: 'epoc', section: 'Revisión del intento',
    exam: 'Capítulo 1 - Prueba Final 2', questionNumber: 4, letter: 'b',
    prompt: 'Un paciente EPOC, presenta marcado aumento de la disnea de 24 horas de evolución, que en las últimas horas se volvió intensa incluso en el reposo. Al examen físico presenta cianosis y taquipnea importante. Se solicitan gases arteriales que muestran PaO2: 55 mmHg, PaCO2: 50 mmHg y pH: 7,32. La conducta más adecuada es:',
    options: {
      a: 'Iniciar oxígeno al 100% y realizar nebulización con salbutamol',
      b: 'Administrar oxígeno al 24%, administrar corticoides endovenosos, realizar nebulizaciones con salbutamol e iniciar tratamiento antibiótico',
      c: 'Conectar a ventilación mecánica no invasiva',
      d: 'Realizar nebulizaciones con broncodilatadores de larga acción y administrar corticoides endovenosos',
      e: 'Enviar a domicilio con oxígeno domiciliario',
    },
  },
  {
    bank: 'pdf', theme: 'epoc', section: 'Revisión del intento',
    exam: 'Capítulo 1 - Prueba Final 2', questionNumber: 37, letter: 'c',
    prompt: 'Un paciente EPOC crónico, en tratamiento con broncodilatadores, consulta por la opción de uso de oxígeno domiciliario. Lo más correcto es indicarle que:',
    options: {
      a: 'Está indicado en todos los pacientes con EPOC',
      b: 'Está indicado solo en aquellos pacientes que continúan fumando',
      c: 'Está indicado solo en pacientes con insuficiencia respiratoria crónica grave, o con comorbilidades específicas',
      d: 'Está indicado solo en pacientes con síntomas a pesar del uso de corticoides y broncodilatadores',
      e: 'Está indicado solo en pacientes con disnea de reposo',
    },
    explanation: 'El oxígeno domiciliario está indicado para aumentar la sobrevida en los pacientes con EPOC estable y presión arterial de oxígeno (PaO2) menor a 55 mmHg o menor a 60 mmHg, pero con 1. Poliglobulia, 2. Hipertensión pulmonar o 3. Corazón pulmonar. En los demás pacientes, se debe suspender el cigarrillo (aumenta la sobrevida) y se indican broncodilatadores de larga acción c/12h y corta acción SOS para los síntomas. La respuesta correcta es: Está indicado solo en pacientes con insuficiencia respiratoria crónica grave, o con comorbilidades específicas',
  },
  {
    bank: 'pdf', theme: 'asma', section: 'Revisión del intento',
    exam: 'Capítulo 1 - Prueba Final 3', questionNumber: 52, letter: 'a',
    prompt: 'Un paciente de 12 años, diagnosticado de asma, en tratamiento con fluticasona y salmeterol inhalados, cada 12 horas y con salbutamol SOS, presenta un cuadro de rinorrea y tos, que se siguió de dificultad respiratoria, por lo que consulta en el servicio de urgencia. Al examen físico está taquipneico a 33 rpm, se auscultan abundantes e intensas sibilancias bilaterales, tanto inspiratorias, como espiratorias y presenta saturación arterial de oxígeno de 85%. ¿Cuál es la conducta más adecuada?',
    options: {
      a: 'Dar oxígeno, administrar salbutamol en nebulizaciones y corticoides endovenosos',
      b: 'Dar oxígeno, administrar salbutamol en nebulizaciones y antibióticos endovenosos',
      c: 'Dar oxígeno, administrar salbutamol en nebulizaciones, antibióticos endovenosos y corticoides endovenosos',
      d: 'Dar oxígeno y administrar salbutamol en nebulizaciones',
      e: 'Solicitar gases arteriales y conectar a ventilación mecánica no invasiva',
    },
  },
  {
    bank: 'pdf',
    theme: 'epoc',
    section: 'Revisión del intento',
    exam: 'Capítulo 1 - Prueba Final 1',
    questionNumber: 17,
    letter: 'b',
    prompt: 'Un paciente de 68 años, diagnosticado de EPOC tabáquico, en tratamiento con salbutamol SOS, con hábito tabáquico suspendido hace 2 años, presenta aumento de la disnea y la expectoración habitual, presentando dificultad respiratoria en el reposo. Al examen físico está taquipneico, cianótico, con uso de musculatura accesoria y con MP disminuido, con sibilancias bilaterales. Sat 85% a FiO2 ambiental y en sus gases se demuestra PaCO2: 66 mmHg. La conducta más adecuada es:',
    options: {
      a: 'Administrar oxígeno para saturar mayor o igual a 92%, realizar nebulizaciones con salbutamol y administrar corticoides sistémicos',
      b: 'Conectar a Bi PAP de inmediato',
      c: 'Enviar a domicilio con corticoides inhalados cada 12 horas más salbutamol inhalado SOS',
      d: 'Administrar oxígeno al 100% y realizar nebulización con salbutamol y corticoides',
      e: 'Administrar oxígeno a 2 litros por minuto, realizar nebulizaciones con salbutamol, administrar corticoides endovenosos e iniciar antibióticos',
    },
    explanation: 'Dado que la PaCO2 es mayor a 60 mmHg, se debe conectar a ventilación mecánica. Además, por estar consciente, se prefiere la ventilación no invasiva, es decir, el BiPAP. La respuesta correcta es: Conectar a Bi PAP de inmediato',
  },
  {
    bank: 'pdf',
    theme: 'asma',
    section: 'Revisión del intento',
    exam: 'Capítulo 1 - Prueba Final 1',
    questionNumber: 42,
    letter: 'b',
    prompt: '¿Cuál de las siguientes espirometrías es más compatible con el diagnóstico de asma?',
    options: {
      a: 'Basal: VEF1: 90% del teórico, CVF: 95% del teórico, VEF1/CVF: 80%. Post broncodilatador: VEF1: 100% del teórico, CVF: 105% del teórico, VEF1/CVF: 81%',
      b: 'Basal: VEF1: 60% del teórico, CVF: 101% del teórico, VEF1/CVF: 50%. Post broncodilatador: VEF1: 90% del teórico, CVF: 104% del teórico, VEF1/CVF: 80%',
      c: 'Basal: VEF1: 40% del teórico, CVF: 45% del teórico, VEF1/CVF: 75%. Post broncodilatador: VEF1: 90% del teórico, CVF: 95% del teórico, VEF1/CVF: 85%',
      d: 'Basal: VEF1: 95% del teórico, CVF: 65% del teórico, VEF1/CVF: 56%. Post broncodilatador: VEF1: 93% del teórico, CVF: 68% del teórico, VEF1/CVF: 59%',
      e: 'Basal: VEF1: 50% del teórico, CVF: 50% del teórico, VEF1/CVF: 77%. Post broncodilatador: VEF1: 51% del teórico, CVF: 54% del teórico, VEF1/CVF: 76%',
    },
    explanation: 'El asma es un patrón obstructivo que mejora con broncodilatador (opción B). La A es normal, aunque por mejorar levemente con el broncodilatador, sí podría ser un asma. La C es un patrón restrictivo que mejora con broncodilatador, lo que no existe. La D es un patrón obstructivo que no mejora, es decir, un EPOC. La E es un patrón restrictivo que no mejora.',
  },
];
const userExclusions = [
  {
    bank: 'pdf', theme: 'epoc', section: 'Revisión del intento',
    exam: 'Cuestionario 2.1', questionNumber: 3,
    reason: 'Excluida por solicitud de la usuaria.',
  },
];

function referenceFor(entry) {
  const number = entry.header.match(/pregunta\s+(\d+)/i);
  let section;
  let exam;
  if (entry.bank === 'docx') {
    const parts = entry.header.split(' · ');
    section = parts[0]?.trim() ?? 'Sección no identificada';
    exam = parts.find(part => /^Prueba\b/i.test(part))?.trim() ?? 'Prueba no identificada';
  } else {
    const title = entry.header.split(/\s+·\s+pregunta\s+/i)[0].trim();
    const review = title.match(/^(.*?):\s*Revisión del intento$/i);
    section = review ? 'Revisión del intento' : 'Prueba final';
    exam = review ? review[1].trim() : title;
  }
  const page = entry.header.match(/página PDF\s+(\d+)/i);
  return {
    bank: formatBankName(entry.bank),
    section,
    exam,
    questionNumber: number ? Number(number[1]) : null,
    page: page ? Number(page[1]) : null,
  };
}

function parseEntry(entry) {
  const preflightReference = referenceFor(entry);
  const userExclusion = userExclusions.find(item =>
    entry.bank === item.bank && entry.theme === item.theme &&
    preflightReference.section === item.section && preflightReference.exam === item.exam &&
    preflightReference.questionNumber === item.questionNumber,
  );
  if (userExclusion) {
    return { excluded: true, entry, reason: userExclusion.reason, reference: preflightReference };
  }
  const excluded = entry.header.match(/\[EXCLUIR:\s*([^\]]+)\]/i);
  if (excluded) {
    return { excluded: true, entry, reason: excluded[1].trim(), reference: referenceFor(entry) };
  }

  const answerLineIndex = entry.lines.findIndex(line =>
    /^\*\*Respuesta correcta\s+[a-e]\s*\*\*$/i.test(line.trim()) ||
    /^\*\*Respuesta indicada por el documento:\*\*\s*.+$/i.test(line.trim()) ||
    /^\*\*Respuesta indicada por el documento:\s*.*\*\*$/i.test(line.trim()),
  );
  const contentLines = (answerLineIndex < 0 ? entry.lines : entry.lines.slice(0, answerLineIndex));
  const firstOptionLine = contentLines.findIndex(line => /^\s*[a-e][.)]\s*/i.test(line));
  const promptLines = firstOptionLine < 0 ? [...contentLines] : contentLines.slice(0, firstOptionLine);
  const inlineOptionPattern = /\s+[a-e][.)]\s+/i;
  const cleanedPromptLines = promptLines.map((line, index) => {
    const inline = line.match(inlineOptionPattern);
    return inline ? line.slice(0, inline.index) : line;
  });
  let prompt = cleanText(cleanedPromptLines.join(' '));

  const optionsByLetter = new Map();
  let activeLetter = null;
  let sawGapAfterOptions = false;
  for (const line of contentLines) {
    if (!line.trim()) {
      if (activeLetter != null) sawGapAfterOptions = true;
      continue;
    }
    const option = line.match(/^\s*([a-e])[.)]\s*(.*?)\s*$/i);
    if (option) {
      const letter = option[1].toLowerCase();
      let text = option[2]
        .replace(/\s+[!"✔✓]+\s*$/u, '')
        .replace(/[!"✔✓]+\s*$/u, '')
        .trim();
      const old = optionsByLetter.get(letter);
      if (!old || text.length > old.length) optionsByLetter.set(letter, text);
      activeLetter = letter;
      sawGapAfterOptions = false;
      continue;
    }
    if (activeLetter != null && !sawGapAfterOptions &&
        !/^\*\*(?:Respuesta|Alternativas)/i.test(line.trim()) &&
        !/^\*/.test(line.trim())) {
      const old = optionsByLetter.get(activeLetter);
      optionsByLetter.set(activeLetter, cleanText(`${old} ${line.trim()}`));
    } else {
      activeLetter = null;
    }
  }
  let options = ['a', 'b', 'c', 'd', 'e']
    .filter(letter => optionsByLetter.has(letter))
    .map(letter => cleanText(optionsByLetter.get(letter)));

  const answerLine = answerLineIndex < 0 ? null : entry.lines[answerLineIndex].trim();
  let answerText = null;
  let answerLetter = null;
  if (answerLine) {
    const letterKey = answerLine.match(/^\*\*Respuesta correcta\s+([a-e])\s*\*\*$/i);
    if (letterKey) answerLetter = letterKey[1].toLowerCase();
    else {
      const textKey = answerLine.match(/^\*\*Respuesta indicada por el documento:\*\*\s*(.*?)\s*$/i) ??
        answerLine.match(/^\*\*Respuesta indicada por el documento:\s*(.*?)\*\*$/i);
      if (textKey) answerText = cleanText(textKey[1]);
    }
  }

  let placeholder = contentLines.some(line => /alternativas no recuperadas íntegramente/i.test(line));
  let missingLetters = ['a', 'b', 'c', 'd', 'e'].filter(letter => !optionsByLetter.has(letter));
  let incompleteOptions = placeholder || missingLetters.length > 0 || options.some(option =>
    /(?:\bcon|\by|\bmás|\bde|\bpor|\bal|\ben|\badministrar|\brealizar|\biniciar|\bnebulizar|\bconectar|\bque)$/i.test(option),
  );

  let resolvedAnswer = answerLetter
    ? cleanText(optionsByLetter.get(answerLetter) ?? '') || null
    : null;
  let answerProblem = null;
  if (answerLetter && resolvedAnswer == null) {
    answerProblem = `La pauta señala la alternativa ${answerLetter.toUpperCase()}, pero esa alternativa no aparece en la extracción.`;
  } else if (answerText) {
    const answerNorm = normalize(answerText);
    const exact = options.filter(option => normalize(option) === answerNorm);
    if (exact.length === 1) resolvedAnswer = exact[0];
    else {
      const prefixMatches = options.filter(option => {
        const optionNorm = normalize(option);
        return answerNorm.length >= 12 &&
          (optionNorm.startsWith(answerNorm) || answerNorm.startsWith(optionNorm));
      });
      if (prefixMatches.length === 1) resolvedAnswer = prefixMatches[0];
      else if (prefixMatches.length > 1) answerProblem = 'La respuesta transcrita coincide solo con el inicio de más de una alternativa.';
      else answerProblem = 'La respuesta transcrita no coincide con ninguna alternativa de forma inequívoca.';
    }
  }

  const reference = referenceFor(entry);
  let answerSource = answerLine ? 'recopilación' : null;
  const answerOverride = userAnswerOverrides.find(item =>
    entry.bank === 'docx' &&
    item.theme === entry.theme &&
    item.section === reference.section &&
    item.exam === reference.exam &&
    item.questionNumber === reference.questionNumber,
  );
  const userQuestionOverride = userQuestionOverrides.find(item =>
    entry.bank === item.bank &&
    item.theme === entry.theme &&
    item.section === reference.section &&
    item.exam === reference.exam &&
    item.questionNumber === reference.questionNumber,
  );
  if (answerOverride) {
    const overrideOption = optionsByLetter.get(answerOverride.letter);
    if (overrideOption) {
      resolvedAnswer = cleanText(overrideOption);
      answerLetter = answerOverride.letter;
      answerText = null;
      answerProblem = null;
      answerSource = 'corrección directa de la usuaria';
    } else {
      answerProblem = `La usuaria indicó la alternativa ${answerOverride.letter.toUpperCase()}, pero esa alternativa no aparece en la extracción.`;
    }
  }
  let explanation = '';
  if (userQuestionOverride) {
    prompt = userQuestionOverride.prompt;
    optionsByLetter.clear();
    for (const letter of ['a', 'b', 'c', 'd', 'e']) {
      optionsByLetter.set(letter, userQuestionOverride.options[letter]);
    }
    options = ['a', 'b', 'c', 'd', 'e'].map(letter => userQuestionOverride.options[letter]);
    missingLetters = [];
    placeholder = false;
    incompleteOptions = false;
    answerLetter = userQuestionOverride.letter;
    answerText = null;
    resolvedAnswer = userQuestionOverride.options[userQuestionOverride.letter];
    answerProblem = null;
    answerSource = 'corrección directa de la usuaria (captura)';
    explanation = userQuestionOverride.explanation;
  }
  const refParts = [
    reference.section,
    reference.exam,
    reference.questionNumber == null ? null : `pregunta ${reference.questionNumber}`,
    reference.page == null ? null : `p. ${reference.page}`,
  ].filter(Boolean);
  const explicitExcluded = /\[EXCLUIR:/i.test(entry.header);
  const id = entry.theme === 'epoc' && reference.questionNumber === 13 &&
      entry.bank === 'docx' && /RESPIRATORIO PRUEBAS/i.test(reference.section)
    ? 'clinical_resp_epoc_pilot_001'
    : `clinic_resp_${entry.theme}_${slug(`${reference.section}_${reference.exam}`).slice(0, 30)}_q${reference.questionNumber ?? entry.sequence}_${crypto.createHash('sha1').update(`${reference.bank}|${reference.section}|${reference.exam}|${reference.questionNumber ?? entry.sequence}`).digest('hex').slice(0, 6)}`;

  return {
    entry,
    excluded: explicitExcluded,
    prompt,
    options,
    optionsByLetter,
    answerText,
    answerLetter,
    answer: resolvedAnswer,
    answerSource,
    answerOverride: answerOverride ?? null,
    userQuestionOverride: userQuestionOverride ?? null,
    explanation,
    answerProblem,
    incompleteOptions,
    placeholder,
    missingLetters,
    reference,
    id,
    referenceLabel: refParts.join(' · '),
  };
}

const parsed = rawEntries.map(parseEntry);
const excluded = parsed.filter(question => question.excluded);
const candidates = parsed.filter(question => !question.excluded);
const grouped = new Map();
for (const question of candidates) {
  const optionsKey = question.options.map(normalize).sort().join('|');
  const key = `${normalize(question.prompt)}::${optionsKey}`;
  const group = grouped.get(key) ?? [];
  group.push(question);
  grouped.set(key, group);
}

const templates = [];
const duplicateGroups = [];
const pendingRecords = [];
for (const copies of grouped.values()) {
  const canonical = copies[0];
  const contentSource = copies.find(copy => copy.userQuestionOverride) ?? canonical;
  const answers = [...new Set(copies.map(copy => copy.answer).filter(Boolean).map(normalize))];
  const answerConflict = answers.length > 1;
  const answer = answerConflict ? null : copies.find(copy => copy.answer)?.answer ?? null;
  const issues = new Set();
  if (!canonical.prompt) issues.add('El enunciado no se pudo recuperar.');
  if (canonical.incompleteOptions) {
    issues.add(canonical.placeholder
      ? 'La recopilación marca las alternativas como incompletas.'
      : `Alternativas incompletas: ${canonical.missingLetters.length ? `faltan ${canonical.missingLetters.map(letter => letter.toUpperCase()).join(', ')}` : 'hay texto cortado en una opción'}.`);
  }
  if (answerConflict) issues.add('Las copias consolidadas indican respuestas correctas distintas.');
  if (!answer && !answerConflict) {
    const specific = copies.map(copy => copy.answerProblem).find(Boolean);
    issues.add(specific ?? 'La recopilación no contiene una respuesta correcta identificable.');
  }
  if (answer && !canonical.options.some(option => normalize(option) === normalize(answer))) {
    issues.add('La respuesta indicada no está entre las alternativas de esta ficha.');
  }

  const status = issues.size === 0 ? 'personal_use' : 'pending';
  const refs = copies.map(copy => copy.reference);
  const sources = [...new Set(copies.map(copy => `${copy.reference.bank} · ${copy.referenceLabel}`))];
  const sourceMetadata = {
    clinicalTheme: canonical.entry.theme,
    bank: canonical.reference.bank,
    section: canonical.reference.section,
    exam: canonical.reference.exam,
    questionNumber: canonical.reference.questionNumber,
    page: canonical.reference.page,
    internalId: canonical.id,
    allReferences: refs,
    answerKeySources: [...new Set(copies.map(copy => copy.answerSource).filter(Boolean))],
    extractionCorrections: [],
  };
  if (canonical.entry.bank === 'pdf') sourceMetadata.extractionCorrections.push('Se limpiaron marcas de revisión que no forman parte del enunciado ni de las alternativas.');
  if (copies.some(copy => copy.userQuestionOverride)) {
    sourceMetadata.extractionCorrections.push('Se completaron el enunciado y las cinco alternativas desde una captura aportada por la usuaria.');
  }
  const template = {
    id: canonical.id,
    moduleId: 'clinical',
    kind: 'clinical_single',
    status,
    pendingReason: status === 'pending' ? [...issues].join(' ') : null,
    version: 'clinical-respiratory-v1',
    topic: 'respiratorio',
    clinicalPath: ['Clínica', 'Medicina Interna', 'Respiratorio', canonical.entry.theme === 'diagnostico_funcional' ? 'Diagnóstico funcional' : canonical.entry.theme === 'epoc' ? 'EPOC' : 'Asma'],
    clinicalTheme: canonical.entry.theme,
    conceptId: canonical.id,
    skillId: 'clinical_question',
    title: 'Pregunta de banco',
    prompt: contentSource.prompt,
    options: contentSource.options,
    ...(answer ? { answer, correctAnswers: [answer] } : { answer: '', correctAnswers: [] }),
    level: 1,
    explanation: contentSource.explanation,
    sources,
    sourceMetadata,
    variantFingerprint: canonical.id,
  };
  templates.push(template);
  if (copies.length > 1) duplicateGroups.push(copies);
  if (status === 'pending') pendingRecords.push({ template, copies, issues: [...issues] });
}

// Keep catalogue order aligned with the source and retain the original pilot ID.
const data = {
  version: 'clinical-respiratory-v1',
  hierarchy: ['Clínica', 'Medicina Interna', 'Respiratorio'],
  themes: [...themeNames].map(([id, name]) => ({ id, name })),
  templates,
};
const validationErrors = templates.filter(template =>
  template.status === 'personal_use' &&
  (template.options.length !== 5 ||
    template.correctAnswers.length !== 1 ||
    !template.options.includes(template.answer) ||
    !template.prompt.trim()),
);
if (validationErrors.length) {
  throw new Error(`Preguntas habilitadas inválidas: ${validationErrors.map(item => item.id).join(', ')}`);
}
fs.writeFileSync(outputPath, `${JSON.stringify(data, null, 2)}\n`, 'utf8');

const themes = ['asma', 'epoc', 'diagnostico_funcional'];
for (const template of templates) {
  if (!themes.includes(template.clinicalTheme)) themes.push(template.clinicalTheme);
}
const bankSummary = ['docx', 'pdf'].map(bankId => {
  const sourceQuestions = candidates.filter(question => question.entry.bank === bankId);
  const uniqueInBank = new Set(sourceQuestions.map(question => {
    const key = `${normalize(question.prompt)}::${question.options.map(normalize).sort().join('|')}`;
    return key;
  }));
  return { name: formatBankName(bankId), source: sourceQuestions.length, unique: uniqueInBank.size };
});
const countFor = (items, theme) => items.filter(item => item.clinicalTheme === theme);
const pendingWithoutAnswer = pendingRecords.filter(item => item.template.correctAnswers.length === 0);
const pendingWithIncompleteOptions = pendingRecords.filter(item => /incomplet|faltan|texto cortado/i.test(item.template.pendingReason));
const overlapPending = pendingRecords.filter(item =>
  item.template.correctAnswers.length === 0 &&
  /incomplet|faltan|texto cortado/i.test(item.template.pendingReason),
);
const ambiguousAnswers = pendingRecords.filter(item => /coincide solo|distintas|inequívoca/i.test(item.template.pendingReason));
const appliedUserOverrides = parsed.filter(
  question => (question.answerOverride || question.userQuestionOverride) && question.answer,
);
const report = [
  '# Informe de integración de Clínica: Asma, EPOC y diagnóstico funcional',
  '',
  `Recopilación: \`${path.resolve(sourcePath)}\``,
  `SHA-256: \`${crypto.createHash('sha256').update(source).digest('hex')}\`.`,
  '',
  '## Inventario del banco activo',
  '',
  '| Tema | Fichas únicas | Evaluables | Pendientes |',
  '|---|---:|---:|---:|',
  ...themes.map(theme => `| ${theme} | ${countFor(templates, theme).length} | ${countFor(templates.filter(item => item.status === 'personal_use'), theme).length} | ${countFor(templates.filter(item => item.status === 'pending'), theme).length} |`),
  `| **Total** | **${templates.length}** | **${templates.filter(item => item.status === 'personal_use').length}** | **${pendingRecords.length}** |`,
  '',
  `Entradas fuente detectadas: ${rawEntries.length}; ${excluded.length} se excluyeron (por clasificación o solicitud de la usuaria). Entre las ${pendingRecords.length} pendientes, ${pendingWithoutAnswer.length} carecen de clave inequívoca y ${pendingWithIncompleteOptions.length} presentan alternativas incompletas. ${overlapPending.length} aparecen en ambos grupos${ambiguousAnswers.length ? `; ${ambiguousAnswers.length} presenta además una clave ambigua` : ''}.`,
  '',
  'Los duplicados con el mismo enunciado y conjunto de alternativas se consolidaron en una ficha y conservan las referencias de cada copia. Una respuesta faltante en una copia se completa solo si otra copia idéntica trae una clave inequívoca.',
  '',
  '## Procedencias',
  '',
  ...bankSummary.map(item => `- ${item.name}: ${item.source} preguntas fuente; ${item.unique} fichas distintas dentro de ese banco.`),
  `- Grupos de copias idénticas consolidados: ${duplicateGroups.length}.`,
  `- Exclusiones (clasificación o solicitud de la usuaria): ${excluded.length}.`,
  '',
  '## Preguntas incompletas, sin clave o ambiguas',
  '',
  ...(pendingRecords.length
    ? pendingRecords.flatMap(({ template, copies, issues }, index) => {
        const primary = copies[0];
        const themeName = themeNames.get(template.clinicalTheme) ?? template.clinicalTheme;
        const keyDescriptions = copies.map(copy => {
          if (copy.answerLetter) return `alternativa ${copy.answerLetter.toUpperCase()} (${copy.answerSource ?? 'fuente'})`;
          if (copy.answerText) return `“${copy.answerText}” (${copy.answerSource ?? 'fuente'})`;
          return 'sin clave indicada';
        });
        return [
          `### ${index + 1}. ${themeName} — ${primary.reference.bank} · ${copies.map(copy => copy.referenceLabel).join(' / ')}`,
          '',
          `**Enunciado recuperado:** ${template.prompt || 'No se pudo recuperar el enunciado.'}`,
          '',
          '**Alternativas recuperadas:**',
          ...['a', 'b', 'c', 'd', 'e'].map(letter => {
            const text = primary.optionsByLetter.get(letter);
            return `- ${letter}) ${text ?? '[no aparece en la extracción]'}`;
          }),
          '',
          `**Clave registrada:** ${[...new Set(keyDescriptions)].join(' / ')}.`,
          `**Qué corregir:** ${issues.join(' ')}`,
          '',
        ];
      })
    : ['- Ninguna.']),
  '',
  'Estas preguntas permanecen en el catálogo para revisión, pero no pueden seleccionarse en sesiones evaluadas hasta completar o aclarar sus datos.',
  '',
  '## Exclusiones',
  '',
  ...(excluded.length ? excluded.map(item => `- ${item.entry.header} — ${item.reason ?? 'excluida por clasificación'}.`) : ['- Ninguna.']),
  '',
  '## Respuestas y correcciones aportadas por la usuaria',
  '',
  ...(appliedUserOverrides.length
    ? appliedUserOverrides.map(item => `- ${item.referenceLabel}: alternativa ${item.answerLetter.toUpperCase()} — ${item.answer}${item.userQuestionOverride ? ' Enunciado, cinco alternativas y explicación completados desde la captura; habilitada para evaluación.' : item.incompleteOptions ? ' Conservada como pendiente porque las alternativas siguen incompletas.' : ' Habilitada para evaluación.'}`)
    : ['- Ninguna.']),
  '',
  '## Notas de importación',
  '',
  '- Se preservó el orden de alternativas según la primera copia del banco; la equivalencia de duplicados se comparó sin depender del orden ni de la letra de la respuesta.',
  '- Para PDF se retiraron marcas visuales de revisión como “Correcta”, “Incorrecta”, “sobre 1,00” y signos de selección. Estas marcas no se interpretaron como clave.',
  '- La pregunta piloto de EPOC mantiene el identificador estable de la versión inicial para conservar el vínculo con sesiones e historial guardados.',
  '- Las respuestas comunicadas por la usuaria se identifican aparte de las claves transcritas en los bancos.',
  '- No se generaron alternativas, respuestas ni explicaciones clínicas nuevas.',
  '',
].join('\n');
fs.writeFileSync(reportPath, report, 'utf8');
console.log(JSON.stringify({ total: templates.length, evaluable: data.templates.filter(item => item.status === 'personal_use').length, pending: pendingRecords.length, duplicateGroups: duplicateGroups.length, excluded: excluded.length, byTheme: Object.fromEntries(themes.map(theme => [theme, { total: countFor(templates, theme).length, evaluable: countFor(templates.filter(item => item.status === 'personal_use'), theme).length, pending: countFor(templates.filter(item => item.status === 'pending'), theme).length }])) }, null, 2));
