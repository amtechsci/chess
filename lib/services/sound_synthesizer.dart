import 'dart:math';
import 'dart:typed_data';

class SoundSynthesizer {
  static const int sampleRate = 22050;

  static Uint8List createMoveSound() {
    return _generateWav(
      durationMs: 70,
      generateSample: (t, durationSec) {
        // Fast wood tap: pitch drops from 450Hz to 100Hz with sharp decay
        final progress = t / durationSec;
        final freq = 450 - 350 * progress;
        final amp = pow(1.0 - progress, 2.5);
        return sin(2 * pi * freq * t) * amp;
      },
    );
  }

  static Uint8List createCaptureSound() {
    return _generateWav(
      durationMs: 120,
      generateSample: (t, durationSec) {
        // Punchy capture thud: low frequency body + impact snap
        final progress = t / durationSec;
        final freq = 200 - 140 * progress;
        final amp = pow(1.0 - progress, 2.0);
        final impact = progress < 0.2 ? (sin(2 * pi * 800 * t) * 0.4) : 0.0;
        return (sin(2 * pi * freq * t) + impact) * amp;
      },
    );
  }

  static Uint8List createCheckSound() {
    return _generateWav(
      durationMs: 200,
      generateSample: (t, durationSec) {
        // Crystal alert two-tone ping
        final progress = t / durationSec;
        final freq = progress < 0.4 ? 880.0 : 1174.66;
        final amp = pow(1.0 - progress, 1.8);
        return sin(2 * pi * freq * t) * amp;
      },
    );
  }

  static Uint8List createCastleSound() {
    return _generateWav(
      durationMs: 180,
      generateSample: (t, durationSec) {
        // Double shuffle tap
        final t1 = t;
        final t2 = t - 0.08;
        double s = 0.0;
        if (t1 >= 0 && t1 < 0.07) {
          final p1 = t1 / 0.07;
          s += sin(2 * pi * (400 - 280 * p1) * t1) * pow(1.0 - p1, 2.5);
        }
        if (t2 >= 0 && t2 < 0.07) {
          final p2 = t2 / 0.07;
          s += sin(2 * pi * (480 - 320 * p2) * t2) * pow(1.0 - p2, 2.5) * 0.9;
        }
        return s;
      },
    );
  }

  static Uint8List createGameOverSound() {
    return _generateWav(
      durationMs: 450,
      generateSample: (t, durationSec) {
        // Major chord arpeggio: C5 (523), E5 (659), G5 (784), C6 (1046)
        final progress = t / durationSec;
        double freq = 523.25;
        if (progress > 0.65) {
          freq = 1046.50;
        } else if (progress > 0.40) {
          freq = 783.99;
        } else if (progress > 0.18) {
          freq = 659.25;
        }
        final amp = pow(1.0 - progress, 1.2);
        return (sin(2 * pi * freq * t) + 0.3 * sin(4 * pi * freq * t)) * amp;
      },
    );
  }

  static Uint8List _generateWav({
    required int durationMs,
    required double Function(double t, double durationSec) generateSample,
  }) {
    final durationSec = durationMs / 1000.0;
    final totalSamples = (sampleRate * durationSec).toInt();
    final dataSize = totalSamples * 2; // 16-bit = 2 bytes per sample
    final fileSize = 36 + dataSize;

    final bytes = ByteData(44 + dataSize);

    // 1. RIFF header
    bytes.setUint8(0, 0x52); // 'R'
    bytes.setUint8(1, 0x49); // 'I'
    bytes.setUint8(2, 0x46); // 'F'
    bytes.setUint8(3, 0x46); // 'F'
    bytes.setUint32(4, fileSize, Endian.little);
    bytes.setUint8(8, 0x57);  // 'W'
    bytes.setUint8(9, 0x41);  // 'A'
    bytes.setUint8(10, 0x56); // 'V'
    bytes.setUint8(11, 0x45); // 'E'

    // 2. "fmt " subchunk
    bytes.setUint8(12, 0x66); // 'f'
    bytes.setUint8(13, 0x6D); // 'm'
    bytes.setUint8(14, 0x74); // 't'
    bytes.setUint8(15, 0x20); // ' '
    bytes.setUint32(16, 16, Endian.little); // Subchunk1Size (16 for PCM)
    bytes.setUint16(20, 1, Endian.little);  // AudioFormat (1 for PCM)
    bytes.setUint16(22, 1, Endian.little);  // NumChannels (1 mono)
    bytes.setUint32(24, sampleRate, Endian.little); // SampleRate
    bytes.setUint32(28, sampleRate * 2, Endian.little); // ByteRate
    bytes.setUint16(32, 2, Endian.little);  // BlockAlign
    bytes.setUint16(34, 16, Endian.little); // BitsPerSample

    // 3. "data" subchunk
    bytes.setUint8(36, 0x64); // 'd'
    bytes.setUint8(37, 0x61); // 'a'
    bytes.setUint8(38, 0x74); // 't'
    bytes.setUint8(39, 0x61); // 'a'
    bytes.setUint32(40, dataSize, Endian.little);

    // 4. Sample data (16-bit signed PCM)
    for (int i = 0; i < totalSamples; i++) {
      final t = i / sampleRate.toDouble();
      final val = generateSample(t, durationSec).clamp(-1.0, 1.0);
      final sample16 = (val * 32767.0).toInt();
      bytes.setInt16(44 + i * 2, sample16, Endian.little);
    }

    return bytes.buffer.asUint8List();
  }
}
