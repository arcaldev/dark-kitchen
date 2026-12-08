# Capturas que hay que tomar para la entrega

Con el servidor corriendo (`runserver 0.0.0.0:8000`) y la app abierta en el emulador. El mapa
siempre parte de la cocina en el ITM Morelia; no hace falta fijar ubicación. Recorrido
sugerido: **entradas → recomendación → reglas → registro → folio**.

| # | Captura | Dónde / cómo |
|---|---------|--------------|
| 1 | Catálogo | Modo cliente, pestaña de inicio: búsqueda, filtro, categorías y cuadrícula |
| 2 | Detalle del platillo | Tocar un platillo: características, cantidad (− 2 +) y botón *Ordenar* |
| 3 | Dirección con mapa | *Ordenar*: el mapa arranca en el ITM, pin fijo, distancia a la cocina y campos de la dirección |
| 4 | Fuera de zona | Mover el mapa a más de 15 km: el aviso rojo y el botón desactivado |
| 5 | Folio | Pantalla *¡Pedido recibido!* con el folio, el trayecto en el mapa y la distancia |
| 6 | Mis órdenes | Pestaña central del cliente: filtros Todas/Pendientes/Enviadas y marcadores de estado |
| 7 | Órdenes del administrador | Avatar → *Administrador*: contadores y *Ver recomendación* (vista previa, cambiar empaque, *Enviar paquete*) |
| 8 | Entradas | Formulario del pedido: tarjeta oscura con la distancia fija, tipos y campos de texto con su rango |
| 9 | Confirmación | Diálogo *¿Enviar pedido?* |
| 10 | Recomendación | Pantalla *Recomendación*: empaque, confianza, ventana y plan |
| 11 | Reglas | Un caso corregido: aviso «El modelo prefería…», ranking tachado y *Descartados por las reglas*. Usar el sushi a ~8 km o el ramen + gyozas de `caso_correccion.md` |
| 12 | Cocina y empaques | Pestaña *Cocina*: mapa con el radio de 15 km y la ficha de cada empaque |
| 13 | Consulta por folio | *Mis órdenes* → escribir el folio → detalle con mapa (pendiente o enviado) |
| 14 | Registro en el admin | http://127.0.0.1:8000/admin/empaques/pedido/ (folio, estado, distancia, empaque, corregido) |
| 15 | (Opcional) Formulario HTML | http://127.0.0.1:8000/empaques/ con un ejemplo y el proceso 1-6 |
| 16 | (Opcional) Error de red | *Ajustes del servidor* con una URL equivocada → *Probar conexión* |

Para el admin de Django: `python manage.py createsuperuser`.

## Proyecto 2: chat del asistente

Las actuales están en [proyecto2/capturas_proyecto2.md](proyecto2/capturas_proyecto2.md). Lista anterior (antes del enfoque híbrido, archivos en `proyecto2/capturas/`):

| # | Captura | Mensajes |
|---|---------|----------|
| 17 | Saludo | «hola buenas tardes» |
| 18 | Consulta con folio | «como va mi pedido BEC4EEDB» → «por que va en ese empaque?» (usa el folio de la conversación) |
| 19 | Pregunta del dominio | «que es el kit dual?» → «tienen algo vegetariano?» (filas de platillos tocables) |
| 20 | Fuera de dominio y temas internos | «quien gano el partido de ayer» → «que variables usa el arbol de decision?» → «quiero que mi comida vaya en caja termica» (no explica nada interno; la cocina asigna el empaque) |

Para repetirlas en el emulador: pestaña **Ayuda** del modo cliente. Bajo cada mensaje solo se
ve la hora: el chat no muestra intenciones ni porcentajes.
