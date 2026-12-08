# Análisis de patrones — web (Django) y móvil (Flutter)

Rutas relativas a `dark-kitchen/`. Cada patrón apunta al archivo donde está y al
problema que evita en **este** código.

## Backend (Django, monolito `cocina/`)

| Patrón | Dónde | Qué inconveniente evita |
|--------|-------|-------------------------|
| **Strategy** | `cocina/empaques/empaques_estrategia.py`: ABC `Empaque.planear(pedido)` y las clases `BolsaKraft`, `CajaTermica`, `HermeticoSellado`, `KitDual` | Cada empaque arma su propio plan (indicación, costo, margen de la ventana). `CajaTermica` agrega «abrir la ventila» si es crujiente y `KitDual` cambia la indicación según el pedido (mezcla, solo frío, líquido con crujiente). Sin Strategy, `views.recomendar` y `views.enviar_pedido` tendrían un `if/elif` por empaque que crecería con cada empaque nuevo. |
| **Template Method** (complemento del Strategy) | `Empaque._armar_plan()` en el mismo archivo | El cálculo común (minutos de traslado a partir de los km, ventana `HH:MM`, advertencia de autonomía) vive una sola vez; las subclases solo deciden la indicación. Evita copiar la fórmula de la ventana en cuatro clases. |
| **Factory** | `crear_empaque(nombre)` + dict `EMPAQUES` (`empaques_estrategia.py`); `obtener_recomendador(clave)` + dict `MODELOS` (`recomendador.py`) | La vista pide un objeto por su nombre (el que devolvió el modelo) sin importar clases concretas. Agregar un empaque o un modelo es una entrada más en el diccionario. |
| **Adapter** | `cocina/empaques/recomendador.py`: `RecomendadorSklearn` implementa la interfaz `RecomendadorIA` (`sugerir`, `explicar`) | scikit-learn habla en `DataFrame`, `predict_proba` y `classes_`; la app habla en `dict` → `ResultadoRecomendacion`. Si mañana el modelo es otro (red neuronal, servicio externo), solo cambia el adaptador, no la vista ni las reglas. |
| **Caché / Singleton por clave** | `@lru_cache(maxsize=8)` sobre `obtener_recomendador` (`recomendador.py`) | `joblib.load` se ejecuta una vez por proceso y por modelo, no en cada petición HTTP. Por eso hay que reiniciar `runserver` tras reentrenar. |
| **DTO** | `@dataclass Sugerencia` y `ResultadoRecomendacion` (`recomendador.py`), con `a_dict()`; `Platillo.a_dict()` y `Pedido.a_dict()` (`models.py`) | La forma de los datos que viajan entre capas está declarada en un solo sitio. La vista no arma diccionarios a mano campo por campo, y el JSON del POST, el guardado en `Pedido` y el GET por folio usan los mismos nombres. |
| **Reglas de negocio como especificación** | `cocina/empaques/reglas.py`: `LIMITES` (km, minutos de calidad, peso y líquido por empaque), `razon_imposible()`, `es_posible()` | No es Strategy (no se intercambia): es una lista de condiciones que el recomendador consulta. Separarla del modelo evita que el modelo «decida» algo que el negocio prohíbe y permite probar cada regla sola (`ReglasTests`). `describir_empaques()` une `EMPAQUES` y `LIMITES`, así que los datos de un empaque no se duplican. |
| **Front Controller** | `cocina/cocina/urls.py` (raíz: `admin/`, `empaques/` y redirección de `/`) → `cocina/empaques/urls.py` | Toda petición entra por el `WSGIHandler` de Django y un único resolvedor de URLs la reparte. Los *middleware* (CORS con `corsheaders`, sesiones, seguridad; en `settings.py`) se aplican en un solo punto y no en cada vista. |
| **MTV (MVC de Django)** | Modelo: `models.py` (`Platillo`, `Pedido`, `Cocina`). Vista/controlador: `views.py`. Template: `templates/empaques/recomendar.html`. En la API la «vista» es el JSON (`responder()`) | La vista no sabe de HTML ni de SQL; el modelo no sabe de HTTP. El mismo backend atiende el formulario HTML y la app Flutter. |
| **Repository** | Django ORM: `Pedido.objects`, `Platillo.objects` en `views.py` | El *Manager* de Django ya es un repositorio: las vistas piden `filter(folio=...)` sin escribir SQL y el motor (SQLite hoy, PostgreSQL después) se cambia en `settings.py`. No hice una clase `PedidoRepository` aparte porque solo envolvería al ORM sin quitar acoplamiento. |
| **Fuente única de la distancia** | `Cocina` (una sola fila, `Cocina.actual()`) y `distancia_haversine_km()` en `models.py`; `views.crear_pedido` y `views.entradas_de_pedido` | El cliente manda coordenadas, nunca kilómetros: el servidor mide la distancia desde la cocina, rechaza con `400` lo que pase de 15 km y la guarda en el pedido. `entradas_de_pedido` arma los 11 campos con lo guardado (platillo, cantidad, hora y distancia) para la vista previa y el envío; `recomendar/` ya no acepta folio. Así nadie puede «acercar» un pedido para que le toque un empaque más barato, y la cocina queda fija en el ITM Morelia (`GET api/cocina/` es de solo lectura y el admin no permite editarla). |
| **Actualización condicional (concurrencia)** | `views.enviar_pedido`: `Pedido.objects.filter(pk=..., estado="pendiente").update(...)` | Si dos administradores envían el mismo folio a la vez, solo uno lo actualiza; el otro recibe `409`. Evita enviar dos veces el mismo pedido. |

