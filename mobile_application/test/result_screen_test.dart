import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_application/models/disease_info.dart';
import 'package:mobile_application/screens/result_screen.dart';

// 1x1 transparent PNG (non-leaf)
final _nonLeafPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

Future<Uint8List?> _makeSolidPng(WidgetTester tester, Color color) async {
  return tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 16, 16),
      Paint()..color = color,
    );
    final picture = recorder.endRecording();
    final img = await picture.toImage(16, 16);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
}

void main() {
  testWidgets('Low confidence / near-tie OOD input shows uncertain warning',
      (WidgetTester tester) async {
    final uncertainResult = PredictionResult(
      predictionId: 1,
      imageName: 'bottle.jpg',
      predictedClass: 'Mosaic',
      confidence: 0.35,
      modelName: 'ResNet50',
      probabilities: const {
        'Mosaic': 0.35,
        'Yellow Disease': 0.34,
        'Healthy': 0.26,
        'Red Rot': 0.05,
        'Rust': 0.00,
      },
      createdAt: DateTime(2026, 12, 22),
      isLiveApi: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ResultScreen(
          imageBytes: _nonLeafPngBytes,
          result: uncertainResult,
        ),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Not a clear leaf'), findsOneWidget);
    expect(find.text('Retake leaf photo'), findsOneWidget);
    expect(find.text('Strong symptom\nmatch'), findsNothing);
    expect(find.text('--'), findsOneWidget);
    expect(find.text('35%'), findsNothing);
    expect(find.text('What the model considered'), findsNothing);
  });

  testWidgets('High confidence non-leaf red fabric is flagged as non-leaf',
      (WidgetTester tester) async {
    final redFabricBytes = (await _makeSolidPng(tester, const Color(0xFFB91C1C)))!;
    final fabricResult = PredictionResult(
      predictionId: 3,
      imageName: 'handkerchief.jpg',
      predictedClass: 'Healthy',
      confidence: 0.76,
      modelName: 'ResNet50',
      probabilities: const {
        'Healthy': 0.76,
        'Red Rot': 0.10,
        'Yellow Disease': 0.07,
        'Rust': 0.05,
        'Mosaic': 0.02,
      },
      createdAt: DateTime(2026, 12, 22),
      isLiveApi: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ResultScreen(
          imageBytes: redFabricBytes,
          result: fabricResult,
        ),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Not a clear leaf'), findsOneWidget);
    expect(find.text('No sugarcane leaf\ndetected'), findsOneWidget);
    expect(find.text('Retake leaf photo'), findsOneWidget);
    expect(find.text('--'), findsOneWidget);
    expect(find.text('76%'), findsNothing);
    expect(find.text('What the model considered'), findsNothing);
  });

  testWidgets('High confidence leaf reading shows Strong symptom match',
      (WidgetTester tester) async {
    final leafGreenBytes = (await _makeSolidPng(tester, const Color(0xFF2E7D32)))!;
    final strongResult = PredictionResult(
      predictionId: 2,
      imageName: 'leaf.jpg',
      predictedClass: 'Red Rot',
      confidence: 0.96,
      modelName: 'ResNet50',
      probabilities: const {
        'Red Rot': 0.96,
        'Rust': 0.02,
        'Yellow Disease': 0.01,
        'Mosaic': 0.01,
        'Healthy': 0.00,
      },
      createdAt: DateTime(2026, 12, 22),
      isLiveApi: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ResultScreen(
          imageBytes: leafGreenBytes,
          result: strongResult,
        ),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Red rot'), findsWidgets);
    expect(find.text('Strong symptom\nmatch'), findsOneWidget);
    expect(find.text('Not a clear leaf'), findsNothing);
  });

  testWidgets('Real leaf with 52% Mosaic confidence still shows Mosaic result',
      (WidgetTester tester) async {
    final leafGreenBytes = (await _makeSolidPng(tester, const Color(0xFF2E7D32)))!;
    final mosaicResult = PredictionResult(
      predictionId: 4,
      imageName: 'mosaic.jpg',
      predictedClass: 'Mosaic',
      confidence: 0.52,
      modelName: 'ResNet50',
      probabilities: const {
        'Mosaic': 0.52,
        'Healthy': 0.40,
        'Yellow Disease': 0.05,
        'Rust': 0.02,
        'Red Rot': 0.01,
      },
      createdAt: DateTime(2026, 12, 22),
      isLiveApi: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ResultScreen(
          imageBytes: leafGreenBytes,
          result: mosaicResult,
        ),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Mosaic'), findsWidgets);
    expect(find.text('52%'), findsWidgets);
    expect(find.text('Possible symptom\nmatch'), findsOneWidget);
    expect(find.text('Not a clear leaf'), findsNothing);
  });
}
