class PracticeReflection {
  final String title;
  final List<String> paragraphs;
  final Map<String, String> sources;

  const PracticeReflection(this.title, this.paragraphs, this.sources);
}

const _pleuralGuideline = 'https://thorax.bmj.com/content/78/11/1143';

const practiceReflections = <String, List<PracticeReflection>>{
  'Ginecología y obstetricia': [
    PracticeReflection(
      'Hipertensión del embarazo · Preeclampsia, HELLP e hígado graso agudo',
      [
        'La hipertensión detectada **antes de las 20 semanas** orienta a hipertensión crónica. Desde las 20 semanas, una hipertensión de novo con proteinuria o daño de órgano en un cuadro compatible orienta a **preeclampsia**. La evaluación incluye confirmar la presión y buscar compromiso materno y fetal.',
        'En el tercer trimestre, dolor epigástrico e ictericia pueden aparecer en varios cuadros. **Hemólisis, transaminasas elevadas y plaquetas bajas** forman el patrón HELLP. Los esquistocitos apoyan hemólisis microangiopática. En el **hígado graso agudo del embarazo**, la hipoglicemia y la coagulopatía favorecen disfunción hepática aguda. Hay superposición y ambos cuadros requieren evaluación urgente.',
      ],
      {
        'EASL · Enfermedades hepáticas del embarazo':
            'https://doi.org/10.1016/j.jhep.2023.03.006',
      },
    ),
    PracticeReflection(
      'Trabajo de parto · Rotura de membranas a las 36 semanas',
      [
        'Una pérdida de líquido con pruebas que apoyan **rotura de membranas antes del trabajo de parto** a las 36 semanas corresponde a una rotura pretérmino tardía. Primero evalúa infección intraamniótica, bienestar fetal y trabajo de parto. Un registro fetal reactivo aporta información sobre el estado fetal en ese momento.',
        'Entre 34+0 y 36+6 semanas, ACOG permite individualizar entre nacimiento y manejo expectante cuando no hay indicación de parto inmediato. La tocolisis no se recomienda de rutina en este escenario. En una pregunta antigua, la alternativa de interrupción puede reflejar un protocolo específico.',
      ],
      {
        'ACOG · Rotura de membranas':
            'https://www.nccwebsite.org/content/documents/courses/Prelabor%20Rupture%20of%20Membranes.pdf',
      },
    ),
    PracticeReflection(
      'Anticoncepción · Elegibilidad y embarazo con DIU',
      [
        'Identifica primero el método. Los anticonceptivos **combinados con estrógeno** se contraindican en trombofilia conocida. En hipertensión, la clasificación depende de las cifras y del daño vascular. Según el CDC, el DIU puede utilizarse en personas con endometriosis.',
        'Si el test de embarazo es positivo con un DIU colocado, **evalúa la localización del embarazo** por la posibilidad de ectópico. Si se confirma un embarazo intrauterino que se desea continuar, se retira el DIU si los hilos están visibles o se puede recuperar con seguridad del canal cervical. Si no son visibles, se localiza con ecografía.',
      ],
      {
        'CDC · Elegibilidad anticonceptiva':
            'https://www.cdc.gov/contraception/hcp/usmec/summary-of-classifications.html',
        'CDC · Recomendaciones de práctica':
            'https://www.cdc.gov/mmwr/volumes/73/rr/rr7303a1.htm',
      },
    ),
  ],
  'Pediatría y neonatología': [
    PracticeReflection(
      'Recién nacido · Pérdida de peso en la primera semana',
      [
        'Si un recién nacido pasa de **3.500 g a 3.100 g**, perdió **11,4 % del peso al nacer**. Una pérdida superior al 10 % debe motivar una evaluación de la alimentación, aun cuando el examen inicial sea tranquilizador.',
        'Observa una toma y comprueba agarre, transferencia de leche, diuresis y deposiciones. Evalúa hidratación y define un control próximo del peso. La evaluación clínica determina si basta con apoyo a la lactancia o si se requiere suplementación u otras medidas.',
      ],
      {
        'ABM · Seguimiento de la lactancia neonatal':
            'https://doi.org/10.1089/bfm.2022.29203.aeh',
      },
    ),
    PracticeReflection(
      'Anafilaxia · Estridor tras una picadura',
      [
        'Cuando un niño desarrolla urticaria o angioedema y estridor a los pocos minutos de una picadura, la combinación de manifestaciones cutáneas y compromiso respiratorio orienta a **anafilaxia**. La **adrenalina intramuscular** es el tratamiento inicial. Su efecto vasoconstrictor ayuda a reducir el edema de vía aérea y a contrarrestar la hipotensión.',
        'El oxígeno y la preparación para asegurar la vía aérea pueden ser necesarios en paralelo. Los corticoides no sustituyen la adrenalina y la vía intravenosa se reserva para circunstancias específicas con monitorización y personal experimentado.',
      ],
      {'WAO · Anafilaxia': 'https://doi.org/10.1016/j.waojou.2020.100472'},
    ),
    PracticeReflection(
      'Convulsión prolongada · Benzodiacepina y vía de acceso',
      [
        'Una convulsión tónico-clónica que continúa a los **cinco minutos** requiere tratamiento como estatus epiléptico convulsivo. En paralelo se estabilizan las funciones vitales y se comprueba la glicemia.',
        'Si ya hay acceso venoso, el **lorazepam intravenoso** es una opción de primera línea. Si no lo hay, puede usarse **midazolam por una vía no intravenosa** según el protocolo, sin esperar a canalizar. La decisión es qué vía permite administrar rápidamente un fármaco eficaz.',
      ],
      {
        'Resuscitation Council UK · Urgencias pediátricas':
            'https://www.resus.org.uk/sites/default/files/2026-01/RCUK%20Paediatric%20emergency%20algorithms%20and%20resources%20Jan%2026%20V5.pdf',
      },
    ),
    PracticeReflection(
      'Ictericia neonatal · La fracción directa cambia el estudio',
      [
        'En un lactante ictérico, la **bilirrubina directa elevada** orienta a colestasis. Una directa de **5 mg/dL** merece evaluación pronta aunque el niño se vea sano, crezca bien y tome leche materna. La atresia biliar es una causa que hay que investigar oportunamente. Acolia y coluria refuerzan la sospecha, y su ausencia no la excluye.',
        'La ictericia asociada a leche materna suele ser **indirecta**. Las dos pistas que conviene mirar primero son **cuándo apareció** y **qué fracción predomina**. La ictericia en las primeras 24 horas también requiere evaluación precoz, con hemólisis entre las causas posibles.',
      ],
      {
        'NASPGHAN/ESPGHAN · Colestasis del lactante':
            'https://pubmed.ncbi.nlm.nih.gov/27429428/',
      },
    ),
    PracticeReflection(
      'Meningitis bacteriana · La edad orienta el tratamiento empírico',
      [
        'Si se sospecha meningitis bacteriana, el tratamiento empírico debe cubrir los agentes esperables para la edad y ajustarse al protocolo local. En niños fuera del período neonatal, **ceftriaxona** es una opción de inicio según NICE, con ajustes por edad, factores de riesgo y susceptibilidad.',
        'La **azitromicina sola** que aparece como clave en CL-574 discrepa de esa guía. Conviene cotejar la transcripción y la pauta original antes de usar esa pregunta para medir dominio.',
      ],
      {
        'NICE · Meningitis bacteriana':
            'https://www.nice.org.uk/guidance/ng240',
      },
    ),
  ],
  'Cardiología y cardiopatías congénitas': [
    PracticeReflection(
      'Ductus arterioso · Cuándo mantenerlo abierto o cerrarlo',
      [
        'En una **cardiopatía ductus-dependiente**, el cierre del ductus puede comprometer el flujo pulmonar o sistémico. En la **transposición de grandes arterias**, las circulaciones están en paralelo. Una comunicación entre ellas permite que se mezcle la sangre. La **prostaglandina E₁ (alprostadil)** mantiene el ductus abierto mientras se evalúa al recién nacido. Si la mezcla es insuficiente, puede requerirse una septostomía auricular urgente.',
        'En un **prematuro con ductus persistente**, el flujo excesivo desde la aorta hacia la arteria pulmonar puede producir hiperflujo pulmonar. Si está indicado el cierre farmacológico, **indometacina o ibuprofeno** inhiben la síntesis de prostaglandinas y favorecen el cierre. En la viñeta, identifica qué necesita el paciente: conservar el flujo por el ductus o reducir el cortocircuito.',
      ],
      {
        'Manual Merck · Transposición':
            'https://www.merckmanuals.com/professional/pediatrics/congenital-cardiovascular-anomalies/transposition-of-the-great-arteries-tga',
        'NeoReviews · Ductus persistente':
            'https://pmc.ncbi.nlm.nih.gov/articles/PMC6269146/',
      },
    ),
    PracticeReflection(
      'Valvulopatías · Pulso y momento del soplo',
      [
        'En la **estenosis aórtica**, la obstrucción dificulta la eyección ventricular. Esto explica el soplo sistólico eyectivo y el **pulso carotídeo de baja amplitud y ascenso lento**. La disnea o el síncope de esfuerzo en ese contexto refuerzan la sospecha.',
        'En la **estenosis mitral**, la obstrucción ocurre durante el llenado ventricular. Por eso se ausculta un **retumbo diastólico apical**, que puede tener refuerzo presistólico si hay ritmo sinusal. La disnea y la ortopnea orientan a congestión pulmonar. Para ubicar la válvula, identifica primero si el sonido ocurre durante la eyección o el llenado.',
      ],
      {
        'AHA · Guía de auscultación':
            'https://professional.heart.org/-/media/PHD-Files/Education/Heart-Valve-Auscultation-Guide.pdf',
      },
    ),
    PracticeReflection(
      'Endocarditis · Quién requiere profilaxis dental',
      [
        'La **profilaxis antibiótica de endocarditis** se reserva para procedimientos dentales específicos en personas de alto riesgo. Entre ellas están quienes tienen prótesis valvular, antecedente de endocarditis o ciertas cardiopatías congénitas, como las cianóticas sin reparación. También aplica a cardiopatías reparadas con un cortocircuito o una regurgitación residual en el sitio o junto a material protésico.',
        'Una **CIA ostium secundum aislada** y una **coartación aórtica aislada** quedan fuera de esas indicaciones según la AHA. Si una pregunta antigua presenta ambas y exige escoger solo una, revisa si hay algún antecedente adicional de alto riesgo antes de memorizar la clave.',
      ],
      {
        'AHA · Prevención de endocarditis':
            'https://www.heart.org/-/media/Files/Health-Topics/Infective-Endocarditis/Infective-Endocarditis%20Wallet-Card.pdf',
      },
    ),
  ],
  'Digestivo': [
    PracticeReflection(
      'Patología biliar · Vesícula, colédoco o vía biliar infectada',
      [
        'En la **colecistitis aguda**, un cálculo suele obstruir el conducto cístico. El dolor persistente en hipocondrio derecho, el Murphy y los signos inflamatorios orientan a la vesícula. La ecografía busca cálculos y signos de inflamación. Si se confirma y la persona es candidata a cirugía, se prefiere la colecistectomía laparoscópica temprana.',
        'En la **coledocolitiasis**, el cálculo está en el colédoco y puede producir ictericia y alteración de las pruebas hepáticas. La probabilidad intermedia se estudia con colangiorresonancia o ecoendoscopía, porque permiten buscar cálculos sin instrumentar la vía biliar. La **colangitis** agrega infección a la obstrucción. Fiebre o inflamación sistémica junto con colestasis y evidencia de obstrucción orientan a ella. Requiere antibióticos y valorar drenaje biliar oportuno, habitualmente mediante CPRE.',
      ],
      {
        'WSES · Colecistitis aguda':
            'https://doi.org/10.1186/s13017-020-00336-x',
        'ASGE · Coledocolitiasis':
            'https://www.asge.org/docs/default-source/guidelines/asge-guideline-on-the-role-of-endoscopy-in-the-evaluation-and-management-of-choledocholithiasis-2019-june-gie.pdf',
      },
    ),
    PracticeReflection(
      'Hepatopatías · Patrón colestásico y hepatocelular',
      [
        'El **prurito con fosfatasa alcalina (FA) elevada** orienta a colestasis. Si la FA está elevada de forma aislada, la GGT ayuda a determinar si el origen es hepatobiliar. Una vez identificado ese origen, la ecografía busca dilatación de la vía biliar. Si el patrón colestásico persiste y se descarta obstrucción, los **anticuerpos antimitocondriales (AMA)** apoyan el diagnóstico de colangitis biliar primaria.',
        'Si predominan las **transaminasas**, el patrón es hepatocelular. La hepatitis autoinmune se apoya en IgG, autoanticuerpos y biopsia según el contexto. En cambio, si se sospecha colangitis esclerosante primaria, la colangiorresonancia busca estrecheces multifocales de la vía biliar.',
      ],
      {
        'NIDDK · Colangitis biliar primaria':
            'https://www.niddk.nih.gov/health-information/liver-disease/primary-biliary-cholangitis/diagnosis/',
        'BSG · Hepatitis autoinmune':
            'https://doi.org/10.1136/gutjnl-2024-333171',
      },
    ),
  ],
  'Psiquiatría': [
    PracticeReflection(
      'Personalidad · TOC y patrón obsesivo-compulsivo',
      [
        'En el **TOC**, las obsesiones son pensamientos, imágenes o impulsos intrusivos. Una compulsión puede ser un acto visible o mental, como comprobar o contar, que la persona realiza para reducir el malestar. La conciencia de que el ritual es excesivo puede variar.',
        'En la **personalidad obsesivo-compulsiva**, el perfeccionismo, la rigidez y la necesidad de control forman un patrón duradero en varios ámbitos. Si una viñeta describe a alguien muy ordenado, busca qué función tiene su conducta y si hay intrusiones que intenta neutralizar.',
      ],
      {
        'Manual Merck · TOC':
            'https://www.merckmanuals.com/professional/psychiatric-disorders/obsessive-compulsive-and-related-disorders/obsessive-compulsive-disorder-ocd',
      },
    ),
    PracticeReflection(
      'Psicosis · Delirio persecutorio y personalidad paranoide',
      [
        'En el **trastorno delirante**, una creencia fija como estar vigilado por satélites se mantiene pese a evidencia contraria. Fuera del ámbito del delirio, el funcionamiento puede estar relativamente conservado.',
        'La **personalidad paranoide** se reconoce por un patrón de desconfianza que atraviesa relaciones y situaciones desde hace años. Para resolver la viñeta, distingue una convicción delirante concreta de una forma habitual de interpretar las intenciones ajenas.',
      ],
      {
        'APA · Trastorno delirante':
            'https://dictionary.apa.org/delusional-disorder',
      },
    ),
    PracticeReflection(
      'Ansiedad · Pánico y síntomas tras un trauma',
      [
        'El **trastorno de pánico** combina crisis inesperadas recurrentes con al menos un mes de preocupación por nuevas crisis o cambios de conducta. Si se elige farmacoterapia de mantenimiento, los **ISRS** son una opción de primera línea. La rapidez de acción de las benzodiacepinas puede hacerlas atractivas como distractor en una pregunta de mantenimiento.',
        'Tras un trauma, ubica la duración de los síntomas. El **trastorno de estrés agudo** ocurre entre tres días y un mes y exige un conjunto de síntomas compatibles. Para **TEPT**, los síntomas deben persistir más de un mes y cumplir el patrón diagnóstico correspondiente.',
      ],
      {
        'NICE · Trastorno de pánico': 'https://www.nice.org.uk/guidance/cg113',
        'VA/DoD · Estrés agudo y TEPT':
            'https://healthquality.va.gov/guidelines/MH/ptsd/',
      },
    ),
    PracticeReflection(
      'Abstinencia alcohólica · Delirium y benzodiacepinas',
      [
        'Tras reducir o suspender un consumo sostenido de alcohol, pueden aparecer temblor, sudoración y taquicardia. En el **delirium por abstinencia**, la inatención y la alteración fluctuante de conciencia pueden acompañarse de agitación y alucinaciones.',
        'Las **benzodiacepinas** son de primera línea porque controlan la hiperexcitabilidad de la abstinencia y reducen el riesgo de convulsiones. Un antipsicótico puede usarse como complemento si persisten síntomas graves pese al tratamiento inicial.',
      ],
      {
        'ASAM · Abstinencia de alcohol':
            'https://www.asam.org/docs/default-source/quality-science/the_asam_clinical_practice_guideline_on_alcohol-1.pdf',
      },
    ),
  ],
  'Renal y equilibrio hidroelectrolítico': [
    PracticeReflection(
      'Gasometría · Trastorno primario y compensación',
      [
        'La gasometría combina dos variables que pueden cambiar al mismo tiempo: **la PaCO₂ refleja la ventilación y el bicarbonato refleja el componente metabólico**. Un pH de 7,52 con PaCO₂ de 24 indica que la caída de CO₂ explica la alcalemia. El bicarbonato de 19 va en sentido acidificante y puede corresponder a compensación.',
        'En acidosis metabólica, el organismo hiperventila para eliminar CO₂. La **fórmula de Winter** estima cuánto debería bajar: PaCO₂ esperada = 1,5 × HCO₃⁻ + 8 ± 2. Con bicarbonato de 16, esperas una PaCO₂ de 30–34. Una PaCO₂ de 31 es compatible con compensación. Una de 44 revela **acidosis respiratoria agregada**, aunque parezca cercana al rango normal.',
      ],
      {
        'Manual Merck · Compensaciones ácido-base':
            'https://www.merckmanuals.com/professional/multimedia/table/primary-changes-and-compensations-in-simple-acid-base-disorders',
      },
    ),
    PracticeReflection(
      'Sodio y agua · SIADH y diabetes insípida',
      [
        'En el **SIADH**, el riñón retiene agua libre pese a que el plasma ya está diluido. Esto explica la **hiponatremia hipotónica con orina inapropiadamente concentrada**. La osmolalidad urinaria permite ver si el riñón está eliminando el exceso de agua como debería.',
        'En la **diabetes insípida**, falta la señal de vasopresina o el riñón responde mal a ella. El resultado es **poliuria con orina diluida**. Si la sed y el acceso a agua compensan las pérdidas, el sodio puede ser normal. Si el aporte de agua se vuelve insuficiente, el sodio tiende a subir.',
      ],
      {'Endotext · SIADH': 'https://www.ncbi.nlm.nih.gov/books/NBK279055/'},
    ),
  ],
  'Respiratorio': [
    PracticeReflection(
      'EPOC · Confirmar y graduar la obstrucción',
      [
        'El **EPOC** produce una limitación persistente del flujo espiratorio. La espirometría posbroncodilatador mide cuánto aire sale durante el primer segundo (VEF₁) y cuánto sale en toda la espiración forzada (CVF). En un contexto clínico compatible, un **VEF₁/CVF <0,70** confirma obstrucción persistente según GOLD.',
        'Una vez confirmada, el **VEF₁ posbroncodilatador como porcentaje del predicho** cuantifica la limitación. Un 42 % corresponde a GOLD 3. Los síntomas y las exacerbaciones se valoran por separado.',
      ],
      {
        'GOLD · Informe 2026':
            'https://goldcopd.org/2026-gold-report-and-pocket-guide/',
      },
    ),
    PracticeReflection(
      'Derrame paraneumónico · Cuándo tomar una muestra',
      [
        'Un **derrame paraneumónico** es líquido pleural asociado a una neumonía. Puede resolverse con antibióticos si es simple. Cuando se sospecha infección pleural y el líquido es accesible, la toracocentesis permite distinguir qué derrame se beneficia de drenaje.',
        'El **pus** identifica un empiema. Si no hay pus, un **pH pleural ≤7,2** en un cuadro compatible orienta a infección pleural complicada y a drenaje si se puede realizar con seguridad.',
      ],
      {'BTS · Infección pleural': _pleuralGuideline},
    ),
    PracticeReflection(
      'Neumonía · Alergia a penicilina',
      [
        'En la **neumonía adquirida en la comunidad**, la elección empírica depende de la gravedad, las comorbilidades, el lugar de manejo y la resistencia local. Si existe antecedente de alergia a penicilina, caracteriza la reacción antes de definir las alternativas.',
        'La **clindamicina** tiene actividad contra algunos grampositivos y anaerobios. Su espectro deja brechas para el tratamiento empírico de una neumonía comunitaria, incluidos patógenos atípicos como Mycoplasma. La azitromicina cubre atípicos, y su uso como monoterapia depende del escenario y la resistencia local.',
      ],
      {
        'Consenso chileno · NAC en adultos':
            'https://www.scielo.cl/scielo.php?pid=S0717-73482023000100009&script=sci_arttext',
        'Manual Merck · Clindamicina':
            'https://www.merckmanuals.com/professional/infectious-diseases/bacteria-and-antibacterial-medications/clindamycin',
      },
    ),
    PracticeReflection(
      'Neumonía · Falta de respuesta y drenaje',
      [
        'Si la neumonía persiste con fiebre o dolor pleurítico, **reevaluar y buscar un derrame complicado** permite detectar un foco que puede necesitar drenaje. El dolor pleurítico orienta a examinar la pleura.',
        'Cuando hay pus o un **pH pleural ≤7,2** en el contexto de sospecha de infección pleural, el líquido puede requerir drenaje si hay una colección accesible con seguridad. El pH bajo orienta a un espacio pleural complicado. La reevaluación busca el foco y el drenaje ayuda a controlarlo.',
      ],
      {'BTS · Infección pleural': _pleuralGuideline},
    ),
    PracticeReflection(
      'Derrame pleural · Exudado linfocitario',
      [
        'Una relación **LDH pleural/sérica de 0,95** supera el umbral de un criterio de Light y permite clasificar el líquido como exudado. El predominio mononuclear orienta el diagnóstico diferencial hacia causas como malignidad y tuberculosis.',
        'La pauta favorecía **malignidad** al integrar el derrame unilateral grande, el predominio mononuclear y un ADA bajo, que hacía menos probable la tuberculosis en esa viñeta. El ADA aporta evidencia al diagnóstico diferencial. Para confirmar malignidad hacen falta estudios dirigidos, como citología y, según el caso, biopsia pleural.',
      ],
      {'BTS · Derrame pleural unilateral': _pleuralGuideline},
    ),
    PracticeReflection(
      'Asma · Controlador, rescate y espirometría',
      [
        'El **corticoide inhalado** trata la inflamación de las vías respiratorias y reduce el riesgo de crisis. Los broncodilatadores relajan el músculo que rodea los bronquios y alivian la limitación del flujo. La edad y las características de cada combinación determinan si se usa como controlador, rescate o ambos.',
        'En la **obstrucción**, el estrechamiento de las vías respiratorias aumenta la resistencia al flujo y retrasa la salida del aire. El **VEF₁** mide cuánto aire sale en el primer segundo y la **CVF** mide cuánto sale en toda la espiración forzada. Como en la obstrucción disminuye proporcionalmente más el VEF₁, baja el cociente **VEF₁/CVF**. El banco usa **<70 %** como referencia. Para interpretar una espirometría, ATS/ERS compara el cociente con su límite inferior de normalidad. En el asma, la mejoría tras un broncodilatador aporta evidencia de que la limitación del flujo es variable.',
      ],
      {
        'MINSAL · Asma desde los 15 años':
            'https://diprece.minsal.cl/wp-content/uploads/2024/07/RES.-EXENTA-N%C2%B0-741-GUIA-ASMA_2024.pdf',
        'ATS/ERS · Interpretación de espirometría':
            'https://publications.ersnet.org/index.php/highwire_display/entity_view/node/590225/full',
        'GINA 2026 · Guía resumida':
            'https://ginasthma.org/2026-gina-summary-guide/',
      },
    ),
    PracticeReflection(
      'Neumotórax · Episodio inicial y recurrencia',
      [
        'El drenaje puede resolver el aire acumulado **en el episodio actual**. La cirugía preventiva busca reducir **el riesgo de que el neumotórax vuelva a ocurrir**. Por eso importa saber si ya hubo otro episodio y en qué lado.',
        'Primero valora el compromiso fisiológico y qué necesita el episodio actual. Después revisa si hay recurrencia. La BTS aconseja considerar cirugía electiva tras un **segundo neumotórax del mismo lado** o un **primer episodio del lado opuesto**.',
      ],
      {'BTS · Neumotórax espontáneo': _pleuralGuideline},
    ),
  ],
  'Infeccioso': [
    PracticeReflection(
      'VIH · Cefalea con meningismo o focalidad',
      [
        'En el VIH avanzado, la **meningitis criptocócica** puede manifestarse con cefalea progresiva, fiebre o alteración de conciencia. El antígeno criptocócico en LCR apoya el diagnóstico y medir la presión de apertura permite detectar hipertensión intracraneana.',
        'Un **déficit focal o una convulsión nueva** plantean una posible lesión ocupante de espacio, por lo que se obtiene neuroimagen antes de la punción lumbar. Para meningitis criptocócica, un esquema de inducción recomendado combina anfotericina B liposomal y flucitosina. El fluconazol se usa en la fase de consolidación.',
      ],
      {
        'NIH · Criptococosis en VIH':
            'https://clinicalinfo.hiv.gov/en/guidelines/hiv-clinical-guidelines-adult-and-adolescent-opportunistic-infections/cryptococcosis',
      },
    ),
    PracticeReflection(
      'VIH · Infección aguda y embarazo',
      [
        'La **infección aguda por VIH** puede causar un síndrome febril con exantema, faringitis o adenopatías. Al comienzo todavía pueden faltar anticuerpos detectables. Por eso, ante sospecha de infección reciente, se solicita **ARN de VIH** junto con una prueba de antígeno y anticuerpos.',
        'En el embarazo, el tratamiento antirretroviral se inicia lo antes posible tras el diagnóstico para lograr supresión viral y reducir la transmisión perinatal. La carga viral cercana al parto y el contexto obstétrico orientan la vía del parto.',
      ],
      {
        'NIH · VIH agudo y embarazo':
            'https://clinicalinfo.hiv.gov/en/guidelines/perinatal/special-populations-early-recent-acute-hiv-infection',
      },
    ),
    PracticeReflection(
      'Piel · Erisipela o celulitis',
      [
        'La **erisipela** afecta la dermis superficial y los linfáticos. Suele formar una placa roja, elevada y bien delimitada. La **celulitis** compromete la dermis profunda y el tejido subcutáneo, por lo que el eritema tiende a ser más difuso y de bordes imprecisos.',
        'Ambas pueden causar calor, dolor y fiebre. El relieve y los límites de la placa ayudan a distinguir el patrón clínico.',
      ],
      {
        'IDSA · Infecciones de piel y tejidos blandos':
            'https://www.idsociety.org/practice-guideline/skin-and-soft-tissue-infections/',
      },
    ),
    PracticeReflection(
      'VIH · Exposición ocupacional',
      [
        'Un pinchazo o una salpicadura de sangre sobre mucosas puede exponer al VIH. La evaluación considera la vía, el fluido y la probabilidad de infección de la fuente.',
        'Cuando corresponde profilaxis, se inicia **lo antes posible y hasta 72 horas** sin esperar el resultado de la fuente. Las guías ocupacionales estadounidenses de 2025 recomiendan esquemas de tres fármacos.',
      ],
      {
        'USPHS · Guía ocupacional 2025':
            'https://doi.org/10.1017/ice.2025.10254',
      },
    ),
    PracticeReflection(
      'VIH · Oportunistas según el síndrome',
      [
        'En VIH avanzado, **cefalea subaguda con un LCR mononuclear e hipoglucorraquia** orienta a un síndrome meníngeo. Considera criptococosis y tuberculosis según el contexto. La toxoplasmosis cerebral suele manifestarse como una encefalitis focal, con déficits neurológicos o lesiones con realce en la neuroimagen.',
        'La **diarrea acuosa persistente** es una presentación compatible con criptosporidiosis en personas con VIH. En el banco hubo dos viñetas similares con claves discordantes. Usa el síndrome clínico para orientar el diagnóstico y la prueba específica para confirmarlo.',
      ],
      {
        'NIH · Toxoplasmosis cerebral':
            'https://clinicalinfo.hiv.gov/sites/clinicalinfo/files/guidelines/documents/adult-adolescent-oi/toxoplasma-gondii-encephalitis-adult-adolescent-oi.pdf',
        'NIH · Criptosporidiosis':
            'https://clinicalinfo.hiv.gov/en/guidelines/hiv-clinical-guidelines-adult-and-adolescent-opportunistic-infections/cryptosporidiosis',
      },
    ),
    PracticeReflection(
      'Sífilis · Qué pedir después de un VDRL reactivo',
      [
        'La **sífilis** se estudia combinando pruebas no treponémicas (VDRL o RPR) y treponémicas. Las primeras detectan anticuerpos que también pueden aparecer en otras condiciones. En el algoritmo tradicional, un VDRL reactivo se complementa con una prueba treponémica como **TP-PA**, dirigida contra antígenos de Treponema pallidum.',
        'El título no treponémico sirve para seguir la respuesta al tratamiento. Para comparar títulos, utiliza el mismo tipo de prueba.',
      ],
      {
        'CDC · Diagnóstico serológico de sífilis':
            'https://www.cdc.gov/std/treatment-guidelines/syphilis.htm',
      },
    ),
    PracticeReflection(
      'Tuberculosis · Positividad durante el tratamiento',
      [
        'En el seguimiento de tuberculosis, la **baciloscopía** detecta bacilos al microscopio. El **cultivo positivo** indica que crecieron microorganismos viables. Por eso tienen distinto peso al evaluar la respuesta al tratamiento.',
        'Según la norma chilena, una **baciloscopía positiva desde el cuarto mes** hace sospechar fracaso. Un **cultivo positivo desde el cuarto mes** cumple un criterio de fracaso. Para interpretar el control, ubica primero el mes y luego identifica el examen.',
      ],
      {
        'MINSAL · Norma de TB, arts. 285–287':
            'https://diprece.minsal.cl/wp-content/uploads/2022/07/2022.06.30_NORMA-TECNICA-TUBERCULOSIS-v4.pdf',
      },
    ),
    PracticeReflection(
      'Tuberculosis · Patrón meníngeo',
      [
        'En la **meningitis tuberculosa**, la inflamación meníngea puede dar un LCR con **glucosa baja, proteínas elevadas y predominio linfocitario o mononuclear**. La inflamación en la base del cráneo también puede afectar pares craneales.',
        'La combinación de ese patrón de LCR con una evolución subaguda o compromiso de pares craneales aumenta la sospecha de tuberculosis. Integra duración, signos neurológicos y líquido cefalorraquídeo para decidir qué hipótesis necesita confirmación.',
      ],
      {
        'Lancet Infectious Diseases · Meningitis tuberculosa':
            'https://pmc.ncbi.nlm.nih.gov/articles/mid/EMS209041/',
      },
    ),
  ],
  'Endocrino': [
    PracticeReflection(
      'Metabólico · Hipercalcemia y PTH',
      [
        'La **hipercalcemia** puede descubrirse en un control de rutina o causar constipación, poliuria y debilidad. Confirma primero la elevación y considera la albúmina o el calcio ionizado si el calcio total es difícil de interpretar.',
        '**¿Por qué medir PTH?** El calcio alto normalmente frena su secreción. Una PTH elevada o dentro del rango normal pese a la hipercalcemia orienta a una causa dependiente de PTH, como el hiperparatiroidismo primario. Si está suprimida, el estudio se dirige a otras causas, entre ellas malignidad según el contexto.',
      ],
      {
        'Endotext · Hipercalcemia':
            'https://www.ncbi.nlm.nih.gov/books/NBK279129/',
      },
    ),
    PracticeReflection(
      'Hiperplasia suprarrenal congénita · Déficit de 21-hidroxilasa',
      [
        'La **hiperplasia suprarrenal congénita** agrupa defectos hereditarios de la síntesis de esteroides. El más frecuente, el déficit de 21-hidroxilasa, reduce la producción de cortisol. Como el cortisol deja de frenar la hipófisis, aumenta la ACTH, que estimula la corteza suprarrenal y favorece el exceso de andrógenos.',
        '**Cuando falla la enzima 21-hidroxilasa, se acumula la 17-hidroxiprogesterona.** Por eso se mide en sangre cuando se sospecha hiperplasia suprarrenal congénita por déficit de esta enzima. Si el resultado basal es limítrofe, la estimulación con ACTH puede aclarar el perfil de esteroides.',
        'En la **forma perdedora de sal**, también falta aldosterona. Un lactante puede presentar vómitos, mala ganancia de peso, deshidratación, hipotensión, hiponatremia e hiperpotasemia. Ante una crisis suprarrenal, la hidrocortisona parenteral repone el cortisol y los cristaloides corrigen la pérdida de volumen.',
      ],
      {
        'Endocrine Society · Hiperplasia suprarrenal congénita':
            'https://doi.org/10.1210/jc.2018-01865',
      },
    ),
    PracticeReflection(
      'Suprarrenales · Hiperaldosteronismo primario',
      [
        'En el **hiperaldosteronismo primario**, la suprarrenal secreta aldosterona de forma autónoma. El riñón retiene sodio y elimina más potasio. Esto favorece hipertensión y, en algunos casos, hipopotasemia. El potasio también puede ser normal.',
        '**¿Por qué medir aldosterona y renina juntas?** La expansión de volumen frena la renina. Encontrar renina suprimida con aldosterona inapropiadamente elevada orienta a producción autónoma.',
      ],
      {
        'Endocrine Society · Hiperaldosteronismo primario':
            'https://www.endocrine.org/clinical-practice-guidelines/primary-aldosteronism',
      },
    ),
    PracticeReflection(
      'Metabólico · Calcio y ECG',
      [
        'La **hipocalcemia** aumenta la excitabilidad neuromuscular, lo que explica las parestesias peribucales, los espasmos y la hiperreflexia. En el ECG, la prolongación del segmento ST puede alargar el QT. En la **hipercalcemia**, el ST y el QT suelen acortarse.',
        'En la **hiperpotasemia**, el cambio en el potencial de membrana puede producir ondas T picudas y, cuando se enlentece la conducción, ensanchamiento del QRS. El ECG orienta. La medición del electrolito confirma la alteración.',
      ],
      {
        'Endotext · Hipocalcemia':
            'https://www.ncbi.nlm.nih.gov/books/NBK344077/',
        'Endotext · Hipercalcemia':
            'https://www.ncbi.nlm.nih.gov/books/NBK279129/',
      },
    ),
    PracticeReflection(
      'Suprarrenales · Exceso o déficit de cortisol',
      [
        'El **síndrome de Cushing** es la exposición sostenida a exceso de glucocorticoides. Debilidad muscular proximal, equimosis fáciles y estrías violáceas anchas aumentan la sospecha. Tras revisar el uso de glucocorticoides, puedes buscar exceso con cortisol libre urinario, cortisol salival nocturno o supresión con dexametasona. Esta última prueba evalúa si se conserva el freno que normalmente suprime la producción de cortisol. Una vez confirmado el exceso, la ACTH orienta su origen.',
        'En la **insuficiencia suprarrenal primaria** falla la corteza. El déficit de aldosterona favorece hipotensión e hiperpotasemia, y la elevación de ACTH ayuda a explicar la hiperpigmentación. La estimulación con ACTH evalúa si la suprarrenal todavía puede aumentar su producción de cortisol.',
      ],
      {
        'Endocrine Society · Cushing':
            'https://www.endocrine.org/clinical-practice-guidelines/diagnosis-of-cushing-syndrome',
        'Endocrine Society · Insuficiencia primaria':
            'https://www.endocrine.org/clinical-practice-guidelines/primary-adrenal-insufficiency',
      },
    ),
    PracticeReflection(
      'Tiroides · Dolor cervical y tirotoxicosis',
      [
        'La **tiroiditis subaguda de De Quervain** es una inflamación tiroidea que suele aparecer después de una infección respiratoria. Produce dolor cervical anterior que puede irradiar hacia la mandíbula o el oído, con tiroides dolorosa a la palpación. Puede acompañarse de palpitaciones y temblor durante la fase inicial.',
        'Los folículos inflamados **liberan hormona ya almacenada**, lo que explica la tirotoxicosis transitoria. Los antitiroideos bloquean la síntesis de hormona, por lo que carecen de utilidad en esa fase. Los antiinflamatorios ayudan a controlar el dolor.',
      ],
      {
        'American Thyroid Association · Tiroiditis':
            'https://www.thyroid.org/thyroiditis/',
      },
    ),
    PracticeReflection(
      'Metabólico · Calcio total bajo con hipoalbuminemia',
      [
        'El **calcio total** incluye la fracción libre y la unida a proteínas, principalmente albúmina. En el síndrome nefrótico, la pérdida urinaria de proteínas puede disminuir la albúmina y bajar el calcio total con calcio ionizado conservado.',
        '**¿Por qué medir calcio ionizado?** Mide directamente la fracción biológicamente activa y permite saber si hay hipocalcemia real cuando la albúmina altera la interpretación del calcio total.',
      ],
      {
        'Endotext · Hipocalcemia':
            'https://www.ncbi.nlm.nih.gov/sites/books/NBK344077/',
      },
    ),
    PracticeReflection(
      'Diabetes tipo 1 · Glicemia de ayuno e insulina basal',
      [
        'En diabetes tipo 1, la **insulina basal** limita la producción hepática de glucosa entre comidas y durante la noche. El **bolo prandial** cubre el aumento de glucosa asociado a la comida.',
        'Una glicemia alta al despertar se interpreta revisando el patrón nocturno, incluidas posibles hipoglicemias. Para entender una glicemia alta después del desayuno, compara cuánto subió respecto del valor previo y considera la comida, la dosis y el momento del bolo.',
      ],
      {
        'ADA · Estándares 2026, tratamiento farmacológico':
            'https://diabetesjournals.org/care/article/49/Supplement_1/S183/163934/9-Pharmacologic-Approaches-to-Glycemic-Treatment',
      },
    ),
  ],
};
