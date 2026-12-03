// Widgets reutilizables: tarjetas, botones y pills.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'foto_socio.dart';
import 'tema.dart';

/// Tarjeta con sombra sutil.
class Superficie extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final VoidCallback? onTap;
  final double radius;
  final bool elevada; // si true, añade sombra

  const Superficie({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.onTap,
    this.radius = radioTarjeta,
    this.elevada = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = color ?? t.colorScheme.surface;
    final forma =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
    if (onTap == null) {
      return Container(
        padding: padding,
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: elevada ? sombraTarjeta(t.brightness) : null,
        ),
        child: child,
      );
    }
    return Card(
      color: c,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: forma,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Botón ancho y alto.
class BotonPrincipal extends StatelessWidget {
  final String texto;
  final IconData? icono;
  final VoidCallback? onPressed;
  final bool cargando;
  final Color? color;
  final Color? foreground;

  const BotonPrincipal({
    super.key,
    required this.texto,
    this.icono,
    this.onPressed,
    this.cargando = false,
    this.color,
    this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: cargando ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: color ?? t.colorScheme.primary,
          foregroundColor: foreground ?? t.colorScheme.onPrimary,
          disabledBackgroundColor: t.colorScheme.surfaceContainerHighest,
        ),
        child: cargando
            ? SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: foreground ?? t.colorScheme.onPrimary),
              )
            : icono == null
                ? Text(texto)
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icono, size: 20),
                      const SizedBox(width: 10),
                      Text(texto)
                    ],
                  ),
      ),
    );
  }
}

/// Pill de estado.
class PillEstado extends StatelessWidget {
  final String texto;
  final Color color;
  final IconData? icono;
  final bool fondoSolido;

  const PillEstado({
    super.key,
    required this.texto,
    required this.color,
    this.icono,
    this.fondoSolido = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: fondoSolido ? color : color.withAlpha(35),
        borderRadius: BorderRadius.circular(radioPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[
            Icon(icono, size: 13, color: fondoSolido ? Colors.white : color),
            const SizedBox(width: 5),
          ],
          Text(
            texto,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: fondoSolido ? Colors.white : color,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta de KPI.
class TarjetaStat extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final IconData icono;
  final Color? colorAcento;

  const TarjetaStat({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.icono,
    this.colorAcento,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = colorAcento ?? t.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.colorScheme.surface,
        borderRadius: BorderRadius.circular(radioTarjeta),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: c.withAlpha(25),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icono, size: 18, color: c),
          ),
          const SizedBox(height: 12),
          Text(
            valor,
            style: GoogleFonts.inter(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            etiqueta,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta de acceso rápido.
class TarjetaAcceso extends StatelessWidget {
  final IconData icono;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  const TarjetaAcceso({
    super.key,
    required this.icono,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = color ?? t.colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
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
                color: c.withAlpha(20),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icono, size: 22, color: c),
            ),
            const Spacer(),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// Título de pantalla.
class TituloPantalla extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final List<Widget> acciones;

  const TituloPantalla(
      {super.key,
      required this.titulo,
      this.subtitulo,
      this.acciones = const []});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: Theme.of(context).textTheme.headlineMedium),
              if (subtitulo != null) ...[
                const SizedBox(height: 4),
                Text(subtitulo!, style: etiqueta(context)),
              ],
            ],
          ),
        ),
        ...acciones,
      ],
    );
  }
}

/// Barra de búsqueda.
class BarraBusqueda extends StatelessWidget {
  final TextEditingController control;
  final String hint;
  final ValueChanged<String> onChanged;

  const BarraBusqueda({
    super.key,
    required this.control,
    required this.onChanged,
    this.hint = 'Buscar por nombre o teléfono',
  });

  @override
  Widget build(BuildContext context) => TextField(
        controller: control,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: const Icon(Icons.search, size: 22),
          suffixIcon: control.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () {
                    control.clear();
                    onChanged('');
                  },
                ),
        ),
      );
}

class ChipFiltro extends StatelessWidget {
  final String texto;
  final bool seleccionado;
  final VoidCallback onTap;

  const ChipFiltro({
    super.key,
    required this.texto,
    required this.seleccionado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: seleccionado
              ? t.colorScheme.primary
              : t.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(radioPill),
        ),
        child: Text(
          texto,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: seleccionado
                ? t.colorScheme.onPrimary
                : t.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Estado vacío.
class EstadoVacio extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String? detalle;
  final Widget? accion;

  const EstadoVacio({
    super.key,
    required this.icono,
    required this.titulo,
    this.detalle,
    this.accion,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: t.colorScheme.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child:
                  Icon(icono, size: 36, color: t.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            Text(titulo,
                style: t.textTheme.headlineSmall, textAlign: TextAlign.center),
            if (detalle != null) ...[
              const SizedBox(height: 6),
              Text(detalle!,
                  style: etiqueta(context), textAlign: TextAlign.center),
            ],
            if (accion != null) ...[const SizedBox(height: 20), accion!],
          ],
        ),
      ),
    );
  }
}

/// Skeleton loading.
class BloquesCarga extends StatelessWidget {
  final int cantidad;

  const BloquesCarga({super.key, this.cantidad = 5});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.surfaceContainerHighest;
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Column(
        children: [
          for (var i = 0; i < cantidad; i++) ...[
            Container(
              height: 80,
              decoration: BoxDecoration(
                color: c,
                borderRadius: BorderRadius.circular(radioTarjeta),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

/// Fila de socio.
class FilaSocio extends StatelessWidget {
  final String? foto;
  final String nombre;
  final String subtitulo;
  final String? estado;
  final bool estadoOk;
  final Widget? trailing;
  final VoidCallback? onTap;

  const FilaSocio({
    super.key,
    required this.foto,
    required this.nombre,
    required this.subtitulo,
    this.estado,
    this.estadoOk = true,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radioTarjeta),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                AvatarSocio(
                    foto: foto, nombre: nombre, tamano: 48, circular: true),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nombre,
                        style: GoogleFonts.inter(
                            fontSize: 16, fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitulo,
                        style: GoogleFonts.inter(
                            fontSize: 13,
                            color: t.colorScheme.onSurfaceVariant),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                trailing ??
                    (estado == null
                        ? Icon(Icons.chevron_right,
                            size: 22, color: t.colorScheme.onSurfaceVariant)
                        : PillEstado(
                            texto: estado!,
                            color: estadoOk ? exito : peligro,
                            icono:
                                estadoOk ? Icons.check_circle : Icons.warning,
                          )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Franja de estado.
class FranjaEstado extends StatelessWidget {
  final String texto;
  final String detalle;
  final bool ok;

  const FranjaEstado(
      {super.key, required this.texto, required this.detalle, this.ok = true});

  @override
  Widget build(BuildContext context) {
    final color = ok ? exito : peligro;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(radioTarjeta),
        border: Border.all(color: color.withAlpha(50), width: 1),
      ),
      child: Row(
        children: [
          Icon(ok ? Icons.check_circle : Icons.error, color: color, size: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(texto,
                    style: GoogleFonts.inter(
                        color: color,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2)),
                Text(detalle,
                    style: GoogleFonts.inter(
                        color: color.withAlpha(200),
                        fontSize: 13,
                        fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Cabecera de sección.
class CabeceraSeccion extends StatelessWidget {
  final String texto;
  final Widget? accion;

  const CabeceraSeccion({super.key, required this.texto, this.accion});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(texto, style: seccionHeader(context)),
          if (accion != null) accion!,
        ],
      ),
    );
  }
}
