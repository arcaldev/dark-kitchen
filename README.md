# CassyFood (dark kitchen) — Proyectos 1 y 2 (Tópicos Web y Móvil)

Matrícula 22121351 · Dominio: *Dark kitchen / comida* · El recomendador decide el
**tipo de empaque** del pedido (`bolsa_kraft`, `caja_termica`, `hermetico_sellado`,
`kit_dual`) y, con él, la **ventana de entrega**. El único dato del reparto es la
**distancia en km**, que el servidor calcula desde la cocina (fija en el ITM Morelia)
hasta la dirección que el cliente marca en el mapa.

**Proyecto 2:** la pestaña *Ayuda* es un asistente híbrido para el comprador, entrenado aquí
mismo: clasificador de intenciones (TF-IDF + regresión logística, `modelo_asistente.joblib`) más
un índice de recuperación sobre un corpus propio (`corpus_asistente.joblib`). Responde con datos
reales (pedido por folio, menú) o con el fragmento del corpus que mejor contesta, citando la
fuente, y nunca decide el empaque: eso sigue siendo del recomendador.

```
dark-kitchen/
├── dataset-darkkitchen/   generar_dataset.py, entrenar_arbol.py, pedidos_comida.csv
│   └── asistente/         preguntas_comprador.csv, preguntas_recuperacion.csv, corpus/*.md, entrenar_asistente.py
├── cocina/                Django + SQLite (app «empaques»), pedido.json, README.md
├── app_darkkitchen/       App Flutter (cliente y administrador, mapa)
├── .github/workflows/     ci.yml: pruebas de Django y Flutter + builds (APK, web, Windows)
├── GUIA_COMANDOS.txt      comandos paso a paso
└── docs/                  patrones, caso de corrección, comparación, capturas; proyecto2/ (asistente)
```

## Correr todo (Windows / PowerShell)

```powershell
# 1. Entorno de Python (una vez)
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r cocina\requirements.txt

# 2. (Opcional) regenerar datos y modelo
cd dataset-darkkitchen
python generar_dataset.py
python entrenar_arbol.py --salida ..\cocina\empaques\modelo\modelo_empaque.joblib
cd asistente
python entrenar_asistente.py   # asistente: métricas + modelo_asistente.joblib + corpus_asistente.joblib
cd ..\..

# 3. Backend
cd cocina
python manage.py migrate
python manage.py loaddata catalogo
python manage.py test empaques
python manage.py runserver 0.0.0.0:8000

# 4. App (otra terminal)
cd app_darkkitchen
flutter pub get
flutter run            # emulador Android (http://10.0.2.2:8000)
```

Detalles de endpoints, estados del pedido y JSON de respuesta: [cocina/README.md](cocina/README.md).

## Documentos

- [GUIA_COMANDOS.txt](GUIA_COMANDOS.txt) — todos los comandos paso a paso (entorno, backend, curl, app, asistente)
- [docs/analisis_patrones.md](docs/analisis_patrones.md) — patrones web y móvil con archivo y problema que evitan
- [docs/caso_correccion.md](docs/caso_correccion.md) — 3 casos reales donde las reglas corrigen al modelo
- [docs/comparacion.md](docs/comparacion.md) — qué recomienda este sistema frente al ejemplo de clase
- [docs/proyecto2/nota_asistente.md](docs/proyecto2/nota_asistente.md) — Proyecto 2: enfoque híbrido, dataset, corpus, métricas, flujo, nota «no inventa el empaque»
- [docs/proyecto2/capturas_proyecto2.md](docs/proyecto2/capturas_proyecto2.md) — capturas del chat
- [docs/proyecto2/preparacion_proyecto2.md](docs/proyecto2/preparacion_proyecto2.md) — plan original del asistente (escrito al cerrar el Proyecto 1)
- [docs/capturas.md](docs/capturas.md) — lista de capturas para la entrega
