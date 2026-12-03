// Login. Sin sesion muestra el formulario; con sesion abre la app.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'auth.dart';
import 'main.dart' show Principal;
import 'nube.dart';
import 'tema.dart';
import 'util.dart';
import 'widgets.dart';

class PantallaAcceso extends StatefulWidget {
  const PantallaAcceso({super.key});

  @override
  State<PantallaAcceso> createState() => _EstadoAcceso();
}

class _EstadoAcceso extends State<PantallaAcceso> {
  void _cambio() {
    final perfil = Autenticacion.cambios.value;
    if (perfil == null || perfil.esSocio) {
      Nube.detener();
    } else {
      Nube.iniciar();
    }
  }

  @override
  void initState() {
    super.initState();
    // Flutter lo llama una vez al insertar la pantalla; conecta la sesión con la nube.
    Autenticacion.cambios.addListener(_cambio);
    _cambio();
  }

  @override
  void dispose() {
    // Flutter lo llama al retirar el estado; aquí se elimina el listener.
    Autenticacion.cambios.removeListener(_cambio);
    super.dispose();
  }

  // @override señala que implementa el build heredado de State.
  @override
  // Flutter lo invoca para dibujar o actualizar la vista según la sesión actual.
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: Autenticacion.cargando,
        builder: (_, cargando, __) {
          if (cargando) {
            return Scaffold(
              body: Center(
                  child: CircularProgressIndicator(
                      color: Theme.of(context).colorScheme.primary)),
            );
          }
          return ValueListenableBuilder<Perfil?>(
            valueListenable: Autenticacion.cambios,
            builder: (_, perfil, __) => perfil == null
                ? const PantallaLogin()
                : Principal(perfil: perfil),
          );
        },
      );
}

class PantallaLogin extends StatefulWidget {
  const PantallaLogin({super.key});

  @override
  State<PantallaLogin> createState() => _EstadoLogin();
}

class _EstadoLogin extends State<PantallaLogin> {
  final _correo = TextEditingController();
  final _clave = TextEditingController();
  bool _entrando = false;
  bool _verClave = false;

  @override
  void dispose() {
    // Flutter lo llama al retirar el formulario; libera sus controladores de texto.
    _correo.dispose();
    _clave.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (_correo.text.trim().isEmpty || _clave.text.isEmpty) {
      aviso(context, 'Escribe tu correo y contraseña.');
      return;
    }
    final malCorreo = Validar.correo(_correo.text.trim());
    if (malCorreo != null) {
      aviso(context, malCorreo);
      return;
    }
    if (_clave.text.length < 6) {
      aviso(context, 'La contraseña debe tener al menos 6 caracteres.');
      return;
    }
    setState(() => _entrando = true);
    final error = await Autenticacion.entrar(_correo.text, _clave.text);
    if (mounted) setState(() => _entrando = false);
    if (error != null && mounted) aviso(context, error);
  }

