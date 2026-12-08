# Casos en que las reglas corrigen al modelo

Los tres casos se ejecutaron **contra el backend real** (`runserver` + el
`modelo_empaque.joblib` entrenado con `entrenar_arbol.py`). Las respuestas completas,
incluido el `proceso`, están en [`ejemplos/`](ejemplos/). Aquí se omite `proceso` para
que se lea mejor.

El modelo usa 11 campos y **la distancia en km es el único dato del reparto**: no hay
vehículo, tráfico ni clima. La idea es la misma que en clase: **el modelo sugiere, las
reglas deciden**. El recomendador recorre el ranking de más a menos probable y se queda con
el primer empaque que `razon_imposible()` (en `empaques/reglas.py`) deja pasar.

---

## Caso A — Sushi a 8 km (flujo completo con folio y ubicación)

Es el caso principal porque recorre todo el flujo. La clienta Carla pide 2 *Sushi California
roll* desde la app y marca su dirección en el mapa. La app manda las coordenadas, no la
distancia — [`caso_a_pedido.json`](ejemplos/caso_a_pedido.json):

```json
{
  "platillo_id": 4, "cantidad": 2, "nombre_cliente": "Carla",
  "direccion_envio": "Av. Morelos 45, Tarímbaro", "codigo_postal": "58880",
  "latitud": 19.79366, "longitud": -101.18532
}
```

El servidor calcula la distancia desde la cocina, fija en el ITM Morelia (19.72176, -101.18532),
con haversine y responde `201` con `folio: "BEC4EEDB"`, `estado: "pendiente"` y `distancia_km: 7.99`.

**Recomendación (vista previa).** El administrador abre el pedido y la app pide
`GET /empaques/api/pedidos/BEC4EEDB/recomendacion/`. El servidor arma los 11 campos con lo que
mandó el cliente (platillo, cantidad, hora del pedido y la distancia guardada; nadie la teclea)
y corre modelo + reglas **sin cambiar el pedido**:
[`caso_a_recomendacion.json`](ejemplos/caso_a_recomendacion.json).

```json
{
  "entradas": {"distancia_km": 7.99, "num_platillos": 2, "peso_kg": 0.7, "temp_servicio_c": 6.0,
               "porcentaje_liquido": 3.0, "contiene_frio": 1, "contiene_caliente": 0,
               "es_crujiente": 0, "hora_pedido": 23, "tiempo_preparacion_min": 20,
               "tipo_platillo": "sushi"},
  "empaque": "kit_dual",
  "preferido_por_modelo": "bolsa_kraft",
  "confianza": 0.1,
  "corregido_por_reglas": true,
  "ranking": [
    {"empaque": "bolsa_kraft", "confianza": 0.8},
    {"empaque": "hermetico_sellado", "confianza": 0.1},
    {"empaque": "kit_dual", "confianza": 0.1},
    {"empaque": "caja_termica", "confianza": 0.0}
  ],
  "descartados": [
    {"empaque": "bolsa_kraft", "confianza": 0.8,
     "razon": "el cliente está a 7.99 km y el empaque conserva la temperatura hasta 3 km"},
    {"empaque": "hermetico_sellado", "confianza": 0.1,
     "razon": "el cliente está a 7.99 km y el empaque conserva la temperatura hasta 7 km"}
  ],
  "opciones": ["… los 4 empaques con posible / razon / plan …"]
}
```

**Envío.** El administrador toca *Enviar paquete*:
`POST /empaques/api/pedidos/BEC4EEDB/enviar/` con `{}` (sin `empaque` = el recomendado). Se
recalcula con los mismos datos, se guarda la recomendación y el pedido pasa a `enviado` en la
misma operación: [`caso_a_salida.json`](ejemplos/caso_a_salida.json).

