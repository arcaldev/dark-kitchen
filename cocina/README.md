# Cocina (dark kitchen) — recomendador de empaque en Django

Proyecto 1 de Tópicos Web y Móvil (matrícula 22121351, dominio *Dark kitchen / comida*).
Mismo esquema que `plataforma-entregas` de clase, pero el modelo no elige medio de
transporte: elige el **tipo de empaque** del pedido y, con él, la **ventana de entrega**.

formulario HTML o app Flutter → `POST /empaques/api/recomendar/` → adaptador + reglas →
estrategia del empaque → JSON con el proceso, el plan y el folio.

El modelo usa **11 campos** y el único dato del reparto es la **distancia en km** (sin
vehículo, tráfico ni clima). La distancia la calcula el servidor con haversine desde la
cocina (`Cocina`, editable) hasta las coordenadas del cliente. Solo se reparte hasta 15 km.

| Empaque | Para qué sirve | Conserva la temperatura hasta | Calidad | Peso máx. | Líquido máx. |
|---------|----------------|------------------|---------|-----------|--------------|
| `bolsa_kraft` | Pedidos ligeros y secos en trayectos cortos | 3 km | 18 min | 3 kg | 5 % |
| `caja_termica` | Comida caliente (pizza, alitas) en recorridos medianos | 10 km | 40 min | 8 kg | 20 % |
| `hermetico_sellado` | Caldos, ramen, salsas, bebidas | 7 km | 40 min | 6 kg | 100 % |
| `kit_dual` | Frío y caliente juntos (compartimentos separados) | 14 km | 55 min | 12 kg | 100 % |

Además, lo crujiente no va en hermético a más de 5 km (el vapor lo humedece) y una mezcla de
frío y caliente solo va en kit dual.

## Entorno

Windows (PowerShell), desde la carpeta `dark-kitchen/`:

```powershell
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r cocina\requirements.txt
```

Linux / macOS:

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r cocina/requirements.txt
```

## Base de datos y catálogo

```powershell
cd cocina
python manage.py migrate
python manage.py loaddata catalogo        # cocina (ITM Morelia) + 10 platillos (8 tipos)
python manage.py createsuperuser          # opcional, para ver el admin
```

## Correr el servidor

```powershell
python manage.py runserver 0.0.0.0:8000
```

- Formulario HTML: http://127.0.0.1:8000/empaques/
- Admin de Django: http://127.0.0.1:8000/admin/ (platillos, pedidos y cocina)

`0.0.0.0` hace que el servidor acepte conexiones del emulador y de un celular en la
misma red. `ALLOWED_HOSTS = ["*"]` y `django-cors-headers` (todo permitido) solo son
para desarrollo.

Prueba rápida con el ejemplo `pedido.json` (equivalente a `paquete.json` de clase):

```bash
curl -X POST http://127.0.0.1:8000/empaques/api/recomendar/ \
     -H "Content-Type: application/json" -d @pedido.json
```

En PowerShell usar `curl.exe` en lugar de `curl`.

## Pruebas

```powershell
python manage.py test empaques     # 65 pruebas: reglas, ventana, distancia, endpoints, errores y asistente
```

## Modelo

| id | Archivo | Qué es |
|----|---------|--------|
| `arbol` | `empaques/modelo/modelo_empaque.joblib` | Árbol de decisión (~20 KB) |
| asistente | `empaques/modelo/modelo_asistente.joblib` + `corpus_asistente.joblib` | Clasificador de intenciones TF-IDF + regresión logística, e índice TF-IDF del corpus (RAG ligero). Se entrenan con `dataset-darkkitchen/asistente/entrenar_asistente.py`; ver `docs/proyecto2/nota_asistente.md` |

Reentrenar (desde `dark-kitchen/dataset-darkkitchen/`):

```powershell
python generar_dataset.py                 # 3000 pedidos → pedidos_comida.csv
python entrenar_arbol.py --salida ..\cocina\empaques\modelo\modelo_empaque.joblib
```

`--salida` es opcional: por defecto ya guarda en `cocina/empaques/modelo/`. Después de
reentrenar hay que reiniciar `runserver` (el modelo se carga una sola vez con `lru_cache`).

## Endpoints

| Método | Ruta | Qué hace |
|--------|------|----------|
| GET  | `/empaques/` | Formulario HTML (como el de clase) |
| GET  | `/empaques/api/platillos/?q=` | Catálogo, con búsqueda por nombre |
| GET  | `/empaques/api/platillos/<id>/` | Detalle de un platillo (404 si no existe) |
| GET  | `/empaques/api/empaques/` | Los 4 empaques con descripción, límites (km, minutos, peso, líquido), margen e indicación |
| GET  | `/empaques/api/cocina/` | Ubicación de la cocina (fija en el ITM Morelia, solo lectura) y `radio_reparto_km` |
| GET  | `/empaques/api/direcciones/buscar/?q=` | Dirección escrita → `{calle, codigo_postal, latitud, longitud, distancia_km}` (OpenStreetMap, acotado a Morelia); 404 si no existe, 503 sin servicio |
| GET  | `/empaques/api/direcciones/inversa/?lat=&lng=` | Coordenadas → `{calle, codigo_postal, latitud, longitud}` |
| POST | `/empaques/api/pedidos/` | Pedido del cliente con coordenadas → `201` con folio, `distancia_km` y estado `pendiente` |
| GET  | `/empaques/api/pedidos/` | Órdenes (más recientes primero, sin `simulacion`) |
| GET  | `/empaques/api/pedidos/<folio>/` | Consulta por folio (404 si no existe) |
| GET  | `/empaques/api/pedidos/<folio>/recomendacion/` | Vista previa: recomienda con los datos del pedido, sin enviarlo; trae `opciones` |
| POST | `/empaques/api/pedidos/<folio>/enviar/` | Envía el pedido con `{"empaque": "..."}` (por defecto, el recomendado) |
| POST | `/empaques/api/recomendar/` | Simulación con los 11 campos tecleados (no toca pedidos) |
| POST | `/empaques/api/asistente/` | **Proyecto 2.** `{"mensaje": "...", "folio_contexto": "<opcional>"}` → `intencion`, `intencion_modelo`, `confianza`, `respuesta`, `folio`, `pedido` (resumen), `platillos`, `fuentes`, `acciones`, `sugerencias`. Solo lee pedidos y catálogo; guarda la consulta en la bitácora `ConsultaAsistente` |

`POST /empaques/api/pedidos/`:

```json
{"platillo_id": 3, "cantidad": 2, "nombre_cliente": "Ana López",
 "direccion_envio": "Av. Madero Poniente 123, Centro", "codigo_postal": "58000",
 "latitud": 19.7030, "longitud": -101.1920}
