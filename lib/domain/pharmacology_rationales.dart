/// Párrafos educativos para el feedback de Fármacos. Se resuelven por concepto
/// para que también funcionen con sesiones antiguas guardadas.
String? pharmacologyRationaleFor(
  String conceptId, {
  String? questionExplanation,
}) {
  final normalizedConceptId = conceptId.startsWith('pharm:')
      ? conceptId.substring('pharm:'.length)
      : conceptId;
  var rationale = _rationales[normalizedConceptId];

  // Las preguntas de dosis y de escritura comparten el concepto clínico del
  // fármaco, aunque cada una tenga un identificador de aprendizaje propio.
  if (normalizedConceptId.startsWith('dosis-') ||
      normalizedConceptId.startsWith('dosis-escrita-')) {
    for (final entry in _doseRationales.entries) {
      if (normalizedConceptId.contains(entry.key)) {
        rationale = entry.value;
        break;
      }
    }
  }
  if (rationale == null) return questionExplanation;

  final complement = _educationalComplement(questionExplanation);
  if (complement == null ||
      rationale.toLowerCase().contains(complement.toLowerCase())) {
    return rationale;
  }
  return '$rationale $complement';
}

String? _educationalComplement(String? explanation) {
  final text = explanation?.trim();
  if (text == null || text.isEmpty) return null;

  // Omite frases que sólo dicen que un dato venía en la tabla docente, pero
  // conserva la aclaración clínica que a veces viene después del punto y coma.
  final separator = text.indexOf(';');
  if (separator >= 0 &&
      RegExp(
        r'^(la tabla aportada|el material aportado|el texto aportado)',
        caseSensitive: false,
      ).hasMatch(text)) {
    final remainder = text.substring(separator + 1).trim();
    return remainder.isEmpty ? null : remainder;
  }
  if (RegExp(
    r'^(la tabla aportada|el material aportado|el texto aportado|pauta .*? consignada|rango .*? consignado|dosis .*? consignada)',
    caseSensitive: false,
  ).hasMatch(text)) {
    return null;
  }
  return text;
}