**No aplican todavía:** *Gateway / BFF* y microservicios (el proyecto pide que el
recomendador viva en el monolito; van en el Proyecto 3). *Observer* en el backend (no hay
señales ni eventos: el cambio de estado es una sola operación síncrona).

## Cliente (Flutter, `app_darkkitchen/lib/`)

| Patrón / decisión | Dónde | Qué inconveniente evita |
|-------------------|-------|-------------------------|
| **Repository** | `services/api_service.dart` (`ApiService`) | Es el **único** archivo que importa `http`, conoce las rutas `/empaques/api/...` (platillos, pedidos, recomendar, cocina, empaques) y traduce errores (`SocketException`, `TimeoutException` de 10 s, `ClientException`, y el campo `error` de los 400/404/409) a `ApiException` con un mensaje legible. Las pantallas piden `obtenerPedido(folio)` y reciben un `Pedido`. Se prueba con `MockClient` (`test/modelos_test.dart`). |
| **Adapter / Facade de ubicación** | `services/ubicacion_service.dart` (`UbicacionService`) | Fachada de la app para ubicar direcciones: `buscar()` (texto → coordenadas) y `direccionDe()` (coordenadas → calle), ambas sobre `ApiService`. Del lado del servidor, `empaques/geocodificador.py` es el Adapter que habla con Nominatim (OpenStreetMap) y acota la búsqueda a Morelia. No usa GPS ni plugins de plataforma, así web y Android se comportan igual. La pantalla de dirección no sabe de plugins ni de plataformas. |
| **DTO / mapeo JSON** | `models/platillo.dart`, `models/pedido.dart`, `models/recomendacion.dart`, `models/cocina.dart` (`fromJson`) | La UI trabaja con tipos (`PlanEmpaque.ventana.texto`, `Pedido.distanciaKm`) en lugar de `json['plan']['ventana']['texto']`. `Recomendacion.fromJson` acepta las dos formas del backend (respuesta del POST con `proceso` y lo guardado en el GET por folio). |
| **Separación cliente/servidor** | Todo el cliente | La app solo consume JSON: el `.joblib`, las reglas, la distancia oficial y la ventana viven en Django. La app calcula haversine solo como **vista previa** en el mapa (`distanciaKm()`, misma fórmula); el valor que cuenta es el del servidor. |
| **Manejo de estado con provider (Observer)** | `main.dart` (`MultiProvider`), `config.dart` (`ConfiguracionProvider`), `providers/modo_provider.dart` (`ModoProvider`: modo y pestaña activa) | `ChangeNotifier` + `notifyListeners` es un Observer: el avatar cambia el modo y `PrincipalScreen` se reconstruye sola. La confirmación del pedido hace `irA(1)` para abrir *Mis órdenes* sin pasarse callbacks. `ConfiguracionProvider` guarda la URL con `shared_preferences`. |
| **Inyección de dependencias** | `ProxyProvider<ConfiguracionProvider, ApiService>` y `ProxyProvider<ApiService, UbicacionService>` en `main.dart` | Las pantallas hacen `context.read<ApiService>()` / `context.read<UbicacionService>()`; cuando cambia la URL en Ajustes se crea un repositorio nuevo y nadie más se entera. |
| **Sistema de diseño (tokens + componentes)** | `tema/tema.dart` (`Paleta`, `Radios`, `sombraSuave`, `temaClaro()` con Sen; blancos, grises y negro con acento azul puntual) y `widgets/ui.dart` (`BotonPrincipal`, `BotonCircular`, `Encabezado`, `Tarjeta`, `Pildora`, `EtiquetaCampo`, `SelectorCantidad`, `Aviso`…) | Colores, radios, campos rellenos y botones salen de un solo lugar. Ninguna pantalla escribe un color suelto ni un `AppBar` genérico, así la app se ve consistente y cambiar el acento azul es tocar una constante. `Marcador` (chip_empaque.dart) es el único marcador de texto: empaques y estados usan el mismo color y solo cambia el texto. La barra inferior tiene tres pestañas iguales, sin botón flotante. |
| **Estado local con `setState` (decisión documentada)** | Campos y centro del mapa en `cliente/direccion_screen.dart`; filtros del catálogo; controladores de los campos de texto en `formulario_recomendacion_screen.dart`; `Future` de cada pantalla con `FutureBuilder` | Ese estado solo le importa a una pantalla. Subirlo a un provider agregaría código sin beneficio. `FutureBuilder` da los estados de carga / error / datos (`widgets/estado_vista.dart`) en todas las pantallas que leen del servidor. |
| **Composición de UI** | `widgets/`: `TarjetaPlatillo`, `TarjetaPedido` (con `PildoraEstado`), `FilasVentana` y `FilaDato` (resúmenes en forma de lista, sin tarjetas anidadas), `ListaProceso`, `VistaRecomendacion`, `ChipEmpaque`, `mapa.dart` (`MapaTrayecto`, pines, capa OSM) | Pantallas armadas con piezas chicas. `VistaRecomendacion` se reutiliza en `admin/resultado_screen.dart` y en `detalle_pedido_screen.dart`; `MapaTrayecto` en la confirmación y en el detalle del pedido. |
| **Navegación** | `screens/principal_screen.dart` y las pantallas | Barra inferior blanca con tres pestañas iguales (sin botón flotante); el encabezado es solo el título de la pestaña: cliente (CassyFood · **Pedidos** · Ayuda) y administrador (Pedidos · **Recomendador** · Detalles negocio). Dentro se usa la pila de `Navigator` (catálogo → detalle → dirección → confirmación). Al crear el pedido se usa `pushAndRemoveUntil` y al enviar uno `pushReplacement`, para que «atrás» no regrese a un formulario ya enviado. Los listados se recargan al volver (`await push` + `_cargar()`). |
| **MVC (a grandes rasgos)** | Modelo: `models/`. Vista: `screens/` + `widgets/`. Controlador: providers + `ApiService` + `UbicacionService` | Las pantallas no parsean JSON ni hablan HTTP ni con el geocodificador; los modelos no saben de widgets. |
| **Pantalla compartida por rol** | `screens/detalle_pedido_screen.dart` | Una sola pantalla de consulta por folio: lee `ModoProvider` y muestra al cliente el mapa, el estado y la ventana, y al administrador el botón «Ver recomendación» o la recomendación completa. Evita dos pantallas casi iguales. |

