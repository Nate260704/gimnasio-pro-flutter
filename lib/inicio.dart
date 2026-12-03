// Pantalla principal: saludo, clima, accesos rapidos y resumen.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sqflite/sqflite.dart';

import 'ajustes.dart';
import 'auth.dart';
import 'bd.dart';
import 'clima_api.dart';
import 'condiciones.dart';
import 'foto_socio.dart';
import 'nube.dart';
import 'rutas.dart';
import 'tema.dart';
import 'util.dart';
import 'widgets.dart';

class PantallaInicio extends StatefulWidget {
  final Perfil perfil;
  final VoidCallback irAsistencia;
  final VoidCallback irSocios;

  const PantallaInicio({
    super.key,
    required this.perfil,
    required this.irAsistencia,
    required this.irSocios,
  });

  @override
  State<PantallaInicio> createState() => _EstadoInicio();
}

class _EstadoInicio extends State<PantallaInicio> {
  List<Map<String, Object?>> _porVencer = [];
  List<Map<String, Object?>> _entradas = [];
  List<Map<String, Object?>> _clases = [];
  int _activos = 0;
  int _hoyEntradas = 0;
  double _ingresosMes = 0;
  bool _cargando = true;
  Clima? _clima;
  String _recomendacion = '';

  @override
  void initState() {
    super.initState();
    _cargar();
    _cargarClima();
    Nube.cambios.addListener(_cargar);
  }

  @override
  void dispose() {
    Nube.cambios.removeListener(_cargar);
    super.dispose();
  }

  Future<void> _cargar() async {
    final db = await BD.instancia.db;
    final socioId = widget.perfil.socioId;
    final filtro = socioId == null ? '' : 'WHERE s.id = ?';
    final argumentos = socioId == null ? const <Object?>[] : <Object?>[socioId];

    final porVencer = await db.rawQuery('''
      SELECT s.id, s.nombre, s.foto, MAX(sm.fin) AS fin FROM socios s
      JOIN socio_membresias sm ON sm.socio_id = s.id
      $filtro
      GROUP BY s.id HAVING fin BETWEEN date('now','localtime') AND date('now','localtime','+7 day')
      ORDER BY fin LIMIT 12''', argumentos);

    final entradas = await db.rawQuery('''
      SELECT a.fecha, s.id AS socio_id, s.nombre, s.foto FROM asistencias a
      JOIN socios s ON s.id = a.socio_id
      WHERE a.fecha LIKE date('now','localtime') || '%'
      ORDER BY a.fecha DESC LIMIT 12''');

    final clases = await db.rawQuery('''
      SELECT c.id, c.nombre, c.hora, c.dia, c.cupo,
        (SELECT COUNT(*) FROM clase_inscripciones i
         WHERE i.clase_id = c.id AND i.semana = ?) AS inscritos
      FROM clases c ORDER BY c.hora LIMIT 12''', [semanaDe(DateTime.now())]);

    final activos = Sqflite.firstIntValue(await db.rawQuery(
            "SELECT COUNT(DISTINCT socio_id) FROM socio_membresias WHERE fin >= date('now','localtime')")) ??
        0;

    final hoyEntradas = Sqflite.firstIntValue(await db.rawQuery(
            "SELECT COUNT(*) FROM asistencias WHERE fecha LIKE date('now','localtime') || '%'")) ??
        0;

    final mesActual = DateTime.now().toIso8601String().substring(0, 7);
    final ingresosMap = await db.rawQuery(
        "SELECT COALESCE(SUM(monto),0) AS total FROM pagos WHERE fecha LIKE ? || '%'",
        [mesActual]);
    final ingresos = (ingresosMap.first['total'] as num?)?.toDouble() ?? 0;

    if (!mounted) return;
    setState(() {
      _porVencer = porVencer;
      _entradas = entradas;
      _clases = clases;
      _activos = activos;
      _hoyEntradas = hoyEntradas;
      _ingresosMes = ingresos;
      _cargando = false;
    });
  }

