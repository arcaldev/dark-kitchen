# app_darkkitchen

Cliente Flutter del Proyecto 1 (dark kitchen). Consume el JSON del backend Django
(`../cocina`). El modelo, las reglas, la distancia oficial y la ventana de entrega se
calculan en el servidor.

- **Modo cliente** (al abrir):
  - Inicio: búsqueda, filtro, categorías y cuadrícula de platillos → detalle → **dirección**.
    El mapa arranca en la cocina (ITM Morelia), el pin fijo marca la entrega y se ve la
    distancia a la cocina mientras se mueve. Luego viene el folio.
  - *Mis órdenes*: filtro por estado y consulta por folio.
  - *Ayuda*: chat, el lugar del asistente del Proyecto 2.
- **Modo administrador** (avatar → *Administrador*):
  - *Órdenes*: contadores y «Ver recomendación»: abre el pedido con la recomendación completa (empaque, ranking, descartados, proceso) según sus datos; se puede elegir otro empaque permitido por las reglas, ver su plan y luego «Enviar paquete», que regresa a la lista con un aviso.
  - *Recomendar*: formulario de 11 campos (campos de texto) para probar el modelo.
  - *Cocina*: mapa del ITM con el radio de reparto (solo lectura) y la ficha de cada empaque.
- **Ajustes del servidor** (avatar): URL base, guardada con `shared_preferences`.

```powershell
flutter pub get
flutter analyze
flutter test
flutter run              # emulador Android → http://10.0.2.2:8000
flutter run -d chrome    # navegador → http://127.0.0.1:8000
```

Ubicación:

- **Punto de partida:** siempre el ITM Morelia. No se usa GPS ni se pide permiso de
  ubicación; el cliente mueve el mapa hasta su domicilio (hasta 15 km).
- **Dirección escrita o en el mapa:** lo que el cliente escribe se busca en el mapa
  (`api/direcciones/buscar/`, OpenStreetMap vía el servidor) y el pin salta ahí; si mueve el
  mapa, la calle se llena sola (`api/direcciones/inversa/`). Al confirmar, si el texto cambió
  se vuelve a ubicar, así el pedido lleva las coordenadas de lo escrito. Funciona igual en web y Android.
- **Android:** `AndroidManifest.xml` declara `INTERNET` y `usesCleartextTraffic` (el backend de desarrollo
  usa http).
- **Mapas:** mosaicos de OpenStreetMap con `flutter_map`. Se necesita internet.

En un celular físico: misma red Wi-Fi, `python manage.py runserver 0.0.0.0:8000` y en
*Ajustes del servidor* poner `http://IP-DE-LA-PC:8000`.

Estructura:

- `lib/tema/tema.dart`: paleta, radios y tipografía.
- `lib/widgets/ui.dart`: componentes base.
- `lib/models/`.
- `lib/services/api_service.dart`: repositorio; el único lugar con `http`.
- `lib/services/ubicacion_service.dart`: punto del ITM, distancia y fachada de geocodificación.
- `assets/platillos/`: fotos de los platillos (`platillo_<id>.jpg`); las actuales son de ejemplo
  y se reemplazan por la foto real con el mismo nombre (ver `LEEME.md`).
- `lib/providers/`, `lib/screens/cliente/`, `lib/screens/admin/`.
