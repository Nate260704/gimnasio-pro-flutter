// Ajustes en SharedPreferences: tema, nombre, ubicacion y radio de check-in.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'rutas.dart';
import 'tema.dart';
import 'ubicacion.dart';
import 'util.dart';

class Ajustes {
  static final oscuro = ValueNotifier<bool>(true);
  static final nombre = ValueNotifier<String>('Gimnasio La Paz');
  static final gimLat = ValueNotifier<double?>(24.1422);
  static final gimLon = ValueNotifier<double?>(-110.3128);
  static final radio = ValueNotifier<double>(150);
  static final unidadPeso = ValueNotifier<String>('kg');

  static bool get hayUbicacion => gimLat.value != null && gimLon.value != null;
}

/// Peso guardado siempre en kg; se muestra en la unidad elegida.
const _lbPorKg = 2.20462;
bool get usaLibras => Ajustes.unidadPeso.value == 'lb';
double kgAUnidad(double kg) => usaLibras ? kg * _lbPorKg : kg;
double unidadAKg(double valor) => usaLibras ? valor / _lbPorKg : valor;
String fmtPeso(num? kg) =>
    kg == null ? '—' : '${kgAUnidad(kg.toDouble()).toStringAsFixed(1)} ${Ajustes.unidadPeso.value}';

class PantallaAjustes extends StatefulWidget {
  const PantallaAjustes({super.key});

  @override
  State<PantallaAjustes> createState() => _EstadoAjustes();
}

class _EstadoAjustes extends State<PantallaAjustes> {
  final _prefs = SharedPreferencesAsync();
  final _nombre = TextEditingController(text: Ajustes.nombre.value);
  final _latCtrl = TextEditingController(text: Ajustes.gimLat.value?.toString() ?? '');
  final _lonCtrl = TextEditingController(text: Ajustes.gimLon.value?.toString() ?? '');
  final _claveCoord = GlobalKey<FormState>();
  String? _errorNombre;
  bool _buscando = false;

  @override
  void dispose() {
    _nombre.dispose();
    _latCtrl.dispose();
    _lonCtrl.dispose();
    super.dispose();
  }

  void _cambiarNombre(String t) {
    // Con menos de 3 letras se conserva el nombre anterior y se avisa.
    final limpio = t.trim();
    if (limpio.length < 3) {
      setState(() => _errorNombre = 'Mínimo 3 caracteres (se conserva «${Ajustes.nombre.value}»)');
      return;
    }
    if (_errorNombre != null) setState(() => _errorNombre = null);
    Ajustes.nombre.value = limpio;
    _prefs.setString('gimnasio.nombre', limpio);
  }

  Future<void> _fijarUbicacion() async {
    setState(() => _buscando = true);
    String texto;
    try {
      final p = await obtenerUbicacion();
      Ajustes.gimLat.value = p.latitude;
      Ajustes.gimLon.value = p.longitude;
      await _prefs.setDouble('gimnasio.lat', p.latitude);
      await _prefs.setDouble('gimnasio.lon', p.longitude);
      _latCtrl.text = p.latitude.toString();
      _lonCtrl.text = p.longitude.toString();
      texto = 'Ubicación del gimnasio guardada (±${p.accuracy.round()} m)';
    } catch (e) {
      texto = motivoUbicacion(e);
    }
    if (!mounted) return;
    setState(() => _buscando = false);
    aviso(context, texto);
  }

  Future<void> _quitarUbicacion() async {
    Ajustes.gimLat.value = null;
    Ajustes.gimLon.value = null;
    await _prefs.remove('gimnasio.lat');
    await _prefs.remove('gimnasio.lon');
    _latCtrl.clear();
    _lonCtrl.clear();
  }

  String? _validarCoord(String? t, double min, double max) {
    final v = (t ?? '').trim().replaceAll(',', '.');
    if (v.isEmpty) return 'Requerido';
    final n = double.tryParse(v);
    if (n == null) return 'Número inválido';
    if (n < min || n > max) return 'Entre ${min.round()} y ${max.round()}';
    return null;
  }

  Future<void> _guardarCoordenadas() async {
    if (!_claveCoord.currentState!.validate()) return;
    final lat = double.parse(_latCtrl.text.trim().replaceAll(',', '.'));
    final lon = double.parse(_lonCtrl.text.trim().replaceAll(',', '.'));
    Ajustes.gimLat.value = lat;
    Ajustes.gimLon.value = lon;
    await _prefs.setDouble('gimnasio.lat', lat);
    await _prefs.setDouble('gimnasio.lon', lon);
    if (mounted) aviso(context, 'Coordenadas guardadas');
  }