const Map<String, String> _rationales = {
  'adrenalina-anafilaxia':
      'Activa rápidamente corazón y vasos, y ayuda a abrir los bronquios y bajar la hinchazón.',
  'adrenalina-paro-cardiaco':
      'Durante la reanimación estrecha los vasos y ayuda a dirigir más sangre hacia el corazón y el cerebro.',
  'noradrenalina-shock-septico':
      'Contrae los vasos y ayuda a recuperar la presión para mantener el riego de los órganos.',
  'noradrenalina-shock-distributivo':
      'Al contraer los vasos, ayuda a sostener la presión cuando el sistema circulatorio está demasiado dilatado.',
  'noradrenalina-shock-cardiogenico':
      'Aumenta el tono de los vasos y puede sostener la presión cuando el corazón no logra mantenerla.',
  'noradrenalina-hipotension-post-pcr':
      'Ayuda a mantener la presión y el riego de los órganos después de recuperar la circulación.',
  'aas-sindrome-coronario':
      'Reduce la capacidad de las plaquetas para pegarse y formar o agrandar un coágulo en una arteria coronaria.',
  'ait-alto-riesgo-doble-antiagregacion':
      'Aspirina y clopidogrel frenan las plaquetas por vías distintas y reducen la formación de nuevos coágulos en pacientes seleccionados.',
  'pericarditis-aas-colchicina':
      'La aspirina baja la inflamación y el dolor; la colchicina reduce la actividad inflamatoria que mantiene la pericarditis.',
  'nitroglicerina-dolor-isquemico':
      'Relaja los vasos y reduce el trabajo del corazón, por eso puede aliviar el dolor isquémico y la congestión.',
  'nitroglicerina-edema-pulmonar-hipertensivo':
      'Dilatando vasos, reduce la carga contra la que bombea el corazón y ayuda a aliviar la congestión pulmonar si la presión lo permite.',
  'nitroglicerina-emergencia-hipertensiva-cardiaca':
      'Relaja los vasos y reduce la carga cardíaca, ayudando a controlar la presión y la congestión en contextos seleccionados.',
  'amiodarona-taquicardia-ventricular':
      'Modifica la conducción eléctrica del corazón y puede ayudar a estabilizar ciertos ritmos ventriculares.',
  'amiodarona-fv-tv-sin-pulso':
      'Ayuda a estabilizar la actividad eléctrica en una arritmia resistente a descargas; acompaña, no reemplaza, la desfibrilación.',
  'amiodarona-fibrilacion-auricular-disfuncion-ventricular':
      'Hace más lenta y estable la conducción eléctrica, y puede ayudar a controlar el ritmo en pacientes seleccionados.',
  'adenosina-tsv':
      'Frena por unos segundos la conducción del nodo AV y puede interrumpir el circuito de algunas taquicardias regulares.',
  'adenosina-taquicardia-qrs-ancho-estable':
      'Frena brevemente el nodo AV; en algunos ritmos regulares ayuda a aclarar el diagnóstico o interrumpir un circuito supraventricular.',
  'atropina-bradicardia-sintomatica':
      'Bloquea la señal vagal que frena el corazón y puede subir la frecuencia en algunas bradicardias.',
  'bradicardia-sintomatica-rescate':
      'Si la atropina no basta, una infusión de adrenalina o dopamina puede apoyar la frecuencia y la presión; el marcapaso transcutáneo estimula el corazón eléctricamente como medida puente.',
  'cardioversion-fa-inestable':
      'La descarga sincronizada se coordina con cada latido para restablecer el ritmo con menor riesgo de caer sobre una fase vulnerable del ciclo cardíaco.',
  'cardioversion-flutter-inestable':
      'La descarga sincronizada se coordina con cada latido para interrumpir el circuito eléctrico rápido del flutter.',
  'cardioversion-tsv-inestable':
      'La descarga sincronizada interrumpe el circuito eléctrico de la taquicardia; la inestabilidad hace prioritaria la cardioversión sobre probar fármacos.',
  'cardioversion-tv-monomorfa-inestable':
      'Como los complejos son regulares, el desfibrilador puede sincronizar la descarga con el latido y detener la arritmia con pulso.',
  'desfibrilacion-tv-polimorfa':
      'Como cada complejo cambia de forma, el equipo no puede sincronizar de forma fiable: se usa una descarga no sincronizada de alta energía.',
  'atropina-intoxicacion-colinergica':
      'Bloquea parte del exceso de acetilcolina y ayuda a reducir secreciones y broncoespasmo; no revierte por sí sola toda la intoxicación.',
  'salbutamol-crisis-asmatica':
      'Relaja el músculo de los bronquios y facilita el paso del aire durante el broncoespasmo.',
  'salbutamol-exacerbacion-epoc':
      'Relaja los bronquios y puede aliviar la obstrucción reversible que empeora la falta de aire.',
  'salbutamol-hiperpotasemia':
      'Activa receptores beta-2 y mueve temporalmente parte del potasio desde la sangre hacia las células.',
  'salbutamol-broncoespasmo-anafilaxia-adjunto':
      'Relaja los bronquios y ayuda con el silbido persistente; es un apoyo y no reemplaza la adrenalina en anafilaxia.',
  'ipratropio-asma-severa':
      'Bloquea señales que contraen los bronquios y suma broncodilatación al salbutamol en crisis graves.',
  'asma-grave-adjuntos':
      'El ipratropio añade broncodilatación; el magnesio puede relajar bronquios si la crisis grave responde poco al inicio.',
  'ipratropio-exacerbacion-epoc':
      'Bloquea señales colinérgicas que estrechan los bronquios y ayuda a abrir la vía aérea.',
  'magnesio-asma-grave-refractaria':
      'Puede relajar el músculo bronquial y aportar broncodilatación cuando una crisis grave responde poco al tratamiento inicial.',
  'magnesio-eclampsia':
      'Disminuye la excitabilidad del sistema nervioso y ayuda a prevenir o detener convulsiones eclámpticas.',
  'magnesio-torsades':
      'Ayuda a estabilizar la actividad eléctrica cardíaca y a cortar la torsades, incluso si el magnesio sanguíneo no está bajo.',
  'magnesio-hipomagnesemia-sintomatica':
      'Repone el magnesio, necesario para el funcionamiento normal de nervios, músculos y corazón.',
  'midazolam-estatus-sin-acceso-iv':
      'Potencia una señal inhibidora del cerebro y puede detener rápidamente una convulsión prolongada.',
  'midazolam-induccion-sri':
      'Potencia la inhibición cerebral para producir sedación e inconsciencia durante la inducción, con vigilancia estrecha.',
  'midazolam-sedacion-procedimientos':
      'Aumenta la inhibición cerebral y produce sedación y amnesia para facilitar procedimientos seleccionados.',
  'midazolam-agitacion-extrema':
      'Reduce rápidamente la actividad del sistema nervioso y puede ayudar a controlar agitación grave en un entorno monitorizado.',
  'levetiracetam-estatus-segunda-linea':
      'Disminuye la actividad eléctrica excesiva de las neuronas y ayuda a controlar convulsiones que persisten.',
  'levetiracetam-profilaxis-tec-severo':
      'Reduce la probabilidad de descargas convulsivas en pacientes seleccionados con lesión cerebral grave.',
  'levetiracetam-profilaxis-hsa':
      'Reduce la actividad convulsiva; su uso preventivo depende del riesgo y del protocolo, no es automático para todos.',
  'ketamina-induccion-secuencia-rapida':
      'Interrumpe temporalmente la percepción y produce disociación y anestesia para facilitar la inducción.',
  'ketamina-sedacion-procedimientos':
      'Produce un estado disociativo y analgesia, por lo que puede facilitar procedimientos dolorosos.',
  'ketamina-analgesia-dolor-agudo':
      'Reduce la transmisión de señales de dolor y puede complementar otros analgésicos.',
  'ketamina-agitacion-extrema':
      'Produce disociación de inicio rápido y puede facilitar el control seguro de agitación extrema.',
  'naloxona-toxicidad-opioides':
      'Desplaza a los opioides de sus receptores y puede recuperar la respiración; a veces su efecto dura menos que el opioide.',
  'naloxona-sedacion-iatrogenica':
      'Compite con el opioide en sus receptores y puede revertir la hipoventilación causada por este.',
  'nac-intoxicacion-paracetamol':
      'Repone glutatión, que ayuda al hígado a neutralizar el metabolito tóxico del paracetamol.',
  'nac-falla-hepatica-no-paracetamol':
      'Puede apoyar las defensas antioxidantes del hígado; en esta indicación su uso depende de evaluación especializada.',
  'bicarbonato-intoxicacion-triciclicos':
      'Aporta sodio y alcaliniza la sangre, ayudando a contrarrestar el bloqueo de canales de sodio que ensancha el QRS.',
  'bicarbonato-toxicidad-canales-sodio':
      'Aporta sodio y alcaliniza la sangre, lo que puede contrarrestar el bloqueo de canales de sodio y estrechar el QRS.',
  'bicarbonato-hiperpotasemia-acidemia':
      'Corrige la acidemia y puede ayudar a mover potasio hacia las células; su efecto es variable y no reemplaza otras medidas.',
  'bicarbonato-acidosis-metabolica-grave':
      'Aporta base para amortiguar la acidez en situaciones seleccionadas; lo principal también es tratar la causa.',
  'bicarbonato-alcalinizacion-salicilatos':
      'Alcaliniza la sangre y la orina, favoreciendo que el salicilato quede atrapado en la orina y se elimine.',
  'gluconato-calcio-hiperpotasemia-ecg':
      'Estabiliza temporalmente el músculo cardíaco frente al efecto del potasio alto, pero no elimina ni baja el potasio.',
  'hiperpotasemia-ecg-intervenciones-farmaco':
      'El calcio protege temporalmente la actividad eléctrica del corazón; la insulina con glucosa mueve potasio hacia las células.',
  'calcio-hipocalcemia-severa':
      'Repone calcio disponible y ayuda a corregir síntomas causados por una concentración muy baja.',
  'calcio-toxicidad-calcioantagonistas':
      'Aumenta el calcio disponible para la contracción cardíaca y puede contrarrestar parte del bloqueo por calcioantagonistas.',
  'calcio-hipermagnesemia':
      'Se opone temporalmente a algunos efectos del magnesio alto sobre corazón y músculos; no elimina el magnesio.',
  'insulina-cetoacidosis-diabetica':
      'Permite que las células utilicen glucosa y frena la producción de cetonas; hay que vigilar el potasio.',
  'insulina-estado-hiperglicemico-hiperosmolar':
      'Ayuda a que la glucosa entre a las células y baje la hiperglicemia, con control cuidadoso de líquidos y potasio.',
  'insulina-terapia-insulina-alta-intoxicacion':
      'En dosis altas aumenta la disponibilidad de energía para el corazón y puede mejorar su fuerza de bombeo bajo monitorización.',
  'ceftriaxona-neumonia-hospitalizada':
      'Interfiere con la construcción de la pared bacteriana y aporta cobertura frente a bacterias frecuentes; el esquema puede requerir otros antibióticos.',
  'ceftriaxona-meningitis':
      'Interfiere con la pared bacteriana y alcanza niveles útiles en el sistema nervioso durante la inflamación; suele combinarse según el protocolo.',
  'ceftriaxona-pielonefritis-grave':
      'Interfiere con la pared bacteriana y permite tratar bacterias sensibles en una infección renal grave; luego se ajusta según cultivos.',
  'ceftriaxona-metronidazol-intraabdominal':
      'Ceftriaxona cubre varias bacterias y metronidazol añade cobertura para anaerobios; juntos amplían el espectro del esquema.',
  'ceftriaxona-artritis-septica':
      'Interfiere con la pared bacteriana y puede cubrir bacterias sensibles mientras se identifican el germen y el tratamiento definitivo.',
  'amoxicilina-clavulanato-mordedura':
      'La amoxicilina daña la pared bacteriana y el clavulanato protege al antibiótico de algunas defensas bacterianas; cubre varios gérmenes de mordeduras.',
  'amoxiclav-mordedura-humana':
      'La amoxicilina ataca la pared bacteriana y el clavulanato bloquea algunas enzimas de resistencia; juntos cubren varios gérmenes de la mordedura.',
  'amoxiclav-infeccion-odontogenica':
      'La amoxicilina daña la pared bacteriana y el clavulanato bloquea algunas resistencias; el control del foco dental sigue siendo clave.',
  'amoxiclav-epoc-ambulatoria':
      'Ataca bacterias sensibles y el clavulanato bloquea algunas enzimas de resistencia; solo ayuda si la exacerbación requiere antibiótico.',
  'amoxiclav-nac-comorbilidades':
      'La amoxicilina ataca la pared bacteriana y el clavulanato bloquea algunas resistencias; el esquema puede necesitar cobertura adicional.',
  'paracetamol-dolor-leve-moderado':
      'El paracetamol reduce señales de dolor y fiebre; no desinflama como un antiinflamatorio.',
  'ketorolaco-colico-renal':
      'Al frenar prostaglandinas, reduce inflamación y dolor del cólico; se evita o ajusta según riñón, sangrado y otros riesgos.',
  'opioides-dolor-agudo-severo':
      'Morfina y fentanilo activan receptores opioides y disminuyen la percepción del dolor intenso; son alternativas, no una combinación automática.',
  'antiemeticos-urgencia-adulto':
      'Ondansetrón bloquea señales serotoninérgicas del vómito; metoclopramida bloquea dopamina y también favorece el vaciamiento gástrico. Se elige según el caso.',
  'dextrosa-hipoglicemia-con-acceso-iv':
      'La dextrosa aporta glucosa directamente a la sangre cuando la hipoglicemia es grave y la persona no puede ingerirla con seguridad.',
  'glucagon-hipoglicemia-sin-acceso-iv':
      'El glucagón le pide al hígado liberar glucosa; sirve cuando no se puede dar glucosa por boca ni hay acceso IV, aunque puede rendir menos con reservas bajas.',
  'anticoagulantes-orales-directos-fa':
      'Apixabán y rivaroxabán reducen la formación de coágulos y el riesgo de embolia en personas seleccionadas con FA; no frenan la frecuencia ni revierten el ritmo.',
  'control-frecuencia-fa-sin-preexcitacion':
      'Metoprolol y diltiazem enlentecen la conducción por el nodo AV y pueden reducir la frecuencia en FA convencional estable; no se usan en FA preexcitada.',
  'control-frecuencia-fa-verapamilo':
      'El verapamilo frena la conducción por el nodo AV y puede reducir la frecuencia en una FA convencional estable; se evita en preexcitación y disfunción sistólica importante.',
  'tv-monomorfa-qrs-ancho-opciones-estable':
      'La procainamida y la amiodarona modifican la actividad eléctrica ventricular y pueden usarse en ciertas TV monomorfas estables; con inestabilidad se prioriza cardioversión.',
  'procainamida-fa-preexcitada-estable':
      'La procainamida enlentece la conducción por la vía accesoria y puede ayudar a terminar la FA preexcitada si la persona está estable; si está inestable, cardioversión eléctrica.',
  'evitar-bloqueadores-av-fa-preexcitada':
      'Al bloquear el nodo AV, estos fármacos pueden favorecer que más impulsos pasen por la vía accesoria y desencadenen fibrilación ventricular.',
  'prednisona-exacerbacion-asma-adulto':
      'La prednisona baja la inflamación de los bronquios en exacerbaciones que no son leves; el broncodilatador sigue siendo el alivio inmediato.',
  'prednisona-exacerbacion-epoc-adulto':
      'La prednisona reduce la inflamación de una exacerbación de EPOC y puede ayudar a la recuperación; no reemplaza broncodilatadores ni tratar la causa.',
  'metilprednisolona-exacerbacion-sin-via-oral':
      'La metilprednisolona baja inflamación bronquial; la vía IV se reserva para cuando la vía oral no es viable.',
  'furosemida-edema-pulmonar-congestion':
      'La furosemida aumenta la eliminación de sal y agua y ayuda a descongestionar cuando existe sobrecarga de volumen.',
  'clorfenamina-sintomas-cutaneos-anafilaxia-adjunto':
      'La clorfenamina puede aliviar prurito y urticaria, pero no trata la obstrucción respiratoria ni el shock y nunca sustituye la adrenalina.',
};