  Future<void> _cargarClima() async {
    try {
      final lat = Ajustes.gimLat.value ?? latitudPredeterminada;
      final lon = Ajustes.gimLon.value ?? longitudPredeterminada;
      final c = await consultarClima(latitud: lat, longitud: lon);
      final r = recomendarEntrenamiento(c);
      if (mounted) {
        setState(() {
          _clima = c;
          _recomendacion = r;
        });
      }
    } catch (_) {
      // El clima es opcional; la app sigue funcionando sin él.
    }
  }

  String get _saludo {
    final h = DateTime.now().hour;
    if (h < 12) return 'Buenos días';
    if (h < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final esSocio = widget.perfil.esSocio;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        // === CABECERA: saludo + avatar ===
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_saludo,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: t.colorScheme.onSurfaceVariant,
                      )),
                  const SizedBox(height: 2),
                  ValueListenableBuilder<String>(
                    valueListenable: Ajustes.nombre,
                    builder: (_, nombre, __) => Text(
                      nombre,
                      style: GoogleFonts.inter(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.8,
                        height: 1.1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Tooltip(
              message: 'Ajustes',
              child: Material(
                color: Colors.transparent,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.pushNamed(context, Rutas.ajustes),
                  child: CircleAvatar(
                    radius: 24,
                    backgroundColor: t.colorScheme.primary.withAlpha(25),
                    child: Text(
                      widget.perfil.nombre.isNotEmpty
                          ? widget.perfil.nombre[0].toUpperCase()
                          : 'U',
                      style: GoogleFonts.inter(
                        color: t.colorScheme.primary,
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        // Estado de sincronización (solo personal)
        if (!esSocio) ...[
          const SizedBox(height: 12),
          ValueListenableBuilder<EstadoNube>(
            valueListenable: Nube.estado,
            builder: (_, e, __) => _estadoNube(e, t),
          ),
        ],

        const SizedBox(height: 20),

        // === TARJETA DE CLIMA (hero card) ===
        _TarjetaClima(clima: _clima, recomendacion: _recomendacion),

        const SizedBox(height: 24),

        CabeceraSeccion(texto: 'ACCESOS RÁPIDOS'),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.3,
          children: [
            TarjetaAcceso(
              icono: Icons.fingerprint,
              label: esSocio ? 'Registrar entrada' : 'Entradas hoy',
              onTap: widget.irAsistencia,
            ),
            if (esSocio) ...[
              TarjetaAcceso(
                icono: Icons.qr_code_scanner,
                label: 'Escanear QR',
                onTap: () => Navigator.pushNamed(context, Rutas.escanear),
                color: t.colorScheme.tertiary,
              ),
              TarjetaAcceso(
                icono: Icons.chat_bubble_outline,
                label: 'Avisos',
                onTap: () => Navigator.pushNamed(context, Rutas.avisos),
              ),
              TarjetaAcceso(
                icono: Icons.fitness_center_outlined,
                label: 'Clases',
                onTap: () => Navigator.pushNamed(context, Rutas.clases),
                color: t.colorScheme.tertiary,
              ),
            ] else ...[
              TarjetaAcceso(
                icono: Icons.people_outline,
                label: 'Socios',
                onTap: widget.irSocios,
              ),
              TarjetaAcceso(
                icono: Icons.fitness_center_outlined,
                label: 'Clases',
                onTap: () => Navigator.pushNamed(context, Rutas.clases),
                color: t.colorScheme.tertiary,
              ),
              TarjetaAcceso(
                icono: Icons.bar_chart,
                label: 'Reportes',
                onTap: () => Navigator.pushNamed(context, Rutas.reportes),
                color: t.colorScheme.tertiary,
              ),
            ],
          ],
        ),

        // === STATS (solo personal): grid 2x2 de KPIs ===
        if (!esSocio && !_cargando) ...[
          const SizedBox(height: 28),
          CabeceraSeccion(texto: 'RESUMEN DEL GIMNASIO'),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.1,
            children: [
              TarjetaStat(
                  etiqueta: 'Socios activos',
                  valor: '$_activos',
                  icono: Icons.people),
              TarjetaStat(
                  etiqueta: 'Entradas hoy',
                  valor: '$_hoyEntradas',
                  icono: Icons.fingerprint,
                  colorAcento: t.colorScheme.tertiary),
              TarjetaStat(
                  etiqueta: 'Ingresos del mes',
                  valor: '\$${_ingresosMes.toStringAsFixed(0)}',
                  icono: Icons.payments,
                  colorAcento: exito),
              TarjetaStat(
                  etiqueta: 'Por vencer',
                  valor: '${_porVencer.length}',
                  icono: Icons.event_busy,
                  colorAcento: peligro),
            ],
          ),
        ],

        if (!_cargando && _clases.isNotEmpty) ...[
          const SizedBox(height: 28),
          CabeceraSeccion(
            texto: 'CLASES DE HOY',
            accion: esSocio
                ? null
                : TextButton(
                    onPressed: () => Navigator.pushNamed(context, Rutas.clases),
                    child: const Text('Ver todas'),
                  ),
          ),
          SizedBox(
            height: 130,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _clases.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) => _TarjetaClase(_clases[i]),
            ),
          ),
        ],

        // === ENTRADAS DE HOY (solo personal): scroll horizontal ===
        if (!esSocio && !_cargando && _entradas.isNotEmpty) ...[
          const SizedBox(height: 28),
          CabeceraSeccion(
            texto: 'ENTRADAS DE HOY',
            accion: TextButton(
              onPressed: widget.irAsistencia,
              child: const Text('Ver todas'),
            ),
          ),
          SizedBox(
            height: 100,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _entradas.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final f = _entradas[i];
                final hora = '${f['fecha']}'.length >= 16
                    ? '${f['fecha']}'.substring(11, 16)
                    : '';
                return _TarjetaEntrada(
                    f['foto'] as String?, '${f['nombre']}', hora);
              },
            ),
          ),
        ],

        // === POR VENCER (scroll horizontal) ===
        if (!_cargando && _porVencer.isNotEmpty) ...[
          const SizedBox(height: 28),
          CabeceraSeccion(
              texto: esSocio ? 'MI MEMBRESÍA' : 'POR VENCER ESTA SEMANA'),
          SizedBox(
            height: 130,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _porVencer.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final f = _porVencer[i];
                return _TarjetaSocioVence(
                  f['foto'] as String?,
                  '${f['nombre']}',
                  fechaCorta('${f['fin']}'),
                  () => Navigator.pushNamed(
                    context,
                    Rutas.socio,
                    arguments:
                        ArgsSocio((f['id'] as num).toInt(), '${f['nombre']}'),
                  ),
                );
              },
            ),
          ),
        ],