**No aplican:** Singleton explícito en Flutter (los providers ya dan una instancia por árbol);
BLoC/Riverpod (para dos `ChangeNotifier` sería sobrediseño).

---

# Proyecto 2: patrones que agrega el asistente

El asistente vive en el mismo monolito (`cocina/empaques/`) y en la misma app. Detalle del
enfoque híbrido, dataset, corpus y métricas: [proyecto2/nota_asistente.md](proyecto2/nota_asistente.md).

## Backend

| Patrón | Dónde | Qué inconveniente evita |
|--------|-------|-------------------------|
| **Adapter** (dos) | `cocina/empaques/asistente.py`: `InterpreteSklearn.interpretar()` → `Interpretacion(intencion, confianza, alternativas)`; `BuscadorCorpus.buscar()` → lista de `Fragmento(documento, titulo, texto, similitud)` | El Pipeline de scikit-learn habla en `predict_proba`/`classes_` y el índice en matrices TF-IDF; el resto del asistente solo ve dataclasses con nombres del dominio. Si mañana el modelo es un LM chico o un índice vectorial, cambia el adaptador y nada más. Es el mismo papel que `RecomendadorSklearn` tiene para el árbol. |
| **Strategy (tabla de manejadores)** | `Asistente.MANEJADORES`: un método por intención (`_rastreo_folio`, `_pregunta_empaque`, `_informacion`…) | Sin la tabla, `responder()` sería un `if/elif` de 9 ramas. Agregar una intención es entrenarla y sumar una entrada. |
| **Repository de solo lectura** | `cocina/empaques/repositorio.py` → `RepositorioCocina` (`pedido_por_folio`, `buscar_platillos`, `platillos_destacados`); la vista lo inyecta | `asistente.py` no importa modelos de Django, `recomendador.py` ni `reglas.py`: **no puede** ejecutar el recomendador ni escribir en la base. En pruebas se le puede pasar un repositorio falso. |
| **Caché / Singleton por proceso** | `@lru_cache(maxsize=1)` en `obtener_asistente()` | Los dos `.joblib` se cargan una vez por proceso, igual que el recomendador. Hay que reiniciar `runserver` tras reentrenar. |
| **DTO** | `RespuestaAsistente` (dataclass): `intencion`, `intencion_modelo`, `confianza`, `respuesta`, `folio`, `pedido` (resumen), `platillos`, `fuentes`, `acciones`, `sugerencias` | La forma de la respuesta está en un solo lugar (`a_dict()`); la app sabe qué campos esperar. `fuentes` hace visible de dónde salió la respuesta (pedido, catálogo o un documento del corpus). |
| **Bitácora** | Modelo `ConsultaAsistente` + su admin | Cada pregunta queda con la intención elegida y la del modelo: así se ven los errores del clasificador y se alimenta el dataset con frases reales. |
| **Front Controller** (sin cambios) | `cocina/cocina/urls.py` → `empaques/urls.py` → `path("api/asistente/", views.asistente)` | El asistente entra por el mismo resolvedor y los mismos *middleware* (CORS) que el resto. La vista es delgada: valida, llama al asistente, guarda la bitácora y responde. |

