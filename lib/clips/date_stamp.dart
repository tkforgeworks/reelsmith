import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// How the date stamp is written.
enum StampFormat { monthFirstSlashes, monthFirstDashes, dayMonthName }

/// The stamp text for [day]: `12/21/26`, `12-21-26` or `21 DEC 26`.
String stampText(
  DateTime day, [
  StampFormat format = StampFormat.dayMonthName,
]) {
  const months = [
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', //
    'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
  ];
  String two(int n) => (n % 100).toString().padLeft(2, '0');
  final (y, m, d) = (two(day.year), two(day.month), two(day.day));
  return switch (format) {
    StampFormat.monthFirstSlashes => '$m/$d/$y',
    StampFormat.monthFirstDashes => '$m-$d-$y',
    StampFormat.dayMonthName => '$d ${months[day.month - 1]} $y',
  };
}

/// Draws the date stamp as a PNG with Flutter's own text rendering, so the
/// video engine needs no text rendering of its own.
Future<List<int>> renderDateStamp(String text) async {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(
        color: Color(0xFFFFFFFF),
        fontSize: 44,
        fontWeight: FontWeight.w600,
        letterSpacing: 2,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  const padX = 24.0, padY = 12.0;
  final w = (painter.width + padX * 2).ceil();
  final h = (painter.height + padY * 2).ceil();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRRect(
    RRect.fromLTRBR(
      0,
      0,
      w.toDouble(),
      h.toDouble(),
      const Radius.circular(10),
    ),
    Paint()..color = const Color(0xB3000000),
  );
  painter.paint(canvas, const Offset(padX, padY));
  final image = await recorder.endRecording().toImage(w, h);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}
