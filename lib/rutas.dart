// Rutas nombradas y argumentos de navegacion.

import 'package:flutter/material.dart';

import 'acceso.dart';
import 'ajustes.dart';
import 'avisos.dart';
import 'clases.dart';
import 'detalle_socio.dart';
import 'ejecucion_rutina.dart';
import 'formulario.dart';
import 'lista.dart';
import 'modulos.dart';
import 'pagos.dart';
import 'progreso.dart';
import 'qr.dart';
import 'reportes.dart';
import 'rutina.dart';
import 'sensores.dart';
import 'splash.dart';

/// Nombres de las rutas de la aplicación.
class Rutas {
  Rutas._();

  static const splash = '/splash';
  static const inicio = '/';
  static const lista = '/lista';
  static const formulario = '/formulario';
  static const rutina = '/rutina';
  static const socio = '/socio';
  static const escanear = '/escanear';
  static const qr = '/qr';
  static const pagos = '/pagos';
  static const avisos = '/avisos';
  static const reportes = '/reportes';
  static const clases = '/clases';
  static const progreso = '/progreso';
  static const ejecucion = '/ejecucion';
  static const ajustes = '/ajustes';
  static const sensores = '/sensores';
}

class ArgsLista {
  final Modulo modulo;
  const ArgsLista(this.modulo);
}

class ArgsFormulario {
  final Modulo modulo;
  final Map<String, Object?>? fila; // null = registro nuevo
  const ArgsFormulario(this.modulo, [this.fila]);
}

class ArgsRutina {
  final int rutinaId;
  final String nombre;
  const ArgsRutina(this.rutinaId, this.nombre);
}

class ArgsSocio {
  final int socioId;
  final String nombre;
  const ArgsSocio(this.socioId, this.nombre);
}

/// Tabla de rutas: convierte el nombre + argumentos en la pantalla destino.
Route<dynamic>? generarRuta(RouteSettings ajustes) {
  final args = ajustes.arguments;
  Widget destino;
  switch (ajustes.name) {
    case Rutas.splash:
      destino = const PantallaSplash();
    case Rutas.inicio:
      destino = const PantallaAcceso();
    case Rutas.lista:
      if (args is ArgsLista) {
        destino = PantallaLista(modulo: args.modulo);
        break;
      }
      destino = const PantallaAcceso();
    case Rutas.formulario:
      final a = args is ArgsFormulario
          ? args
          : ArgsFormulario(modulos.firstWhere((m) => m.tabla == 'socios'));
      destino = PantallaForm(modulo: a.modulo, fila: a.fila);
      break;
    case Rutas.rutina:
      if (args is ArgsRutina) {
        destino = PantallaRutina(rutinaId: args.rutinaId, nombre: args.nombre);
        break;
      }
      destino = const PantallaAcceso();
    case Rutas.ejecucion:
      if (args is ArgsRutina) {
        destino = PantallaEjecucionRutina(rutinaId: args.rutinaId, nombre: args.nombre);
        break;
      }
      destino = const PantallaAcceso();
    case Rutas.socio:
    case Rutas.qr:
    case Rutas.progreso:
      if (args is ArgsSocio) {
        destino = switch (ajustes.name) {
          Rutas.qr => PantallaQrSocio(socio: args),
          Rutas.progreso => PantallaProgreso(socio: args),
          _ => PantallaDetalleSocio(socio: args),
        };
        break;
      }
      destino = const PantallaAcceso();
    case Rutas.escanear:
      destino = const PantallaEscanear();
    case Rutas.pagos:
      destino = const PantallaPagos();
    case Rutas.avisos:
      destino = const PantallaAvisos();
    case Rutas.reportes:
      destino = const PantallaReportes();
    case Rutas.clases:
      destino = const PantallaClases();
    case Rutas.ajustes:
      destino = const PantallaAjustes();
    case Rutas.sensores:
      destino = const PantallaSensores();
    default:
      destino = const PantallaAcceso();
  }
  return MaterialPageRoute(settings: ajustes, builder: (_) => destino);
}
