# Qué deja listo el Proyecto 1 para el asistente (Proyecto 2)

> **Ya implementado.** Este documento fue el plan escrito al cerrar el Proyecto 1. Lo que se
> construyó (con nombres de intenciones finales y endpoint) está en
> [nota_asistente.md](nota_asistente.md).

El Proyecto 2 agrega un **asistente del comprador** entrenado (clasificador de intenciones,
`modelo_asistente.joblib`). El Proyecto 1 ya deja los datos, estados y endpoints que ese
asistente va a **leer**; la pestaña «Ayuda» de la app (burbujas de chat ya diseñadas) es donde vivirá el asistente.

## Intenciones propuestas

| Intención | Pregunta de ejemplo | De dónde sale la respuesta |
|-----------|---------------------|----------------------------|
| `saludo` / `despedida` | «Hola», «gracias, bye» | Texto fijo |
| `consultar_folio` | «¿Cómo va mi pedido A1A244D1?» | `GET /empaques/api/pedidos/<folio>/` → `estado`: `pendiente` → «esperando aceptación de la cocina»; `enviado` → empaque y ventana |
| `seguimiento` | «¿Ya salió mi comida?» | Igual que `consultar_folio` (pide el folio si no viene en el mensaje); usa `enviado_en` |
| `ventana_entrega` | «¿A qué hora llega?» | `recomendacion.plan.ventana.texto` (y `advertencia`) del pedido |
| `distancia` | «¿Qué tan lejos está la cocina?» | `distancia_km` del pedido (la calculó el servidor desde las coordenadas) y `GET /empaques/api/cocina/` |
| `por_que_empaque` | «¿Por qué me salió caja térmica?» | `recomendacion.motivo`, `corregido_por_reglas` y `descartados[].razon` del pedido |
| `que_es_empaque` | «¿Qué es el kit dual?» | `GET /empaques/api/empaques/` (`descripcion`, km máximos, minutos de calidad, peso y líquido) |
| `consultar_platillo` | «¿El ramen pica?», «¿qué es vegetariano?» | `GET /empaques/api/platillos/?q=` → `descripcion` (ingredientes, picante, vegetariano), precio y disponibilidad |
| `como_pedir` | «¿Cómo hago un pedido?» | Texto fijo: Catálogo → platillo → Ordenar → folio |
| `fuera_de_dominio` | «¿Quién ganó el partido?» | Rechazo cortés + qué sí puede responder |

## Regla de oro: el asistente no decide el empaque

- El asistente **no ejecuta** el recomendador ni llama a `POST /empaques/api/recomendar/`.
  Solo lee lo que ya quedó guardado en el pedido (`empaque`, `motivo`, `descartados`, `plan`).
- Si el pedido está `pendiente`, responde que el empaque **aún no se asigna** y que la
  cocina lo decidirá al aceptarlo. Nunca «adivina» un empaque.
- La decisión de dominio sigue siendo del modelo `.joblib` + `reglas.py`, a través del
  administrador. Así el asistente no puede contradecir a las reglas.

## Lo que ya existe en el Proyecto 1

- Datos: `Platillo.descripcion` con ingredientes, picante y vegetariano
  (`cocina/empaques/fixtures/catalogo.json`); `Pedido` con `folio`, `estado`
  (`pendiente`/`enviado`/`simulacion`), dirección con coordenadas, `distancia_km`,
  `enviado_en` y la recomendación guardada; `Cocina` con la ubicación de salida (fija en el ITM Morelia).
- Endpoints que usará: `GET api/pedidos/<folio>/`, `GET api/platillos/?q=`,
  `GET api/platillos/<id>/`, `GET api/empaques/`, `GET api/cocina/`.
- Cliente: `ApiService` como único punto de red (se le agrega un método `preguntar()`), y
  `screens/cliente/chat_screen.dart` ya tiene burbujas, hora y barra de envío con el mismo
  sistema de diseño; hoy responde un texto fijo y vive solo en memoria.

## Lo que falta (Proyecto 2)

1. Dataset propio de preguntas del comprador con su intención (`texto,intencion`), con varias
   redacciones por intención, mensajes con y sin folio y fuera de dominio.
2. `entrenar_asistente.py`: TF-IDF + regresión logística, split estratificado, métrica de
   prueba (exactitud y `classification_report`), guardar `modelo_asistente.joblib`. Fuera de
   la petición HTTP.
3. Endpoint `POST /empaques/api/asistente/` que cargue el modelo (con `lru_cache`), extraiga el
   folio con una regex, consulte los datos y responda JSON con al menos `intencion` y
   `respuesta` (un Adapter traduce la salida del modelo a ese formato).
4. Conectar `chat_screen.dart` al endpoint (estado «escribiendo…» y errores de red).