        if (_cargando) ...[
          const SizedBox(height: 28),
          CabeceraSeccion(texto: 'CARGANDO…'),
          const BloquesCarga(cantidad: 4),
        ],
      ],
    );
  }

  Widget _estadoNube(EstadoNube e, ThemeData t) {
    final (texto, color) = switch (e) {
      EstadoNube.enLinea => ('Sincronizado', exito),
      EstadoNube.conectando => ('Conectando…', t.colorScheme.onSurfaceVariant),
      EstadoNube.sinConexion => (
          'Sin conexión · cambios en cola',
          t.colorScheme.primary
        ),
      EstadoNube.error => (Nube.mensajeError ?? 'Error de conexión', peligro),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withAlpha(15),
        borderRadius: BorderRadius.circular(radioPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(texto,
              style: GoogleFonts.inter(
                  fontSize: 12, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

// ============================================================
// TARJETAS ESPECÍFICAS DEL HOME
// ============================================================

class _TarjetaClima extends StatelessWidget {
  final Clima? clima;
  final String recomendacion;

  const _TarjetaClima({this.clima, this.recomendacion = ''});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    if (clima == null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: t.colorScheme.surface,
          borderRadius: BorderRadius.circular(radioTarjeta),
        ),
        child: Row(
          children: [
            Icon(Icons.cloud_off,
                color: t.colorScheme.onSurfaceVariant, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Text('Cargando clima de La Paz…',
                  style: GoogleFonts.inter(
                      color: t.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
    }

    final c = clima!;
    final hora = c.horaActual;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radioTarjeta),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            t.colorScheme.primary.withAlpha(25),
            t.colorScheme.surface,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.wb_sunny, size: 18, color: t.colorScheme.primary),
              const SizedBox(width: 8),
              Text('La Paz, B.C.S. · $hora:00',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: t.colorScheme.onSurfaceVariant,
                  )),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${c.temperatura.toStringAsFixed(0)}°',
                style: GoogleFonts.inter(
                  fontSize: 52,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -2,
                  height: 1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('C',
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: t.colorScheme.onSurfaceVariant,
                    )),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Sensación ${c.sensacion.toStringAsFixed(0)}°',
                      style: GoogleFonts.inter(
                          fontSize: 13, fontWeight: FontWeight.w600)),
                  Text('Humedad ${c.humedad.toStringAsFixed(0)}%',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: t.colorScheme.onSurfaceVariant,
                      )),
                ],
              ),
            ],
          ),
          if (recomendacion.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.colorScheme.primary.withAlpha(15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.lightbulb, size: 16, color: t.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(recomendacion,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: t.colorScheme.primary,
                        )),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TarjetaClase extends StatelessWidget {
  final Map<String, Object?> c;

  const _TarjetaClase(this.c);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cupo = (c['cupo'] as num?)?.toInt() ?? 0;
    final inscritos = (c['inscritos'] as num?)?.toInt() ?? 0;
    final libres = cupo - inscritos;

    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, Rutas.clases),
      child: Container(
        width: 140,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: t.colorScheme.surface,
          borderRadius: BorderRadius.circular(radioTarjeta),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: t.colorScheme.primary.withAlpha(20),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.fitness_center,
                  size: 20, color: t.colorScheme.primary),
            ),
            const Spacer(),
            Text('${c['nombre']}',
                style: GoogleFonts.inter(
                    fontSize: 14, fontWeight: FontWeight.w800),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text('${c['hora']}',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: t.colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                )),
            const SizedBox(height: 4),
            Text('$libres lugares',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: libres > 0 ? exito : peligro,
                )),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta compacta de socio que entró hoy (avatar + nombre + hora).
