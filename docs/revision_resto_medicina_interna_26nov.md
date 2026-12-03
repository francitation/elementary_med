# Revisión inicial: Resto de Medicina Interna

El documento `Medicina_Interna_Resto_Guevara.docx` contiene recopilaciones de distintas secciones. Se localizaron 1.758 fichas de la app con una referencia a ese documento; no se debe confundir esta cifra con las 1.753 preguntas anunciadas por el propio documento, pues las fichas pueden consolidar varias referencias.

## Cotejo efectuado

Se analizaron 1.155 referencias al libro original de Medicina Interna. En 1.082 se obtuvo una correspondencia automática fuerte entre el enunciado y el texto de la respuesta correcta; eso no verifica por sí solo todas las alternativas ni imágenes. Las 73 restantes requieren interpretación manual: hay referencias múltiples, numeraciones que no se pudieron resolver automáticamente y tablas o alternativas en formatos difíciles de extraer. Una coincidencia de letra no se tomó como prueba cuando los enunciados o alternativas diferían.

Se examinó automáticamente otro grupo de 660 fichas con referencias al PDF Guevara 100 %. En 628 se recuperó texto de respuesta y en 621 el texto comienza por la respuesta guardada. Es un filtro inicial, no una revisión completa: puede capturar texto de una pregunta contigua y no confirma enunciados ni alternativas íntegras. Se necesita revisión manual de excepciones y contexto. Los grupos del libro y PDF pueden solaparse.

## Correcciones aplicadas

- CL-1318: peso de 20 kg en el enunciado y alternativas.
- CL-3011: dato de 20 mm Hg en alternativa correcta.
- CL-3608: se recuperó TSH en las alternativas.
- CL-5623: se recuperaron los datos posbroncodilatador de las cinco alternativas.
- CL-4971, CL-5136, CL-5143, CL-5183 y CL-4536: tenían alternativas de otra pregunta. Se recuperaron las alternativas y claves de la pauta del libro.
- CL-2644: se completó la alternativa sobre la presión arterial.
- CL-4941 y CL-4951: se recuperaron, respectivamente, la temperatura y la referencia a la presión arterial.
- CL-2756, CL-5684 y CL-5693: se retiró texto residual de las alternativas correctas, cotejando el PDF.
- CL-5493: se recuperó un enunciado que había quedado reducido a «es:» (PDF Guevara, páginas 19–20).
- CL-5347, CL-5428, CL-5436 y CL-5598: se recuperaron resultados de gases arteriales, espirometrías y hemoglucotest omitidos.
- CL-4917: se recuperó la pregunta final del caso.
- CL-3549: se recuperó el dato de pérdida de 10 kg.
- CL-5634: se recuperaron sensibilidad, especificidad y prevalencia.

Estas correcciones reproducen las fuentes; no equivalen a una actualización clínica de todas las pautas históricas. Los archivos de revisión generados son `build_today/auditoria_resto_medicina.json` y `build_today/auditoria_resto_pdf.json`.

## Pendiente

El cotejo completo de los enunciados, las alternativas, las imágenes y las respuestas de las 1.758 fichas no está terminado. Deben examinarse las excepciones y comprobarse las referencias originales antes de declarar fiable todo el banco. Las preguntas cuya información falte o cuya clave no pueda confirmarse deben permanecer fuera de las sesiones hasta su resolución.