```json
{
  "empaque": "kit_dual",
  "motivo": "árbol de decisión, confianza 10%; se descartó bolsa_kraft porque el cliente está a 7.99 km y el empaque conserva la temperatura hasta 3 km",
  "corregido_por_reglas": true,
  "plan": {
    "empaque": "kit_dual", "distancia_km": 7.99, "minutos_traslado": 24,
    "costo_empaque_mxn": 25.0,
    "indicacion": "usar los dos compartimentos fríos con gel refrigerante y cerrar bien",
    "tiempo_max_calidad_min": 55,
    "ventana": {"hora_listo": "23:20", "inicio": "23:44", "fin": "23:59",
                "margen_min": 15, "texto": "23:44 - 23:59"},
    "advertencia": null
  },
  "folio": "BEC4EEDB", "estado": "enviado"
}
```

**Explicación.** El modelo está 80 % seguro de que el sushi va en bolsa kraft, y tiene razón
*según sus datos*: en el dataset la etiqueta solo mira la distancia cuando la comida es
**caliente** (caliente y más de 4 km → caja térmica), así que casi todos los pedidos solo
fríos quedaron como bolsa. La regla sí cuida lo frío: la bolsa kraft conserva la temperatura
hasta 3 km y Carla está a 7.99 km. El pescado crudo llegaría tibio.

Las reglas recorren el ranking: descartan la bolsa (3 km) y también el hermético, que conserva
la temperatura solo hasta 7 km. El siguiente que cumple es el kit dual (10 %). La caja térmica
también habría cumplido (hasta 10 km), pero el modelo le dio 0 % y queda después; el
administrador puede elegirla en la vista previa porque las reglas la permiten. La estrategia
del kit dual ve que el pedido es solo frío y cambia la indicación a «usar los dos
compartimentos fríos con gel refrigerante». La ventana sale de los km: 7.99 km a 20 km/h son
24 min, así que 23:20 + 24 = 23:44, y con 15 min de margen queda 23:59. La confianza depende
de la hora del pedido, que es una de las 11 entradas: a las 19 h el mismo pedido salía con
99 % para la bolsa.

Después, `GET /empaques/api/pedidos/BEC4EEDB/` ya regresa `estado: "enviado"` con la
recomendación guardada ([`caso_a_consulta_folio.json`](ejemplos/caso_a_consulta_folio.json)).
Repetir el envío responde `409`
([`caso_a_repetido_409.json`](ejemplos/caso_a_repetido_409.json)):

```json
{"error": "el pedido BEC4EEDB ya está en estado «enviado»; solo se envían pedidos pendientes",
 "estado": "enviado"}
```

**Con el asistente (Proyecto 2).** El comprador pregunta «por qué mi pedido BEC4EEDB va en kit
dual» y el bot **lee** el empaque guardado, sin volver a correr el recomendador
([`caso_a_asistente.json`](ejemplos/caso_a_asistente.json)): «Tu pedido BEC4EEDB va en kit dual
porque es el que mejor conserva la temperatura de tu comida en el trayecto hasta tu
domicilio…». La corrección por reglas de arriba es información del administrador: al comprador
no se le menciona el modelo, las reglas, la opción descartada ni los límites del empaque.

---

## Caso B — Ramen con gyozas crujientes a 6 km (regla del crujiente)

Es una prueba del administrador sin folio, desde la pestaña *Recomendar* o el botón
*ramen + gyozas* del formulario HTML.

**Entrada** — [`caso_b_entrada.json`](ejemplos/caso_b_entrada.json):

```json
{
  "distancia_km": 6, "num_platillos": 3, "peso_kg": 2.2, "temp_servicio_c": 72,
  "porcentaje_liquido": 60, "contiene_frio": 0, "contiene_caliente": 1, "es_crujiente": 1,
  "hora_pedido": 15, "tiempo_preparacion_min": 15, "tipo_platillo": "ramen"
}
```

**Salida** (`201`) — [`caso_b_salida.json`](ejemplos/caso_b_salida.json):