## Cliente Flutter

| Patrón / decisión | Dónde | Qué inconveniente evita |
|-------------------|-------|-------------------------|
| **Repository** (ampliado) | `services/api_service.dart` → `preguntarAsistente(mensaje, {folioContexto})` | El chat no conoce la URL ni el JSON; reusa los timeouts y la traducción de errores a `ApiException`. |
| **DTO** | `models/asistente.dart` (`RespuestaAsistente`, `PedidoResumen`, `FuenteAsistente`, `AccionAsistente`, `MensajeChat`) | Reusa `Platillo.fromJson`; `etiquetaIntencion` traduce la intención para la etiqueta bajo la burbuja. |
| **Observer / estado elevado** | `providers/chat_provider.dart` (`ChatProvider`, registrado en `main.dart`) | `PrincipalScreen` reconstruye la pestaña cada vez que se elige, así que un `State` local perdería la conversación. En el provider sobrevive y guarda el **último folio** para mandarlo como `folio_contexto`. |
| **Composición de UI** | `screens/cliente/asistente_screen.dart`: `_Bienvenida`, `_BurbujaAsistente`, `_TarjetaPedido`, `_FilaPlatillo`, `_BurbujaError`, `_Escribiendo`; reusa `Pildora`, `BotonTexto`, `AvatarPlatillo` y `Paleta` | El chat usa el mismo sistema de diseño que el resto. |
| **Navegación como integración** | `_ejecutar()` en `asistente_screen.dart` | `ver_folio` abre `DetallePedidoScreen`, `abrir_pedidos` y `ver_catalogo` cambian de pestaña con `ModoProvider.irA`, `pedir_platillo` abre `DetallePlatilloScreen`. El bot no duplica pantallas: lleva a las existentes. |

