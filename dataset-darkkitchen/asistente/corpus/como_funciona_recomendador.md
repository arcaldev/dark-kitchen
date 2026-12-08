# Cómo funciona el recomendador

## Quién decide el empaque
El empaque lo decide el recomendador de la cocina: un modelo entrenado (árbol de decisión) más las reglas de empaque. El asistente no decide empaques; explica la decisión que ya quedó guardada en tu pedido.

## El modelo y las reglas
El modelo calcula una probabilidad para cada empaque con los datos del pedido: distancia en km, peso, temperatura, porcentaje de líquido, si es crujiente, si mezcla frío y caliente, tiempo de preparación y hora. Después las reglas recorren el ranking de más a menos probable y descartan el empaque que no cumpla. Queda el primero que sí cumple.

## Cuando las reglas corrigen al modelo
Si el empaque que prefería el modelo rompe una regla, se descarta y se elige el siguiente posible. En ese caso el pedido queda marcado como corregido por reglas y se guarda la razón. Si ningún empaque sugerido es posible, se usa el kit dual de respaldo.

## Cuándo se calcula
La recomendación se calcula cuando la cocina prepara tu pedido, con los datos reales de tu platillo y tu dirección. La cocina puede elegir otro empaque que también permitan las reglas antes de enviarlo.
