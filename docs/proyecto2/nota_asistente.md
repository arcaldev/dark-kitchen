# Proyecto 2: asistente del comprador (CassyFood · 22121351)

## Enfoque elegido: híbrido

De los tres caminos que propone el curso (clasificador, modelo de lenguaje
pequeño afinado o híbrido), elegí el **híbrido**, con dos piezas entrenadas
fuera de la petición HTTP:

1. **Clasificador de intenciones**: TF-IDF de palabras (1-2) + TF-IDF de
   caracteres (2-5) + regresión logística, con scikit-learn. Los n-gramas de
   caracteres toleran faltas de ortografía ("termica", "ermetico", "pedidoo").
2. **Índice de recuperación (RAG ligero)** sobre un corpus propio de
   CassyFood: 8 documentos Markdown partidos por sección (`##`), 36
   fragmentos. Para preguntas de empaques, reglas, ventana de entrega, zona,
   cómo pedir o cuidado de la comida, el bot responde con el fragmento más
   parecido y cita la fuente; no redacta políticas que no estén escritas.

No afiné un modelo de lenguaje: en el laboratorio sería lento, y el
clasificador más la recuperación cubren las preguntas del comprador con
respuestas verificables.

| Pieza | Archivo |
|---|---|
| Dataset de intenciones (458 frases, 8 intenciones) | `dataset-darkkitchen/asistente/preguntas_comprador.csv` |
| Corpus de CassyFood | `dataset-darkkitchen/asistente/corpus/*.md` |
| Preguntas para evaluar la recuperación | `dataset-darkkitchen/asistente/preguntas_recuperacion.csv` |
| Entrenamiento | `dataset-darkkitchen/asistente/entrenar_asistente.py` |
| Métricas | `dataset-darkkitchen/asistente/metricas_asistente.txt` |
| Artefactos | `cocina/empaques/modelo/modelo_asistente.joblib` y `corpus_asistente.joblib` |

**Métricas** (al ejecutar el script):
- exactitud del clasificador con el 25 % de prueba estratificado: **0.75**;
- recuperación top-1 del corpus (el fragmento devuelto es del documento correcto): **26/26**.

El clasificador final se reentrena con todas las frases antes de guardarse.

```powershell
cd dataset-darkkitchen\asistente
python entrenar_asistente.py   # → ..\..\cocina\empaques\modelo\modelo_asistente.joblib y corpus_asistente.joblib
```

### Intenciones
| Intención | Qué hace el backend |
|---|---|
| `saludo`, `agradecimiento` | Respuesta de cortesía y sugerencias. |
| `rastreo_folio` | Extrae el folio (8 hex) y consulta el `Pedido` real en SQLite: estado, empaque, traslado, ventana y destino. |
| `pregunta_empaque` | Explica la decisión **ya guardada** del pedido: lo que prefería el modelo, la regla que lo corrigió, la indicación y el costo del empaque (y si la cocina eligió otro empaque permitido). Sin folio, explica los empaques con el corpus. |
| `recomendar_empaque` | **No decide.** Remite al recomendador (botones *Pedir …* / *Ver el menú*) y, como orientación, cita una regla del corpus. |
| `buscar_producto` | Extrae tipo de platillo, características (frío, caliente, crujiente) y precio del texto y consulta el catálogo. |
| `informacion` | Recuperación sobre el corpus; si nada es parecido, dice que no tiene el dato. |
| `fuera_dominio` | Redirige al dominio de CassyFood. |
| `no_entendido` | Se usa cuando la confianza baja de 0.30: pide aclarar en lugar de adivinar. |

## Por qué el asistente no inventa la decisión del recomendador

- **Responsabilidades separadas.** El empaque (bolsa kraft, caja térmica,
  hermético sellado o kit dual) sale solo de `recomendador.py` (árbol
  `.joblib`) + `reglas.py`, con las 11 entradas completas del pedido:
  distancia, peso, temperatura, líquido, crujiente, frío/caliente, hora. El
  asistente recibe una frase y no tiene esos datos, así que cualquier empaque
  que diera sería inventado.
- **Pregunta por un pedido existente.** Lee el `Pedido` guardado (empaque,
  `preferido_por_modelo`, `descartados[].razon`, plan) y lo explica. No
  recalcula nada (las pruebas lo comprueban con un `mock` del recomendador).
- **Pregunta por un pedido nuevo.** La intención `recomendar_empaque` responde
  que la decisión la toma el recomendador y devuelve acciones para abrir el
  flujo de pedido en la app (`pedir_platillo`, `ver_catalogo`).
- **No adivina.** Con poca confianza pide aclarar (`no_entendido`). Si el
  corpus no tiene el dato, lo dice en lugar de inventarlo. Con un folio que no
  existe (o una simulación de la cocina), responde que no lo encontró.

## Flujo
```
Flutter (AsistenteScreen) --POST /empaques/api/asistente/--> views.asistente
   └─ ApiService.preguntarAsistente         └─ obtener_asistente() (lru_cache: carga 2 .joblib)
                                              └─ InterpreteSklearn → intención
                                              └─ manejador de la intención
                                                   ├─ RepositorioCocina (Pedido / Platillo en SQLite)
                                                   ├─ BuscadorCorpus (fragmentos + fuente)
                                                   └─ acciones → pantallas de la app
                                              └─ ConsultaAsistente (bitácora en el admin)
   ← JSON {intencion, intencion_modelo, confianza, respuesta, folio, pedido,
           platillos, fuentes, acciones, sugerencias}
```

En la app, cada respuesta muestra la intención y la confianza bajo la burbuja
(«RASTREO DE FOLIO · 90 %»), la fuente, la tarjeta del pedido, los platillos
tocables, las acciones y las sugerencias. La conversación vive en
`ChatProvider` y manda el último folio como `folio_contexto`.

## Mejora continua
Cada pregunta queda en *Consultas al asistente* (admin), con la intención
elegida y la que dio el modelo. Las frases mal clasificadas se agregan a
`preguntas_comprador.csv` y se vuelve a ejecutar el entrenamiento.

## Capturas
Ver [capturas_proyecto2.md](capturas_proyecto2.md).