class _TarjetaEntrada extends StatelessWidget {
  final String? foto;
  final String nombre;
  final String hora;

  const _TarjetaEntrada(this.foto, this.nombre, this.hora);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      width: 160,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.colorScheme.surface,
        borderRadius: BorderRadius.circular(radioTarjeta),
      ),
      child: Row(
        children: [
          AvatarSocio(foto: foto, nombre: nombre, tamano: 36, circular: true),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(nombre,
                    style: GoogleFonts.inter(
                        fontSize: 13, fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(hora,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: t.colorScheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta de socio con membresía por vencer.
class _TarjetaSocioVence extends StatelessWidget {
  final String? foto;
  final String nombre;
  final String fechaVence;
  final VoidCallback onTap;

  const _TarjetaSocioVence(this.foto, this.nombre, this.fechaVence, this.onTap);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 150,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: t.colorScheme.surface,
          borderRadius: BorderRadius.circular(radioTarjeta),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AvatarSocio(foto: foto, nombre: nombre, tamano: 36, circular: true),
            const SizedBox(height: 10),
            Text(nombre,
                style: GoogleFonts.inter(
                    fontSize: 13, fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            PillEstado(
                texto: 'Vence $fechaVence',
                color: peligro,
                icono: Icons.event_busy),
          ],
        ),
      ),
    );
  }
}
