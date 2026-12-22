import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

class LeafCheckResult {
  final bool hasLeafFoliage;
  final double foliageRatio;

  const LeafCheckResult({
    required this.hasLeafFoliage,
    required this.foliageRatio,
  });
}

/// Lightweight on-device check that estimates whether an image contains
/// sugarcane foliage (green / yellow-green / chlorotic leaf tissue).
/// Helps catch non-leaf objects (e.g. fabric, bottles, desks) even when a
/// closed-set 5-class softmax model assigns moderate/high confidence.
class LeafImageAnalyzer {
  static Future<LeafCheckResult> analyze(Uint8List imageBytes) async {
    try {
      final codec = await ui.instantiateImageCodec(
        imageBytes,
        targetWidth: 96,
        targetHeight: 96,
      );
      final frame = await codec.getNextFrame();
      final byteData =
          await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
      frame.image.dispose();
      codec.dispose();

      if (byteData == null) {
        return const LeafCheckResult(hasLeafFoliage: true, foliageRatio: 1.0);
      }

      final bytes = byteData.buffer.asUint8List();
      final totalPixels = bytes.length ~/ 4;
      if (totalPixels == 0) {
        return const LeafCheckResult(hasLeafFoliage: true, foliageRatio: 1.0);
      }

      int foliagePixels = 0;

      for (int i = 0; i < bytes.length; i += 4) {
        final r = bytes[i] / 255.0;
        final g = bytes[i + 1] / 255.0;
        final b = bytes[i + 2] / 255.0;
        final a = bytes[i + 3];
        if (a < 128) continue;

        final maxC = math.max(r, math.max(g, b));
        final minC = math.min(r, math.min(g, b));
        final delta = maxC - minC;

        final v = maxC;
        final s = maxC == 0 ? 0.0 : delta / maxC;

        if (s < 0.14 || v < 0.12 || v > 0.97) continue;

        double h = 0.0;
        if (delta > 0) {
          if (maxC == r) {
            h = 60.0 * (((g - b) / delta) % 6);
          } else if (maxC == g) {
            h = 60.0 * (((b - r) / delta) + 2);
          } else {
            h = 60.0 * (((r - g) / delta) + 4);
          }
          if (h < 0) h += 360.0;
        }

        // Plant foliage hues:
        // - Yellow-green to deep leaf green: 44° .. 168°
        // - Chlorotic yellow / early rust-green: 32° .. 44° (with stronger saturation)
        final isGreenLeaf = h >= 44.0 && h <= 168.0 && s >= 0.14;
        final isYellowLeaf = h >= 32.0 && h < 44.0 && s >= 0.25 && g >= b * 1.25;

        if (isGreenLeaf || isYellowLeaf) {
          foliagePixels++;
        }
      }

      final ratio = foliagePixels / totalPixels;
      // Real sugarcane leaves (even heavily diseased) have >= 10% foliage pixels.
      // Non-leaf objects like a red/white handkerchief or metal bottle have < 5%.
      return LeafCheckResult(
        hasLeafFoliage: ratio >= 0.10,
        foliageRatio: ratio,
      );
    } catch (_) {
      // Never block on decode failure
      return const LeafCheckResult(hasLeafFoliage: true, foliageRatio: 1.0);
    }
  }
}
