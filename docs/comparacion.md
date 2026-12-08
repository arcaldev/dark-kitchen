# Qué recomienda este sistema frente al ejemplo de clase

En `plataforma-entregas` el modelo recomienda el **medio de transporte** de un paquete
(bicicleta, moto, camioneta o dron) a partir de 14 características físicas y logísticas. En
este proyecto recomienda el **tipo de empaque** de un pedido de comida (bolsa kraft, caja
térmica, hermético sellado o kit dual) a partir de 11 características del pedido. El único
dato del reparto es la **distancia en km**; no hay vehículo, tráfico ni clima.

La tubería es la misma que en clase:

- un `Pipeline` de scikit-learn (`ColumnTransformer` con one-hot + `DecisionTreeClassifier`)
  guardado en `.joblib`;
- cargado una sola vez con `lru_cache`;
- envuelto en un adaptador que devuelve un ranking con `predict_proba`;
- y reglas que descartan lo imposible.

Ambos tienen 4 clases y descartan por límites: allá peso, volumen y distancia; aquí los km
que cada empaque conserva la temperatura, el peso y el líquido. La diferencia es que aquí las
reglas también protegen la **calidad de la comida**: no mezclar frío con caliente, no
humedecer lo crujiente con el vapor de un hermético cuando va a más de 5 km, y no derramar
caldos. Cuando nada es posible, el respaldo es `kit_dual`, como allá era `camioneta` (el más
completo).

Aquí la distancia **no la escribe nadie**. El cliente marca su dirección en un mapa que
arranca en la cocina (ITM Morelia), la app manda las coordenadas y el servidor mide los
km desde el ITM con haversine. Rechaza lo que pase de 15 km y guarda la distancia en el
pedido.

El plan de la estrategia tampoco se limita a minutos de viaje. Convierte los km en minutos
(20 km/h) y calcula una **ventana de entrega** (`HH:MM - HH:MM`) con la hora del pedido, la
preparación, el traslado y el margen de cada empaque. También advierte si el final de la
ventana supera el tiempo en que el empaque conserva la calidad.

Por último, la recomendación no es un resultado suelto: se guarda en un pedido con folio y lo
pasa de `pendiente` a `enviado`.
