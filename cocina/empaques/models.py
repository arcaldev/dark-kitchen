import math
import uuid

from django.db import models


def nuevo_folio():
    """Folio de 8 caracteres hexadecimales en mayúsculas, por ejemplo 3FA9C21B."""
    return uuid.uuid4().hex[:8].upper()


class Platillo(models.Model):
    """Catálogo de la dark kitchen."""

    TIPOS = [
        ("hamburguesas", "Hamburguesas"),
        ("pizza", "Pizza"),
        ("ramen", "Ramen"),
        ("sushi", "Sushi"),
        ("tacos", "Tacos"),
        ("ensaladas", "Ensaladas"),
        ("postres", "Postres"),
        ("alitas", "Alitas"),
    ]

    nombre = models.CharField(max_length=120)
    tipo_platillo = models.CharField(max_length=20, choices=TIPOS)
    peso_kg = models.FloatField()
    temp_servicio_c = models.FloatField(help_text="Temperatura de servicio (2-85 °C)")
    porcentaje_liquido = models.FloatField(default=0)
    es_crujiente = models.BooleanField(default=False)
    tiempo_preparacion_min = models.PositiveIntegerField()
    precio_mxn = models.DecimalField(max_digits=8, decimal_places=2)
    disponible = models.BooleanField(default=True)
    descripcion = models.TextField(blank=True)

    class Meta:
        ordering = ["nombre"]
        verbose_name_plural = "platillos"

    def __str__(self):
        return self.nombre

    @property
    def es_frio(self):
        # Un platillo se sirve frío por debajo de 20 °C; si no, caliente.
        return self.temp_servicio_c < 20

    def a_dict(self):
        return {
            "id": self.id,
            "nombre": self.nombre,
            "tipo_platillo": self.tipo_platillo,
            "peso_kg": self.peso_kg,
            "temp_servicio_c": self.temp_servicio_c,
            "porcentaje_liquido": self.porcentaje_liquido,
            "es_crujiente": int(self.es_crujiente),
            "es_frio": int(self.es_frio),
            "tiempo_preparacion_min": self.tiempo_preparacion_min,
            "precio_mxn": float(self.precio_mxn),
            "disponible": self.disponible,
            "descripcion": self.descripcion,
        }


def distancia_haversine_km(lat1, lon1, lat2, lon2):
    """Distancia en línea recta entre dos coordenadas (km)."""
    radio_tierra = 6371.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp = p2 - p1
    dl = math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * radio_tierra * math.asin(math.sqrt(a))


class Cocina(models.Model):
    """Ubicación de la dark kitchen (una sola fila, pk=1). Punto de partida del reparto.

    La cocina está fija en el Instituto Tecnológico de Morelia: la API solo la lee.
    """

    # Instituto Tecnológico de Morelia (OpenStreetMap).
    NOMBRE_ITM = "Instituto Tecnológico de Morelia, Av. Tecnológico 1500, Morelia, Mich."
    LATITUD_ITM = 19.72176
    LONGITUD_ITM = -101.18532

    nombre = models.CharField(max_length=120, default="CassyFood")
    direccion = models.CharField(max_length=255, blank=True)
    latitud = models.FloatField()
    longitud = models.FloatField()

    class Meta:
        verbose_name_plural = "cocina"

    def __str__(self):
        return self.nombre

    @classmethod
    def actual(cls):
        cocina = cls.objects.filter(pk=1).first()
        if cocina is None:
            cocina = cls.objects.create(
                pk=1, direccion=cls.NOMBRE_ITM, latitud=cls.LATITUD_ITM, longitud=cls.LONGITUD_ITM
            )
        return cocina

    def distancia_a_km(self, latitud, longitud):
        return distancia_haversine_km(self.latitud, self.longitud, latitud, longitud)

    def a_dict(self):
        from .reglas import DISTANCIA_MAX_REPARTO_KM

        return {
            "nombre": self.nombre,
            "direccion": self.direccion,
            "latitud": self.latitud,
            "longitud": self.longitud,
            "radio_reparto_km": DISTANCIA_MAX_REPARTO_KM,
        }


