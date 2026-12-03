import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:gimnasio/acceso.dart';
import 'package:gimnasio/tema.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('el login muestra las cuentas demo y mantiene el logo cuadrado',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: const PantallaLogin(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gimnasio La Paz'), findsOneWidget);
    expect(find.text('Ana Martínez'), findsOneWidget);
    expect(find.text('Carla Mendoza'), findsOneWidget);
    expect(find.text('Admin'), findsNWidgets(2));

    final logo = find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.constraints ==
              const BoxConstraints.tightFor(width: 72, height: 72),
    );
    expect(logo, findsOneWidget);
    expect(tester.getSize(logo), const Size(72, 72));
  });

  testWidgets('no prellena credenciales del personal con la cuenta del socio',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: const PantallaLogin(),
      ),
    );
    await tester.pumpAndSettle();

    final campos =
        tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(campos, hasLength(2));
    expect(campos[0].controller?.text, isEmpty);
    expect(campos[1].controller?.text, isEmpty);
    expect(find.text('Correo del personal'), findsOneWidget);
    expect(find.text('Contraseña del personal'), findsOneWidget);
  });

  testWidgets('el acceso de socio pide su nombre y la clave compartida',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: const PantallaLogin(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ana Martínez'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Acceso de socio'),
      ),
      findsOneWidget,
    );
    expect(find.text('Contraseña de socios'), findsOneWidget);
    final campos = tester.widgetList<TextField>(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
    );
    expect(campos.first.controller?.text, 'Ana Martínez');
    expect(campos.last.obscureText, isTrue);
  });
}
