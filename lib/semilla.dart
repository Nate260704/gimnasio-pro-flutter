// Datos iniciales para Firestore.

import 'util.dart';

Map<String, List<Map<String, Object?>>> datosSemilla() {
  final hoy = DateTime.now();
  const duracion = {1: 30, 2: 90, 3: 365}; // id de membresía -> días

  final membresias = [
    ['Mensual', 30, 450.0],
    ['Trimestral', 90, 1200.0],
    ['Anual', 365, 4000.0],
  ];

  final ejercicios = [
    ['Press de banca', 'Pecho'],
    ['Sentadilla', 'Piernas'],
    ['Peso muerto', 'Espalda'],
    ['Dominadas', 'Espalda'],
    ['Remo con barra', 'Espalda'],
    ['Press militar', 'Hombros'],
    ['Curl de bíceps', 'Brazos'],
    ['Fondos', 'Brazos'],
    ['Zancadas', 'Piernas'],
    ['Plancha', 'Core'],
    ['Caminadora', 'Cardio'],
  ];

  // nombre, teléfono, correo, nacimiento
  final socios = [
    ['Ana Martínez', '612 123 4501', 'ana.martinez@correo.com', '1995-03-14'],
    ['Luis Hernández', '612 123 4502', 'luis.hernandez@correo.com', '1990-07-22'],
    ['María Gómez', '612 123 4503', 'maria.gomez@correo.com', '1998-11-05'],
    ['Carlos Ramírez', '612 123 4504', 'carlos.ramirez@correo.com', '1987-01-30'],
    ['Sofía Torres', '612 123 4505', 'sofia.torres@correo.com', '2000-09-18'],
    ['Jorge Castro', '612 123 4506', 'jorge.castro@correo.com', '1993-05-09'],
    ['Fernanda Ruiz', '612 123 4507', 'fernanda.ruiz@correo.com', '1996-12-02'],
    ['Diego Morales', '612 123 4508', 'diego.morales@correo.com', '2002-04-27'],
  ];

  // posición del socio, id de membresía, días que faltan para vencer
  final planes = [
    [0, 1, 2], //   Ana      Mensual     vence en 2 días
    [1, 1, 5], //   Luis     Mensual     vence en 5 días
    [2, 2, 7], //   María    Trimestral  vence en 7 días
    [3, 1, 20], //  Carlos   Mensual     activo
    [4, 3, 200], // Sofía    Anual       activo
    [5, 2, 60], //  Jorge    Trimestral  activo
    [6, 1, -10], // Fernanda Mensual     vencida
    // Diego no tiene membresía
  ];

  return {
    'membresias': [
      for (var i = 0; i < membresias.length; i++)
        {
          'id': i + 1,
          'nombre': membresias[i][0],
          'duracion_dias': membresias[i][1],
          'precio': membresias[i][2],
        },
    ],
    'ejercicios': [
      for (var i = 0; i < ejercicios.length; i++)
        {'id': i + 1, 'nombre': ejercicios[i][0], 'grupo_muscular': ejercicios[i][1]},
    ],
    'entrenadores': [
      {'id': 1, 'nombre': 'Carla Mendoza', 'especialidad': 'Funcional y HIIT', 'telefono': null},
      {'id': 2, 'nombre': 'Rubén Salgado', 'especialidad': 'Fuerza', 'telefono': null},
    ],
    'clases': [
      {'id': 1, 'nombre': 'Spinning', 'entrenador_id': 1, 'dia': 'Lunes', 'hora': '07:00', 'cupo': 15},
      {'id': 2, 'nombre': 'HIIT', 'entrenador_id': 1, 'dia': 'Miércoles', 'hora': '18:30', 'cupo': 20},
      {'id': 3, 'nombre': 'Fuerza básica', 'entrenador_id': 2, 'dia': 'Viernes', 'hora': '19:00', 'cupo': 12},
    ],
    'socios': [
      for (var i = 0; i < socios.length; i++)
        {
          'id': i + 1,
          'nombre': socios[i][0],
          'telefono': socios[i][1],
          'correo': socios[i][2],
          'fecha_nacimiento': socios[i][3],
          'alta': fmtFecha(hoy.subtract(const Duration(days: 40))),
        },
    ],
    'socio_membresias': [
      for (var i = 0; i < planes.length; i++)
        {
          'id': i + 1,
          'socio_id': planes[i][0] + 1,
          'membresia_id': planes[i][1],
          'inicio': fmtFecha(hoy
              .add(Duration(days: planes[i][2]))
              .subtract(Duration(days: duracion[planes[i][1]]!))),
          'fin': fmtFecha(hoy.add(Duration(days: planes[i][2]))),
        },
    ],
  };
}