class Pedido(models.Model):
    """Orden de un cliente (o simulación del administrador) con su folio."""

    PENDIENTE = "pendiente"
    ENVIADO = "enviado"
    SIMULACION = "simulacion"
    ESTADOS = [
        (PENDIENTE, "Pendiente"),
        (ENVIADO, "Enviado"),
        (SIMULACION, "Simulación"),
    ]

    folio = models.CharField(max_length=8, unique=True, default=nuevo_folio, editable=False)
    platillo = models.ForeignKey(
        Platillo, on_delete=models.PROTECT, null=True, blank=True, related_name="pedidos"
    )
    cantidad = models.PositiveIntegerField(default=1)
    nombre_cliente = models.CharField(max_length=120, blank=True)
    direccion_envio = models.CharField(max_length=255, blank=True)
    interior = models.CharField(max_length=60, blank=True, help_text="Depto., interior o piso")
    codigo_postal = models.CharField(max_length=10, blank=True)
    latitud = models.FloatField(null=True, blank=True)
    longitud = models.FloatField(null=True, blank=True)
    distancia_km = models.FloatField(
        null=True, blank=True, help_text="Calculada por el servidor desde la cocina"
    )
    estado = models.CharField(max_length=12, choices=ESTADOS, default=PENDIENTE)
    total_mxn = models.DecimalField(max_digits=10, decimal_places=2, default=0)
    creado = models.DateTimeField(auto_now_add=True)
    enviado_en = models.DateTimeField(null=True, blank=True)

    # Resultado de la recomendación: vacío mientras el pedido está pendiente.
    entradas = models.JSONField(null=True, blank=True)
    empaque = models.CharField(max_length=20, blank=True, help_text="Empaque con el que se envió")
    empaque_recomendado = models.CharField(
        max_length=20, blank=True, help_text="Lo que propuso el sistema (modelo + reglas)"
    )
    preferido_por_modelo = models.CharField(max_length=20, blank=True)
    confianza = models.FloatField(null=True, blank=True)
    corregido_por_reglas = models.BooleanField(default=False)
    motivo = models.TextField(blank=True)
    ranking = models.JSONField(null=True, blank=True)
    descartados = models.JSONField(null=True, blank=True)
    plan = models.JSONField(null=True, blank=True)

    class Meta:
        ordering = ["-creado"]

    def __str__(self):
        return f"{self.folio} ({self.estado})"

    def a_dict(self):
        datos = {
            "folio": self.folio,
            "estado": self.estado,
            "platillo": self.platillo.a_dict() if self.platillo else None,
            "cantidad": self.cantidad,
            "nombre_cliente": self.nombre_cliente,
            "direccion_envio": self.direccion_envio,
            "interior": self.interior,
            "codigo_postal": self.codigo_postal,
            "latitud": self.latitud,
            "longitud": self.longitud,
            "distancia_km": self.distancia_km,
            "total_mxn": float(self.total_mxn),
            "creado": self.creado.isoformat() if self.creado else None,
            "enviado_en": self.enviado_en.isoformat() if self.enviado_en else None,
            "recomendacion": None,
        }
        if self.estado != self.PENDIENTE:
            datos["recomendacion"] = {
                "empaque": self.empaque,
                "empaque_recomendado": self.empaque_recomendado or self.empaque,
                "preferido_por_modelo": self.preferido_por_modelo,
                "confianza": self.confianza,
                "corregido_por_reglas": self.corregido_por_reglas,
                "motivo": self.motivo,
                "ranking": self.ranking,
                "descartados": self.descartados,
                "plan": self.plan,
                "entradas": self.entradas,
            }
        return datos


class ConsultaAsistente(models.Model):
    """Bitácora del asistente: qué preguntó el comprador y qué entendió el bot.

    Sirve para revisar en el admin dónde se equivoca el clasificador y
    alimentar el dataset (preguntas_comprador.csv) con frases reales.
    """

    mensaje = models.TextField()
    intencion = models.CharField(max_length=30)
    intencion_modelo = models.CharField(max_length=30, blank=True)
    confianza = models.FloatField(default=0)
    respuesta = models.TextField()
    folio = models.CharField(max_length=8, blank=True)
    creado = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-creado"]
        verbose_name = "consulta al asistente"
        verbose_name_plural = "consultas al asistente"

    def __str__(self):
        return f"{self.intencion} · {self.mensaje[:40]}"