  Future<void> _entrarSocio({String nombreInicial = ''}) async {
    final nombre = TextEditingController(text: nombreInicial);
    final clave = TextEditingController();
    var verClave = false;
    final credenciales = await showDialog<(String, String)>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Acceso de socio'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Ingresa tu nombre y la contraseña compartida de socios. '
                  'No necesitas correo.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nombre,
                  autofocus: nombreInicial.isEmpty,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration:
                      const InputDecoration(labelText: 'Nombre del socio'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: clave,
                  obscureText: !verClave,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => Navigator.of(dialogContext)
                      .pop((nombre.text.trim(), clave.text)),
                  decoration: InputDecoration(
                    labelText: 'Contraseña de socios',
                    suffixIcon: IconButton(
                      tooltip: verClave
                          ? 'Ocultar contraseña'
                          : 'Mostrar contraseña',
                      icon: Icon(
                          verClave ? Icons.visibility_off : Icons.visibility),
                      onPressed: () =>
                          setDialogState(() => verClave = !verClave),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext)
                  .pop((nombre.text.trim(), clave.text)),
              child: const Text('Entrar'),
            ),
          ],
        ),
      ),
    );
    nombre.dispose();
    clave.dispose();
    if (credenciales == null || !mounted) return;

    setState(() => _entrando = true);
    final error = await Autenticacion.entrarSocio(
      credenciales.$1,
      credenciales.$2,
    );
    if (mounted) setState(() => _entrando = false);
    if (error != null && mounted) aviso(context, error);
  }

  Future<void> _entrarAdmin(String email, String pass,
      {bool crear = true}) async {
    _correo.text = email;
    _clave.text = pass;
    setState(() => _entrando = true);
    final error = await (crear
        ? Autenticacion.entrarDemo(email, pass)
        : Autenticacion.entrar(email, pass));
    if (mounted) setState(() => _entrando = false);
    if (error != null && mounted) aviso(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              t.colorScheme.surface,
              t.scaffoldBackgroundColor,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Logo
                    Align(
                      alignment: Alignment.center,
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: t.colorScheme.primary.withAlpha(15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Image.asset(
                            'assets/imagenes/logo.png',
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.fitness_center,
                              size: 36,
                              color: t.colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    Text(
                      'Gimnasio La Paz',
                      style: GoogleFonts.inter(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.8,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Inicia sesion para continuar',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Correo
                    TextField(
                      controller: _correo,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      style: GoogleFonts.inter(
                          fontSize: 16, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        labelText: 'Correo del personal',
                        prefixIcon: const Icon(Icons.mail_outline, size: 22),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Contrasena
                    TextField(
                      controller: _clave,
                      obscureText: !_verClave,
                      onSubmitted: (_) => _entrar(),
                      style: GoogleFonts.inter(
                          fontSize: 16, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        labelText: 'Contraseña del personal',
                        prefixIcon: const Icon(Icons.lock_outline, size: 22),
                        suffixIcon: IconButton(
                          icon: Icon(
                              _verClave
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              size: 22),
                          onPressed: () =>
                              setState(() => _verClave = !_verClave),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Boton Entrar
                    BotonPrincipal(
                      texto: 'Entrar',
                      cargando: _entrando,
                      onPressed: _entrar,
                    ),

                    // Error
                    ValueListenableBuilder<String?>(
                      valueListenable: Autenticacion.error,
                      builder: (_, e, __) => e == null
                          ? const SizedBox.shrink()
                          : Container(
                              margin: const EdgeInsets.only(top: 12),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: peligro.withAlpha(20),
                                borderRadius:
                                    BorderRadius.circular(radioTarjeta),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.error_outline,
                                      size: 18, color: peligro),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      e,
                                      style: GoogleFonts.inter(
                                        color: peligro,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),

                    // Accesos por tipo de cuenta.
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                            child: Divider(
                                color: t.colorScheme.outline.withAlpha(60))),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'Acceso de socio',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: t.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Expanded(
                            child: Divider(
                                color: t.colorScheme.outline.withAlpha(60))),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Tarjetas de cuentas demo
                    _TarjetaDemo(
                      icono: Icons.fitness_center,
                      nombre: 'Ana Martínez',
                      rol: 'Socia',
                      desc: 'entra con su nombre y la clave de socios',
                      color: t.colorScheme.primary,
                      onTap: () => _entrarSocio(nombreInicial: 'Ana Martínez'),
                      cargando: _entrando,
                    ),
                    TextButton.icon(
                      onPressed: _entrando ? null : () => _entrarSocio(),
                      icon: const Icon(Icons.person_search_outlined),
                      label:
                          const Text('¿Eres otro socio? Entra con tu nombre'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Divider(
                            color: t.colorScheme.outline.withAlpha(60),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'Personal y administración',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: t.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Divider(
                            color: t.colorScheme.outline.withAlpha(60),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _TarjetaDemo(
                      icono: Icons.people,
                      nombre: 'Carla Mendoza',
                      rol: 'Personal',
                      desc: 'gestiona socios, rutinas y entradas',
                      color: t.colorScheme.primary,
                      onTap: () => _entrarAdmin('carla@correo.com', '123456'),
                      cargando: _entrando,
                    ),
                    const SizedBox(height: 10),
                    _TarjetaDemo(
                      icono: Icons.shield,
                      nombre: 'Admin',
                      rol: 'Admin',
                      desc: 'acceso total a reportes y configuracion',
                      color: t.colorScheme.primary,
                      onTap: () => _entrarAdmin('admin@correo.com', '123456',
                          crear: false),
                      cargando: _entrando,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TarjetaDemo extends StatelessWidget {
  final IconData icono;
  final String nombre;
  final String rol;
  final String desc;
  final Color color;
  final VoidCallback onTap;
  final bool cargando;

  const _TarjetaDemo({
    required this.icono,
    required this.nombre,
    required this.rol,
    required this.desc,
    required this.color,
    required this.onTap,
    required this.cargando,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return GestureDetector(
      onTap: cargando ? null : onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: t.colorScheme.surface,
          borderRadius: BorderRadius.circular(radioTarjeta),
          border: Border.all(color: t.colorScheme.outline.withAlpha(30)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withAlpha(20),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icono, size: 20, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        nombre,
                        style: GoogleFonts.inter(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: color.withAlpha(25),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          rol,
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    desc,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right,
                size: 20, color: t.colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