  Widget _bloqueUbicacion(ThemeData t) {
    final suave = t.colorScheme.onSurfaceVariant;
    return ListenableBuilder(
      listenable: Listenable.merge([Ajustes.gimLat, Ajustes.gimLon, Ajustes.radio]),
      builder: (_, __) {
        final lat = Ajustes.gimLat.value;
        final lon = Ajustes.gimLon.value;
        final radio = Ajustes.radio.value;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              lat == null || lon == null
                  ? 'Sin definir'
                  : '${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}',
              style: TextStyle(
                color: suave,
                fontFamily: lat == null ? null : 'monospace',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _buscando ? null : _fijarUbicacion,
                    icon: const Icon(Icons.my_location, size: 20),
                    label: Text(_buscando ? 'Obteniendo ubicación…' : 'Fijar aquí'),
                  ),
                ),
                if (lat != null) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _quitarUbicacion,
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                    child: const Text('Quitar'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            Form(
              key: _claveCoord,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _latCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          decoration: const InputDecoration(labelText: 'Latitud'),
                          validator: (t) => _validarCoord(t, -90, 90),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _lonCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          decoration: const InputDecoration(labelText: 'Longitud'),
                          validator: (t) => _validarCoord(t, -180, 180),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _guardarCoordenadas,
                    icon: const Icon(Icons.save_outlined, size: 20),
                    label: const Text('Guardar coordenadas'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('Radio permitido para registrar entradas: ${radio.round()} m'),
            Slider(
              value: radio,
              min: 50,
              max: 500,
              divisions: 9,
              label: '${radio.round()} m',
              onChanged: (v) => Ajustes.radio.value = v,
              onChangeEnd: (v) => _prefs.setDouble('gimnasio.radio', v),
            ),
            Text(
              'Pulsa «Fijar aquí» estando dentro del gimnasio, o escribe las coordenadas a mano. '
              'Las entradas registradas más lejos que el radio se marcan como '
              'fuera del gimnasio. En computadora la ubicación es menos exacta: '
              'usa un radio mayor.',
              style: TextStyle(fontSize: 12, color: suave),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    // Esta pantalla se abre como ruta (Más → Ajustes) con MaterialPageRoute,
    // así que necesita su propio Scaffold: ListTile/SwitchListTile exigen un
    // ancestro Material y la ruta sola no lo aporta.
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        children: [
          Text('APARIENCIA', style: etiqueta(context)),
          const SizedBox(height: 4),
          ValueListenableBuilder<bool>(
            valueListenable: Ajustes.oscuro,
            builder: (_, oscuro, __) => SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tema oscuro'),
              subtitle: const Text('Se guarda y se aplica al abrir la app'),
              value: oscuro,
              onChanged: (v) {
                Ajustes.oscuro.value = v;
                _prefs.setBool('gimnasio.oscuro', v);
              },
            ),
          ),
          const SizedBox(height: 24),
          Text('GIMNASIO', style: etiqueta(context)),
          const SizedBox(height: 10),
          TextField(
            controller: _nombre,
            maxLength: 40,
            decoration: InputDecoration(
              labelText: 'Nombre que se muestra en el gimnasio',
              helperText: 'Mínimo 3 caracteres',
              errorText: _errorNombre,
            ),
            onChanged: _cambiarNombre,
          ),
          const SizedBox(height: 16),
          Text('UNIDAD DE PESO', style: etiqueta(context)),
          const SizedBox(height: 10),
          ValueListenableBuilder<String>(
            valueListenable: Ajustes.unidadPeso,
            builder: (_, u, __) => SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'kg', label: Text('Kilogramos')),
                ButtonSegment(value: 'lb', label: Text('Libras')),
              ],
              selected: {u},
              onSelectionChanged: (v) {
                Ajustes.unidadPeso.value = v.first;
                _prefs.setString('gimnasio.unidad_peso', v.first);
              },
            ),
          ),
          const SizedBox(height: 28),
          Text('UBICACIÓN DEL GIMNASIO', style: etiqueta(context)),
          const SizedBox(height: 10),
          _bloqueUbicacion(t),
          const SizedBox(height: 28),
          Text('PANTALLA DE INICIO', style: etiqueta(context)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pushReplacementNamed(Rutas.splash),
            icon: const Icon(Icons.replay, size: 20),
            label: const Text('Volver a mostrar el splash'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          ),
        ],
      ),
    );
  }
}
