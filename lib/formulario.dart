// Formulario generico para crear y editar registros.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'bd.dart';
import 'foto_socio.dart';
import 'modulos.dart';
import 'nube.dart';
import 'util.dart';
import 'widgets.dart';

class PantallaForm extends StatefulWidget {
  final Modulo modulo;
  final Map<String, Object?>? fila;

  const PantallaForm({super.key, required this.modulo, this.fila});

  @override
  State<PantallaForm> createState() => _EstadoForm();
}

class _EstadoForm extends State<PantallaForm> {
  final _clave = GlobalKey<FormState>();
  final _ctrl = <String, TextEditingController>{};
  final _valor = <String, Object?>{};
  final _opciones = <String, List<Map<String, Object?>>>{};
  bool _listo = false;
  bool _guardando = false;

  bool get _nuevo => widget.fila == null;

  @override
  void initState() {
    super.initState();
    _iniciar();
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _iniciar() async {
    // Los campos se preparan sin esperar a la base. Así el formulario aparece
    // al instante al tocar "Nuevo socio" y nunca se queda en el skeleton.
    for (final c in widget.modulo.campos) {
      var actual = widget.fila?[c.clave];
      if (actual == null && c.hoy) actual = fmtFecha(DateTime.now());
      _valor[c.clave] = actual;
      if (c.tipo != Tipo.relacion && c.tipo != Tipo.opcion && c.tipo != Tipo.foto) {
        _ctrl[c.clave] = TextEditingController(text: actual?.toString() ?? '');
      }
    }
    if (mounted) setState(() => _listo = true);

    // Solo los desplegables de relación necesitan la base; se cargan aparte y
    // un fallo ahí no bloquea ni cierra la pantalla.
    for (final c in widget.modulo.campos.where((x) => x.tipo == Tipo.relacion)) {
      try {
        final db = await BD.instancia.db;
        final ops =
            await db.query(c.tabla!, columns: ['id', 'nombre'], orderBy: 'nombre');
        if (mounted) setState(() => _opciones[c.clave] = ops);
      } catch (e) {
        debugPrint('Error al cargar opciones de ${c.clave}: $e');
      }
    }
  }

  Future<void> _elegir(Campo c) async {
    final ctrl = _ctrl[c.clave]!;
    if (c.tipo == Tipo.fecha) {
      final f = await showDatePicker(
        context: context,
        initialDate: DateTime.tryParse(ctrl.text) ?? DateTime.now(),
        firstDate: DateTime(1940),
        lastDate: DateTime(2100),
      );
      if (f != null) ctrl.text = fmtFecha(f);
    } else {
      final h = await showTimePicker(context: context, initialTime: TimeOfDay.now());
      if (h != null) ctrl.text = '${dos(h.hour)}:${dos(h.minute)}';
    }
  }

  Widget _campo(Campo c) {
    if (c.tipo == Tipo.foto) {
      return SelectorFoto(
        foto: _valor[c.clave] as String?,
        nombre: _ctrl['nombre']?.text ?? '',
        onChanged: (f) => setState(() => _valor[c.clave] = f),
      );
    }
    if (c.tipo == Tipo.relacion) {
      final ops = _opciones[c.clave] ?? [];
      return DropdownButtonFormField<int>(
        initialValue: _valor[c.clave] as int?,
        isExpanded: true,
        decoration: InputDecoration(labelText: c.etiqueta),
        items: [
          if (!c.obligatorio) const DropdownMenuItem<int>(value: null, child: Text('Ninguno')),
          for (final o in ops)
            DropdownMenuItem<int>(value: o['id'] as int, child: Text('${o['nombre']}')),
        ],
        onChanged: (v) => _valor[c.clave] = v,
        validator: (v) => c.obligatorio && v == null ? 'Requerido' : null,
      );
    }
    if (c.tipo == Tipo.opcion) {
      final actual = _valor[c.clave];
      return DropdownButtonFormField<String>(
        initialValue: c.opciones.contains(actual) ? actual as String : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: c.etiqueta),
        items: [for (final o in c.opciones) DropdownMenuItem<String>(value: o, child: Text(o))],
        onChanged: (v) => _valor[c.clave] = v,
        validator: (v) => c.obligatorio && v == null ? 'Requerido' : null,
      );
    }
    final esFechaHora = c.tipo == Tipo.fecha || c.tipo == Tipo.hora;
    final esNumero = c.tipo == Tipo.entero || c.tipo == Tipo.decimal;
    return TextFormField(
      controller: _ctrl[c.clave],
      readOnly: esFechaHora,
      keyboardType: esNumero ? const TextInputType.numberWithOptions(decimal: true) : null,
      decoration: InputDecoration(
        labelText: c.etiqueta,
        suffixIcon: esFechaHora
            ? Icon(c.tipo == Tipo.fecha ? Icons.calendar_today_outlined : Icons.schedule, size: 20)
            : null,
      ),
      onTap: esFechaHora ? () => _elegir(c) : null,
      validator: (v) {
        final t = (v ?? '').trim();
        if (t.isEmpty) return c.obligatorio ? 'Requerido' : null;
        if (c.tipo == Tipo.entero && int.tryParse(t) == null) return 'Número entero';
        if (c.tipo == Tipo.decimal && double.tryParse(t.replaceAll(',', '.')) == null) {
          return 'Número inválido';
        }
        return c.validar?.call(t);
      },
    );
  }