const Map<String, String> _doseRationales = {
  'adrenalina':
      'La adrenalina apoya la presión y ayuda a abrir bronquios y reducir hinchazón.',
  'noradrenalina':
      'La noradrenalina contrae los vasos y ayuda a sostener la presión.',
  'aas': 'La aspirina reduce la formación de coágulos al frenar las plaquetas.',
  'nitroglicerina':
      'La nitroglicerina relaja los vasos y reduce el trabajo del corazón.',
  'amiodarona':
      'La amiodarona ayuda a estabilizar la actividad eléctrica del corazón.',
  'adenosina':
      'La adenosina frena brevemente el nodo AV y puede interrumpir ciertas taquicardias.',
  'atropina':
      'La atropina bloquea señales que frenan el corazón y puede subir la frecuencia.',
  'dopamina':
      'La dopamina puede aumentar la frecuencia y la fuerza del corazón, además de sostener la presión; se titula con monitorización.',
  'salbutamol':
      'El salbutamol relaja los bronquios; también puede mover potasio hacia las células.',
  'ipratropio':
      'El ipratropio bloquea señales que estrechan los bronquios y suma broncodilatación.',
  'magnesio':
      'El magnesio estabiliza la actividad nerviosa o eléctrica según la indicación.',
  'midazolam':
      'El midazolam aumenta la inhibición cerebral y puede detener convulsiones.',
  'levetiracetam':
      'El levetiracetam reduce la actividad eléctrica excesiva de las neuronas.',
  'ketamina':
      'La ketamina produce disociación y analgesia al reducir señales excitadoras del cerebro.',
  'naloxona':
      'La naloxona desplaza opioides de sus receptores y puede recuperar la respiración.',
  'nac':
      'La N-acetilcisteína repone glutatión y ayuda al hígado a neutralizar metabolitos tóxicos.',
  'bicarbonato':
      'El bicarbonato aporta base; en algunas intoxicaciones también contrarresta el bloqueo de canales de sodio.',
  'calcio':
      'El calcio estabiliza temporalmente el corazón frente al potasio alto; no lo elimina.',
  'insulina':
      'La insulina ayuda a utilizar glucosa y, en hiperkalemia, desplaza potasio hacia las células.',
  'ceftriaxona':
      'La ceftriaxona interfiere con la pared bacteriana y combate bacterias sensibles.',
  'amoxiclav':
      'La amoxicilina ataca la pared bacteriana y el clavulanato bloquea algunas resistencias.',
  'procainamida':
      'La procainamida puede enlentecer la conducción por la vía accesoria en FA preexcitada estable; requiere monitorización continua.',
};
