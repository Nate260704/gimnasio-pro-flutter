// Menu de opciones: perfil, operacion y configuracion.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'auth.dart';
import 'modulos.dart';
import 'nube.dart';
import 'rutas.dart';
import 'tema.dart';
import 'util.dart';
import 'widgets.dart';

class PantallaMas extends StatelessWidget {
  final Perfil perfil;
  final VoidCallback irSocios;
  const PantallaMas({super.key, required this.perfil, required this.irSocios});

  Future<void> _salir(BuildContext context) async {
    final ok = await confirmar(context, 'Cerrar sesión',
        perfil.esSocio
            ? 'Podrás volver a entrar con tu nombre y contraseña.'
            : 'Podrás volver a entrar con tu correo y contraseña.',
        si: 'Salir');
    if (ok && context.mounted) await Autenticacion.salir();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);

    final operacion = <_OpcionMenu>[
      if (perfil.esSocio) ...[
        _OpcionMenu(Icons.qr_code_scanner, 'Escanear QR', 'Verifica tu entrada', Rutas.escanear),
        _OpcionMenu(Icons.chat_bubble_outline, 'Avisos', 'Mensajes del gimnasio', Rutas.avisos),
      ] else ...[
        _OpcionMenu(Icons.people_outline, 'Socios', 'Fichas, fotos y membresías', null),
        _OpcionMenu(Icons.qr_code_scanner, 'Escanear QR', 'Verificar a la entrada', Rutas.escanear),
        _OpcionMenu(Icons.payments_outlined, 'Pagos', 'Cobros y renovaciones', Rutas.pagos),
        _OpcionMenu(Icons.chat_bubble_outline, 'Avisos', 'Mensajes de vencimiento', Rutas.avisos),
        _OpcionMenu(Icons.fitness_center_outlined, 'Clases', 'Cupos e inscripciones', Rutas.clases),
        if (perfil.esAdmin)
          _OpcionMenu(Icons.bar_chart_outlined, 'Reportes', 'Asistencia e ingresos', Rutas.reportes),
      ],
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Más')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: t.colorScheme.surface,
              borderRadius: BorderRadius.circular(radioTarjeta),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: t.colorScheme.primary.withAlpha(25),
                  child: Text(
                    perfil.nombre.isNotEmpty ? perfil.nombre[0].toUpperCase() : 'U',
                    style: GoogleFonts.inter(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: t.colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(perfil.nombre,
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          )),
                      const SizedBox(height: 2),
                      Text(perfil.correo,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: t.colorScheme.onSurfaceVariant,
                          )),
                      const SizedBox(height: 6),
                      PillEstado(
                        texto: perfil.rolTexto,
                        color: t.colorScheme.primary,
                        icono: Icons.shield,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // === OPERACIÓN ===
          if (operacion.isNotEmpty) ...[
            const SizedBox(height: 28),
            CabeceraSeccion(texto: 'OPERACIÓN'),
            _ListaOpciones(
              opciones: operacion,
              onTap: (op) {
                if (op.ruta == null) {
                  irSocios();
                } else {
                  Navigator.pushNamed(context, op.ruta!);
                }
              },
            ),
          ],

          // === GESTIÓN (solo admin) ===
          if (!perfil.esSocio && perfil.esAdmin) ...[
            const SizedBox(height: 28),
            CabeceraSeccion(texto: 'GESTIÓN'),
            _ListaOpciones(
              opciones: modulos
                  .map((m) => _OpcionMenu(Icons.tune_outlined, m.titulo, 'Catálogo de ${m.titulo.toLowerCase()}', null))
                  .toList(),
              onTap: (op) {
                final m = modulos.firstWhere((m) => m.titulo == op.titulo);
                Navigator.pushNamed(context, Rutas.lista, arguments: ArgsLista(m));
              },
            ),
          ],

          // === CONFIGURACIÓN ===
          const SizedBox(height: 28),
          CabeceraSeccion(texto: 'CONFIGURACIÓN'),
          _ListaOpciones(
            opciones: [
              _OpcionMenu(Icons.sensors, 'Sensores', 'Acelerómetro, giroscopio, GPS y cámara', Rutas.sensores),
              _OpcionMenu(Icons.settings_outlined, 'Ajustes', 'Tema, nombre y ubicación', Rutas.ajustes),
              _OpcionMenu(Icons.logout, 'Cerrar sesión',
                  perfil.esSocio ? 'Sesión de socio' : perfil.correo, null),
            ],
            onTap: (op) {
              if (op.titulo == 'Cerrar sesión') {
                _salir(context);
              } else if (op.ruta != null) {
                Navigator.pushNamed(context, op.ruta!);
              }
            },
          ),

          const SizedBox(height: 20),
          // Estado de sincronización
          if (!perfil.esSocio) ...[
            ValueListenableBuilder<EstadoNube>(
              valueListenable: Nube.estado,
              builder: (_, e, __) {
                final (texto, color) = switch (e) {
                  EstadoNube.enLinea => ('Sincronizado', exito),
                  EstadoNube.conectando => ('Conectando…', t.colorScheme.onSurfaceVariant),
                  EstadoNube.sinConexion => ('Sin conexión · cambios en cola', t.colorScheme.primary),
                  EstadoNube.error => (Nube.mensajeError ?? 'Error de conexión', peligro),
                };
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: color.withAlpha(15),
                    borderRadius: BorderRadius.circular(radioPill),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 7, height: 7,
                        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Text(texto,
                          style: GoogleFonts.inter(
                            fontSize: 12, fontWeight: FontWeight.w700, color: color,
                          )),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
          ],
          Text('Gimnasio La Paz · v2.0',
              style: GoogleFonts.inter(
                fontSize: 11, fontWeight: FontWeight.w600,
                color: t.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

/// Modelo de opción de menú.
class _OpcionMenu {
  final IconData icono;
  final String titulo;
  final String detalle;
  final String? ruta;
  const _OpcionMenu(this.icono, this.titulo, this.detalle, this.ruta);
}

/// Lista de opciones como tarjetas con iconos en contenedores coloreados.
class _ListaOpciones extends StatelessWidget {
  final List<_OpcionMenu> opciones;
  final void Function(_OpcionMenu) onTap;

  const _ListaOpciones({required this.opciones, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: t.colorScheme.surface,
        borderRadius: BorderRadius.circular(radioTarjeta),
      ),
      child: Column(
        children: [
          for (var i = 0; i < opciones.length; i++) ...[
            _FilaOpcion(opcion: opciones[i], onTap: () => onTap(opciones[i])),
            if (i < opciones.length - 1)
              Padding(
                padding: const EdgeInsets.only(left: 64),
                child: Divider(height: 1, color: t.colorScheme.outline.withAlpha(40)),
              ),
          ],
        ],
      ),
    );
  }
}

class _FilaOpcion extends StatelessWidget {
  final _OpcionMenu opcion;
  final VoidCallback onTap;

  const _FilaOpcion({required this.opcion, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radioTarjeta),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: t.colorScheme.primary.withAlpha(15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(opcion.icono, size: 20, color: t.colorScheme.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(opcion.titulo,
                        style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text(opcion.detalle,
                        style: GoogleFonts.inter(
                          fontSize: 13, color: t.colorScheme.onSurfaceVariant,
                        )),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 22, color: t.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