## Separación cliente / servidor

`modelo_asistente.joblib` y `corpus_asistente.joblib` **no viajan a Flutter**: están en
`cocina/empaques/modelo/` y solo los carga Django. La app manda texto y recibe JSON. Por eso:

- Reentrenar el bot o editar el corpus no requiere publicar otra versión de la app.
- La app no necesita scikit-learn ni el dataset, y el APK no crece.
- El bot consulta la base en el servidor; meter un modelo o un dump de la base en el APK
  expondría pedidos de otros clientes.

## Qué cambió en el cliente frente al backend

| | Cliente (Flutter) | Backend (Django) |
|---|---|---|
| Nuevo | `AsistenteScreen`, `ChatProvider`, `models/asistente.dart`, `ApiService.preguntarAsistente` | Endpoint `POST api/asistente/`, `asistente.py`, `repositorio.py`, `ConsultaAsistente`, `modelo_asistente.joblib`, `corpus_asistente.joblib` |
| Estados | Bienvenida con sugerencias, «Escribiendo…», error de red con *Reintentar*, *Nueva conversación* | Carga perezosa de los `.joblib`, `400` con JSON inválido o mensaje vacío/largo, `503` si faltan los `.joblib`, umbral de confianza (0.30 → `no_entendido`), umbral del corpus |
| Decide | Nada del dominio: solo dibuja y navega | La intención (modelo), el fragmento (corpus) y los datos (ORM). El empaque lo sigue decidiendo el recomendador |

## Recomendador frente a asistente

| | Recomendador (Proyecto 1) | Asistente (Proyecto 2) |
|---|---|---|
| Pregunta que resuelve | ¿En qué empaque sale este pedido y en qué ventana llega? | ¿Qué me está preguntando el comprador y qué dato del sistema lo responde? |
| Entrada | 11 campos numéricos/categóricos del pedido | Texto libre (+ último folio) |
| Modelo | `modelo_empaque.joblib` (árbol) + `reglas.py` | `modelo_asistente.joblib` (TF-IDF + regresión logística) + `corpus_asistente.joblib` (índice TF-IDF) |
| Quién lo usa | La cocina (administrador): `pedidos/<folio>/recomendacion/`, `enviar/`, `recomendar/` | El comprador: pestaña Ayuda → `api/asistente/` |
| Escribe en la base | Sí: guarda empaque, motivo, ranking, plan; cambia el estado | Solo la bitácora `ConsultaAsistente`; pedidos y catálogo los lee |
| Relación | Es la única fuente de la decisión de empaque | Lee esa decisión ya guardada o remite al recomendador; nunca la recalcula ni la inventa |

**No aplica todavía:** Gateway (el asistente vive en el monolito; separarlo como servicio queda
para el Proyecto 3).
