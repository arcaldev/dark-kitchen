import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../services/api_service.dart';
import '../../tema/tema.dart';
import '../../widgets/estado_vista.dart';
import '../../widgets/estilo_platillo.dart';
import '../../widgets/ui.dart';
import 'resultado_screen.dart';

/// Valores iniciales de los 11 campos del modelo para una simulación.
const _entradasIniciales = <String, dynamic>{
  'distancia_km': 3.0,
  'num_platillos': 1,
  'peso_kg': 0.8,
  'temp_servicio_c': 70.0,
  'porcentaje_liquido': 0.0,
  'contiene_frio': 0,
  'contiene_caliente': 1,
  'es_crujiente': 0,
  'hora_pedido': 14,
  'tiempo_preparacion_min': 15,
  'tipo_platillo': 'hamburguesas',
};

/// Un campo numérico del modelo con su rango válido (el mismo que valida Django).
class _CampoNumero {
  final String clave;
  final String etiqueta;
  final String unidad;
  final double minimo;
  final double maximo;
  final bool entero;

  const _CampoNumero(this.clave, this.etiqueta, this.unidad, this.minimo, this.maximo, {this.entero = false});
}

const _distancia = _CampoNumero('distancia_km', 'Distancia', 'km', 0.1, 15);
const _comida = [
  _CampoNumero('peso_kg', 'Peso total', 'kg', 0.05, 30),
  _CampoNumero('temp_servicio_c', 'Temperatura', '°C', 2, 85),
  _CampoNumero('porcentaje_liquido', 'Líquido', '%', 0, 100),
];
const _horario = [
  _CampoNumero('hora_pedido', 'Hora del pedido', 'h', 8, 23, entero: true),
  _CampoNumero('tiempo_preparacion_min', 'Preparación', 'min', 5, 40, entero: true),
];

/// Pestaña «Recomendador» del administrador: los 11 campos del modelo para
/// simular una recomendación. Los pedidos reales se envían desde
/// EnviarPedidoScreen, con los datos que mandó el cliente.
class FormularioRecomendacion extends StatefulWidget {
  const FormularioRecomendacion({super.key});

  @override
  State<FormularioRecomendacion> createState() => _FormularioRecomendacionState();
}

class _FormularioRecomendacionState extends State<FormularioRecomendacion> {
  final _form = GlobalKey<FormState>();
  final Map<String, dynamic> _valores = Map.of(_entradasIniciales);
  final Map<String, TextEditingController> _controles = {};
  bool _enviando = false;

  List<_CampoNumero> get _camposVisibles => [_distancia, ..._comida, ..._horario];

  @override
  void initState() {
    super.initState();
    for (final campo in _camposVisibles) {
      _controles[campo.clave] = TextEditingController(text: _formatear(_valores[campo.clave] as num, campo));
    }
  }

  @override
  void dispose() {
    for (final c in _controles.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// 3.0 → «3», 0.45 → «0.45», 14 → «14».
  static String _formatear(num valor, _CampoNumero campo) => campo.entero
      ? valor.round().toString()
      : valor.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

  static String _sinCeros(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  String? _validar(_CampoNumero campo, String? texto) {
    final valor = double.tryParse((texto ?? '').trim().replaceAll(',', '.'));
    if (valor == null) return 'Escribe un número';
    if (campo.entero && valor != valor.roundToDouble()) return 'Debe ser entero';
    if (valor < campo.minimo || valor > campo.maximo) {
      return 'Entre ${_sinCeros(campo.minimo)} y ${_sinCeros(campo.maximo)}';
    }
    return null;
  }

  Map<String, dynamic> _leerEntradas() {
    final entradas = Map<String, dynamic>.of(_valores);
    for (final campo in _camposVisibles) {
      final valor = double.parse(_controles[campo.clave]!.text.trim().replaceAll(',', '.'));
      entradas[campo.clave] = campo.entero ? valor.round() : valor;
    }
    return entradas;
  }

  bool _activo(String clave) => _valores[clave] == 1;
  void _alternar(String clave) => setState(() => _valores[clave] = _activo(clave) ? 0 : 1);

  Future<void> _enviar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _enviando = true);
    try {
      final resultado = await context.read<ApiService>().recomendar(_leerEntradas());
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResultadoScreen(recomendacion: resultado)));
    } on ApiException catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Widget _campo(_CampoNumero campo) {
    return EtiquetaCampo(
      texto: campo.etiqueta,
      child: TextFormField(
        controller: _controles[campo.clave],
        keyboardType: TextInputType.numberWithOptions(decimal: !campo.entero),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(campo.entero ? r'[0-9]' : r'[0-9.,]'))],
        validator: (v) => _validar(campo, v),
        decoration: InputDecoration(
          suffixText: campo.unidad,
          helperText: '${_sinCeros(campo.minimo)} – ${_sinCeros(campo.maximo)}',
          helperStyle: const TextStyle(color: Paleta.gris, fontSize: 11),
        ),
      ),
    );
  }

  /// Campos en dos columnas.
  Widget _rejilla(List<_CampoNumero> campos) {
    final filas = <Widget>[];
    for (var i = 0; i < campos.length; i += 2) {
      filas.add(Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _campo(campos[i])),
            const SizedBox(width: 14),
            Expanded(child: i + 1 < campos.length ? _campo(campos[i + 1]) : const SizedBox()),
          ],
        ),
      ));
    }
    return Column(children: filas);
  }

  /// Sección del formulario: título y campos directo sobre el fondo,
  /// separada de la siguiente por una línea.
  Widget _seccion(String titulo, List<Widget> hijos) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 20),
          TituloSeccion(titulo),
          ...hijos,
          const SizedBox(height: 12),
          const Divider(),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final tipo = _valores['tipo_platillo'] as String;

    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          _seccion('Platillo', [
            Wrap(
              spacing: 8,
              runSpacing: 10,
              children: [
                for (final entrada in EstiloPlatillo.tipos.entries)
                  Pildora(
                    texto: entrada.value.nombre,
                    seleccionada: tipo == entrada.key,
                    alTocar: () => setState(() => _valores['tipo_platillo'] = entrada.key),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Expanded(
                  child: Text('Platillos', style: TextStyle(fontWeight: FontWeight.w600, color: Paleta.oscuro)),
                ),
                SelectorCantidad(
                  valor: _valores['num_platillos'] as int,
                  alCambiar: (v) => setState(() => _valores['num_platillos'] = v),
                ),
              ],
            ),
          ]),
          _seccion('Comida', [
            _rejilla([_distancia, ..._comida]),
            Wrap(
              spacing: 8,
              runSpacing: 10,
              children: [
                for (final (clave, texto) in const [
                  ('contiene_frio', 'Frío'),
                  ('contiene_caliente', 'Caliente'),
                  ('es_crujiente', 'Crujiente'),
                ])
                  Pildora(texto: texto, seleccionada: _activo(clave), alTocar: () => _alternar(clave)),
              ],
            ),
          ]),
          _seccion('Horario', [_rejilla(_horario)]),
          BotonPrincipal(
            texto: 'Recomendar',
            cargando: _enviando,
            alTocar: _enviar,
          ),
        ],
      ),
    );
  }
}
