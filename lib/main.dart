// Punto de entrada. Carga ajustes y arranca la app.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajustes.dart';
import 'asistencia.dart';
import 'auth.dart';
import 'entradas.dart';
import 'inicio.dart';
import 'mas.dart';
import 'modulos.dart';
import 'rutas.dart';
import 'socios.dart';
import 'tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = SharedPreferencesAsync();
  Ajustes.oscuro.value = await prefs.getBool('gimnasio.oscuro') ?? true;
  Ajustes.nombre.value = await prefs.getString('gimnasio.nombre') ?? 'Gimnasio La Paz';
  Ajustes.gimLat.value = await prefs.getDouble('gimnasio.lat') ?? 24.1422;
  Ajustes.gimLon.value = await prefs.getDouble('gimnasio.lon') ?? -110.3128;
  Ajustes.radio.value = await prefs.getDouble('gimnasio.radio') ?? 150;
  Ajustes.unidadPeso.value = await prefs.getString('gimnasio.unidad_peso') ?? 'kg';
  runApp(const AppGimnasio());
}

class AppGimnasio extends StatelessWidget {
  const AppGimnasio({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: Ajustes.oscuro,
      builder: (_, oscuro, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Gimnasio La Paz',
        theme: construirTema(Brightness.light),
        darkTheme: construirTema(Brightness.dark),
        themeMode: oscuro ? ThemeMode.dark : ThemeMode.light,
        initialRoute: Rutas.splash,
        onGenerateRoute: generarRuta,
      ),
    );
  }
}

class Principal extends StatefulWidget {
  final Perfil perfil;

  const Principal({super.key, required this.perfil});

  @override
  State<Principal> createState() => _EstadoPrincipal();
}

class _EstadoPrincipal extends State<Principal> {
  int _tab = 0;

  bool get _esSocio => widget.perfil.esSocio;

  List<Widget> get _paginas {
    final inicio = PantallaInicio(
      perfil: widget.perfil,
      irAsistencia: () => setState(() => _tab = _esSocio ? 1 : 2),
      irSocios: () => setState(() => _tab = _esSocio ? 0 : 1),
    );
    if (_esSocio) {
      return [
        inicio,
        PantallaAsistencia(socioId: widget.perfil.socioId),
        PantallaMas(perfil: widget.perfil, irSocios: () {}),
      ];
    }
    return [
      inicio,
      PantallaSocios(perfil: widget.perfil),
      const PantallaEntradas(),
      PantallaMas(perfil: widget.perfil, irSocios: () => setState(() => _tab = 1)),
    ];
  }

  List<NavigationDestination> get _destinos => _esSocio
      ? const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Inicio'),
          NavigationDestination(
              icon: Icon(Icons.fingerprint_outlined),
              selectedIcon: Icon(Icons.fingerprint),
              label: 'Mi entrada'),
          NavigationDestination(
              icon: Icon(Icons.more_horiz_outlined),
              selectedIcon: Icon(Icons.more_horiz),
              label: 'Más'),
        ]
      : const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Inicio'),
          NavigationDestination(
              icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'Socios'),
          NavigationDestination(
              icon: Icon(Icons.how_to_reg_outlined),
              selectedIcon: Icon(Icons.how_to_reg),
              label: 'Entradas'),
          NavigationDestination(
              icon: Icon(Icons.more_horiz_outlined),
              selectedIcon: Icon(Icons.more_horiz),
              label: 'Más'),
        ];

  Future<void> _nuevoSocio() async {
    final modulo = modulos.firstWhere((m) => m.tabla == 'socios');
    await Navigator.pushNamed(
      context,
      Rutas.formulario,
      arguments: ArgsFormulario(modulo),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paginas = _paginas;
    final tab = _tab.clamp(0, paginas.length - 1);
    return Scaffold(
      body: SizedBox.expand(child: paginas[tab]),
      floatingActionButton: !_esSocio && tab == 1
          ? FloatingActionButton.extended(
              onPressed: _nuevoSocio,
              icon: const Icon(Icons.person_add_alt),
              label: const Text('Nuevo socio'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: _destinos,
      ),
    );
  }
}
