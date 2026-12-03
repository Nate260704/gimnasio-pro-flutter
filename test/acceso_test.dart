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
}