```json
{
  "empaque": "kit_dual",
  "preferido_por_modelo": "hermetico_sellado",
  "confianza": 0.033,
  "corregido_por_reglas": true,
  "ranking": [
    {"empaque": "hermetico_sellado", "confianza": 0.883},
    {"empaque": "caja_termica", "confianza": 0.05},
    {"empaque": "bolsa_kraft", "confianza": 0.033},
    {"empaque": "kit_dual", "confianza": 0.033}
  ],
  "descartados": [
    {"empaque": "hermetico_sellado", "confianza": 0.883,
     "razon": "es crujiente y va a más de 5 km: el vapor encerrado lo humedece"},
    {"empaque": "caja_termica", "confianza": 0.05,
     "razon": "lleva 60 % de líquido y el empaque admite 20 %"},
    {"empaque": "bolsa_kraft", "confianza": 0.033,
     "razon": "el cliente está a 6 km y el empaque conserva la temperatura hasta 3 km"}
  ],
  "plan": {
    "distancia_km": 6.0, "minutos_traslado": 18,
    "indicacion": "usar un compartimento para lo líquido (tapa sellada) y otro para lo crujiente o seco, con la ventila abierta",
    "ventana": {"hora_listo": "15:15", "inicio": "15:33", "fin": "15:48", "texto": "15:33 - 15:48"}
  }
}
```

**Explicación.** Para el modelo, «ramen con 60 % de caldo» significa hermético (88 %). Pero
el pedido incluye gyozas fritas y va a más de 5 km: dentro de un hermético el vapor del caldo
las humedece. La regla de calidad descarta el hermético. La caja térmica cae por el líquido y
la bolsa por la distancia. Solo queda el kit dual, el último del ranking, y su estrategia
ajusta la indicación: un compartimento para el caldo y otro para lo crujiente.

---

## Caso C — Hamburguesas con malteadas a 500 m (regla de frío y caliente)

**Entrada** — [`caso_c_entrada.json`](ejemplos/caso_c_entrada.json): hamburguesas,
5 platillos, 2.4 kg, 6.5 % de líquido, `contiene_frio: 1`, `contiene_caliente: 1`,
`es_crujiente: 1`, a 0.5 km.

**Salida** — [`caso_c_salida.json`](ejemplos/caso_c_salida.json): el modelo prefiere
`caja_termica` (83 %) y le da 17 % al kit dual.

| Empaque | Confianza | Razón del descarte |
|---------|-----------|-------|
| caja_termica | 83 % | mezcla frío y caliente: solo el kit dual los separa |

Empaque final: `kit_dual` («acomodar lo caliente y lo frío en compartimentos separados con
gel refrigerante»). La ventana es `15:12 - 15:26`.

**Explicación.** Este caso muestra que la regla no depende de la distancia: aunque el
cliente está a 500 m, en una caja térmica la malteada se derrite junto a las hamburguesas.
En el dataset el kit dual es solo la etiqueta del 80 % de las mezclas (el resto quedó como
caja), y el árbol cayó en una hoja donde ganaba la caja.

---

## Qué enseñan los tres casos

- `confianza` es la probabilidad del **empaque final**, no la del favorito. Cuando hay
  corrección suele ser baja (10 %, 3 %, 17 %): la decisión la tomaron las reglas. La app lo
  dice con el aviso «El modelo prefería X: razón».
- El dataset se etiquetó con reglas **parecidas pero no iguales** a `reglas.py` y con 10 %
  de ruido. Por ejemplo, la etiqueta no limita los km de lo frío ni considera el vapor sobre
  lo crujiente. Por eso el modelo se equivoca en patrones concretos y las reglas lo
  corrigen. En una muestra de 4000 pedidos sintéticos las reglas corrigieron cerca del 48 %;
  la mayoría eran pedidos fríos a más de 3 km que el modelo mandaba en bolsa kraft.
- La distancia ya no se teclea: sale de las coordenadas del cliente y de la cocina. En un
  pedido real (`pedidos/<folio>/recomendacion/` y `enviar/`) el servidor arma las entradas
  con lo guardado, así que el administrador no puede alterarla.