```

Las direcciones no se guardan con nombre (no hay casa / trabajo). El cliente **no** manda la
distancia: el servidor la calcula desde el ITM y responde `400` si la dirección queda a más de 15 km.

`POST /empaques/api/recomendar/` recibe los 11 campos de `pedido.json` y, opcional,
`"modelo": "arbol"`. Ya no acepta `folio` (responde `400`): los pedidos se envían por
`pedidos/<folio>/enviar/`. Errores: `400` (JSON inválido, campos faltantes, no numéricos,
fuera de rango o categoría desconocida), `503` (falta el `.joblib`).

`GET /empaques/api/pedidos/<folio>/recomendacion/` arma los 11 campos con lo que mandó el
cliente (platillo, cantidad, hora del pedido y `distancia_km` guardada) y responde la
recomendación más `opciones`: los 4 empaques en orden del ranking con `confianza`,
`recomendado`, `posible`, `razon` (si las reglas lo impiden) y el `plan` de cada uno.
No guarda nada.

`POST /empaques/api/pedidos/<folio>/enviar/` recalcula con los mismos datos y envía el
pedido en el `empaque` del cuerpo. Se guardan `empaque` (con el que sale) y
`empaque_recomendado` (lo que propuso el sistema). Un empaque que las reglas impiden
responde `400` con la razón. Ambas rutas: `404` (folio que no existe), `409` (ya
`enviado` o es `simulacion`), `503` (falta el `.joblib`).

## Flujo de estados del pedido

```
cliente: POST pedidos/ ──► pendiente ──(admin: GET recomendacion/, POST enviar/)──► enviado
admin:   POST recomendar/ sin folio ──► simulacion   (no aparece en el listado)
```

1. El cliente crea el pedido → `pendiente` (sin empaque).
2. El administrador abre el pedido: la app pide la recomendación (vista previa, el pedido
   sigue `pendiente`) y puede elegir otro empaque que permitan las reglas.
3. Al enviar, el servidor guarda empaque y recomendación, pone `enviado` y `enviado_en`
   **en la misma operación** (200).
4. La pestaña Recomendador (sin pedido) se registra como `simulacion` (201).

No hay cancelar ni más estados. Repetir el paso 3 sobre el mismo folio responde `409`.

## Qué muestra la respuesta

Además de `empaque`, `motivo` y `plan`, el JSON trae:

- `confianza` — probabilidad que el modelo le dio al empaque final
- `ranking` — probabilidades del modelo para los 4 empaques
- `preferido_por_modelo` y `corregido_por_reglas` — si el final no fue el favorito del modelo
- `descartados` — empaques que las reglas invalidaron, **con la razón concreta**
- `proceso` — pasos 1 a 6 (pedido → probabilidades → ranking → reglas → empaque → plan)
- `plan` — `distancia_km`, `minutos_traslado` (km a 20 km/h), `costo_empaque_mxn`, `indicacion`, `tiempo_max_calidad_min`,
  `advertencia` y la **ventana de entrega**:
  ```json
  "ventana": {"hora_listo": "19:20", "inicio": "19:44", "fin": "19:59",
              "margen_min": 15, "texto": "19:44 - 19:59"}
  ```
  `hora_listo = hora_pedido + tiempo_preparacion_min`, `inicio = hora_listo + traslado`,
  `fin = inicio + margen del empaque` (bolsa 10, caja 15, hermético 20, kit 15 min).
- `folio`, `estado` y `enviado_en`

## App Flutter

Desde `dark-kitchen/app_darkkitchen/`:

```powershell
flutter pub get
flutter run                 # emulador Android: usa http://10.0.2.2:8000
flutter run -d chrome       # navegador: usa http://127.0.0.1:8000
```

- **Emulador Android**: `10.0.2.2` es la PC anfitriona; es la URL por defecto.
- **Celular físico**: misma red Wi-Fi que la PC, `runserver 0.0.0.0:8000` y en la app
  avatar → *Ajustes del servidor* → `http://IP-DE-LA-PC:8000` (la IP sale con `ipconfig`). Si no
  conecta, permitir Python en el firewall de Windows para redes privadas.
- La URL se guarda con `shared_preferences`; el botón *Probar conexión* la valida.