  Future<void> _guardar() async {
    if (_guardando || !_clave.currentState!.validate()) return;
    setState(() => _guardando = true);
    final v = <String, Object?>{};
    for (final c in widget.modulo.campos) {
      if (c.tipo == Tipo.relacion || c.tipo == Tipo.opcion || c.tipo == Tipo.foto) {
        v[c.clave] = _valor[c.clave];
        continue;
      }
      final t = _ctrl[c.clave]!.text.trim();
      if (c.tipo == Tipo.entero) {
        v[c.clave] = int.tryParse(t);
      } else if (c.tipo == Tipo.decimal) {
        v[c.clave] = double.tryParse(t.replaceAll(',', '.'));
      } else {
        v[c.clave] = t.isEmpty ? null : t;
      }
    }
    try {
      final db = await BD.instancia.db;
      await widget.modulo.preparar?.call(db, v, _nuevo,
          _nuevo ? null : (widget.fila!['id'] as num).toInt());
      await Nube.guardar(
        widget.modulo.tabla,
        v,
        id: _nuevo ? null : (widget.fila!['id'] as num).toInt(),
      );
      if (mounted) Navigator.pop(context, true);
    } on ErrorValidacion catch (e) {
      if (mounted) aviso(context, e.mensaje);
    } catch (e) {
      final detalle = e is FirebaseException ? '${e.code}: ${e.message}' : '$e';
      debugPrint('Error al guardar ${widget.modulo.tabla}: $detalle');
      if (mounted) aviso(context, 'No se pudo guardar: $detalle');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _eliminar() async {
    final ok = await confirmar(context, 'Eliminar ${widget.modulo.singular}',
        'Se borrará "${widget.fila!['_t']}". Esta acción no se puede deshacer.');
    if (!ok || !mounted) return;
    try {
      await Nube.eliminar(widget.modulo.tabla, (widget.fila!['id'] as num).toInt());
      if (mounted) Navigator.pop(context, true);
    } on ErrorRelacionados {
      if (mounted) aviso(context, 'No se puede eliminar: tiene registros relacionados.');
    } catch (_) {
      if (mounted) aviso(context, 'No se pudo eliminar. Revisa la conexión.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.modulo;
    return Scaffold(
      appBar: AppBar(
        title: Text(_nuevo ? 'Nuevo ${m.singular}' : 'Editar ${m.singular}'),
        actions: [
          if (!_nuevo)
            IconButton(
              tooltip: 'Eliminar',
              icon: const Icon(Icons.delete_outline),
              onPressed: _eliminar,
            ),
        ],
      ),
      body: SafeArea(
        child: !_listo
            ? const Padding(padding: EdgeInsets.all(20), child: BloquesCarga(cantidad: 4))
            : Form(
                key: _clave,
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    for (final c in m.campos) ...[_campo(c), const SizedBox(height: 14)],
                    const SizedBox(height: 10),
                    _guardando
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        : BotonPrincipal(texto: 'Guardar', icono: Icons.check, onPressed: _guardar),
                  ],
                ),
              ),
      ),
    );
  }
}
