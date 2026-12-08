# Cómo funciona el recomendador

## Quién decide el empaque
El empaque lo decide el recomendador de la cocina, un modelo entrenado (árbol de decisión) con miles de pedidos. El asistente no decide empaques; explica la decisión que ya quedó guardada en tu pedido.

## Cómo elige el modelo
El modelo calcula una probabilidad para cada empaque con los datos del pedido: distancia en km, peso, temperatura, porcentaje de líquido, si es crujiente, si mezcla frío y caliente, tiempo de preparación y hora. Se queda con el empaque más adecuado para tu pedido y te dice con cuánta confianza lo eligió.

## Qué tanto confía el modelo
Cada recomendación trae un porcentaje de confianza. Entre más alto, más seguro está el modelo de que ese empaque es el ideal para tu comida y tu distancia.

## Cuándo se calcula
La recomendación se calcula cuando la cocina prepara tu pedido, con los datos reales de tu platillo y tu dirección. Antes de enviarlo, la cocina puede elegir otro de los empaques que sirven para ese pedido.
