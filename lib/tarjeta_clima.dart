// Widget del clima y recomendaciones.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'ajustes.dart';
import 'clima_api.dart';
import 'condiciones.dart';

/// Fila compacta del panel: resume el clima de un vistazo y, al tocarla,
/// muestra el consejo, la mejor hora para entrenar al aire libre y la fuente.
class TarjetaCondiciones extends StatefulWidget {
  const TarjetaCondiciones({super.key});

  @override
  State<TarjetaCondiciones> createState() => _EstadoTarjeta();
}

class _EstadoTarjeta extends State<TarjetaCondiciones> {
  Clima? _clima;
  String? _error;
  bool _cargando = true;
  bool _abierta = false;

  @override
  void initState() {
    super.initState();
    _consultar();
  }

  Future<void> _consultar({bool forzar = false}) async {
    setState(() {
      _cargando = true;
      _clima = null;
      _error = null;
    });

    Clima? clima;
    String? error;

    try {
      clima = await consultarClima(
        latitud: Ajustes.gimLat.value ?? latitudPredeterminada,
        longitud: Ajustes.gimLon.value ?? longitudPredeterminada,
        forzar: forzar,
      );
    } on TimeoutException {
      error = 'Se agotó el tiempo de espera. Intenta de nuevo.';
    } on http.ClientException {
      error = 'No se pudo conectar. Revisa la conexión.';
    } on FormatException {
      error = 'La respuesta del servicio no tiene el formato esperado.';
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    }

    if (!mounted) return;

    setState(() {
      _clima = clima;
      _error = error;
      _cargando = false;
    });
  }

  Color _color(Nivel n, ColorScheme esquema) => switch (n) {
        Nivel.frio => const Color(0xFF5B8DB8),
        Nivel.comodo => const Color(0xFF5E9C6B),
        Nivel.precaucion => const Color(0xFFC9A23E),
        Nivel.alto => const Color(0xFFD9762E),
        Nivel.peligro => esquema.error,
      };

  Widget _detalle(Clima c, ThemeData t, Color color) {
    final suave = t.colorScheme.onSurfaceVariant;
    final nivel = nivelPorSensacion(c.sensacion);
    final mejor = mejorHoraExterior(c.horas, c.horaActual);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(color: t.colorScheme.outline),
          const SizedBox(height: 10),
          Text(consejo(nivel, c.humedad), style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.schedule, size: 16, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(textoMejorHora(mejor, c.horaActual),
                    style: const TextStyle(fontSize: 13)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Temperatura real ${c.temperatura.toStringAsFixed(1)} °C · '
            '${Ajustes.hayUbicacion ? 'Clima en la ubicación del gimnasio' : 'Clima de La Paz. Fija la ubicación del gimnasio en Ajustes para datos exactos'}'
            ' · Datos: Open-Meteo',
            style: TextStyle(fontSize: 11, color: suave),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _cargando ? null : () => _consultar(forzar: true),
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Actualizar'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final suave = t.colorScheme.onSurfaceVariant;
    final clima = _clima;

    Widget encabezado;
    if (clima != null) {
      final nivel = nivelPorSensacion(clima.sensacion);
      final color = _color(nivel, t.colorScheme);
      encabezado = Row(
        children: [
          SizedBox(
            width: 56,
            child: Text('${clima.sensacion.round()}°',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tituloNivel(nivel),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: color)),
                const SizedBox(height: 2),
                Text('Para entrenar · humedad ${clima.humedad.round()} %',
                    style: TextStyle(fontSize: 12, color: suave)),
              ],
            ),
          ),
          Icon(_abierta ? Icons.expand_less : Icons.expand_more, size: 20, color: suave),
        ],
      );
    } else if (_error != null) {
      encabezado = Row(
        children: [
          Expanded(child: Text(_error!, style: TextStyle(fontSize: 13, color: suave))),
          TextButton(onPressed: () => _consultar(forzar: true), child: const Text('Reintentar')),
        ],
      );
    } else {
      encabezado = Row(
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Text('Consultando clima…', style: TextStyle(fontSize: 13, color: suave)),
        ],
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border.all(color: t.colorScheme.outline),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: clima == null ? null : () => setState(() => _abierta = !_abierta),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 160),
              alignment: Alignment.topCenter,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  encabezado,
                  if (_abierta && clima != null)
                    _detalle(clima, t, _color(nivelPorSensacion(clima.sensacion), t.colorScheme)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
