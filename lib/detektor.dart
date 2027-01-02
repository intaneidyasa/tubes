import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:flutter_litert/flutter_litert.dart';

// Urutan kelas sama persis dengan metadata di dalam tiap model
const kelasKeamanan = ['car', 'face hiding', 'gun', 'human', 'human in hurry',
  'human_brakingdoor', 'human_lockunlocking', 'weapon'];
const kelasPintu = ['Door', 'Handle-Door'];
const kelasMasker = ['person-with-mask', 'person-without-mask'];
const kelasWajah = ['face'];
const minAkurasi = 0.6;
// Ambang khusus: yang sering salah diperketat, yang jarang muncul dilonggarkan
const ambang = {
  'face hiding': 0.2,
  'person-with-mask': 0.5,
  'Handle-Door': 0.4,
  'gun': 0.4,
  'weapon': 0.4,
  'human_brakingdoor': 0.5,
  'human_lockunlocking': 0.35,
};

const ukuran = 640;

class Objek {
  Objek(this.label, this.skor, this.kotak);
  final String label;
  final double skor;
  final Rect kotak; // koordinat dalam gambar 640x640
}

class Model {
  Model._(this.it, this.iso, this.label);
  final Interpreter it;
  final IsolateInterpreter iso;
  final List<String> label;

  static Future<Model> muat(String nama, List<String> label) async {
    final it = await Interpreter.fromAsset('assets/$nama.tflite',
        options: InterpreterOptions()..threads = 4);
    return Model._(it, await IsolateInterpreter.create(address: it.address), label);
  }

  Future<List<Objek>> deteksi(Float32List input) async {
    final shape = it.getOutputTensor(0).shape; // [1, 4 + kelas, 8400]
    final out = List.filled(shape[0] * shape[1] * shape[2], 0.0).reshape(shape);
    await iso.run(input.buffer.asUint8List(), out);
    final o = out[0];
    final n = shape[2];
    // Koordinat bisa 0..1 atau piksel, tergantung cara ekspor
    var maks = 0.0;
    for (var i = 0; i < n; i++) {
      maks = max(maks, o[0][i] as double);
    }
    final skala = maks <= 2 ? ukuran.toDouble() : 1.0;
    final semua = <Objek>[];
    for (var i = 0; i < n; i++) {
      var best = 0;
      for (var c = 1; c < label.length; c++) {
        if (o[4 + c][i] > o[4 + best][i]) best = c;
      }
      final double s = o[4 + best][i];
      if (s < (ambang[label[best]] ?? minAkurasi)) continue;
      semua.add(Objek(label[best], s, Rect.fromCenter(
          center: Offset(o[0][i] * skala, o[1][i] * skala),
          width: o[2][i] * skala, height: o[3][i] * skala)));
    }
    // Buang kotak ganda (NMS)
    semua.sort((a, b) => b.skor.compareTo(a.skor));
    final hasil = <Objek>[];
    for (final a in semua) {
      final ganda = hasil.any((b) {
        if (a.label != b.label || !a.kotak.overlaps(b.kotak)) return false;
        final x = a.kotak.intersect(b.kotak);
        final irisan = x.width * x.height;
        final gabung = a.kotak.width * a.kotak.height +
            b.kotak.width * b.kotak.height - irisan;
        return irisan / gabung > 0.45;
      });
      if (!ganda) hasil.add(a);
    }
    return hasil;
  }

  Future<void> tutup() async {
    await iso.close();
    it.close();
  }
}

/// Posisi gambar kamera di dalam kanvas 640x640
class Bingkai {
  Bingkai(double w, double h) {
    final s = ukuran / max(w, h);
    isi = Rect.fromLTWH((ukuran - w * s) / 2, (ukuran - h * s) / 2, w * s, h * s);
  }
  late final Rect isi;
}

/// YUV420 -> RGB, diputar sesuai sensor, format [1,3,640,640]
(Float32List, Bingkai) siapkan(CameraImage img, int putar) {
  final miring = putar == 90 || putar == 270;
  final w = miring ? img.height : img.width;
  final h = miring ? img.width : img.height;
  final b = Bingkai(w.toDouble(), h.toDouble());
  const luas = ukuran * ukuran;
  final data = Float32List(3 * luas)..fillRange(0, 3 * luas, 114 / 255);
  final py = img.planes[0], pu = img.planes[1], pv = img.planes[2];
  final step = pu.bytesPerPixel ?? 1;
  for (var y = b.isi.top.ceil(); y < b.isi.bottom.floor(); y++) {
    final ry = ((y - b.isi.top) * h / b.isi.height).toInt();
    for (var x = b.isi.left.ceil(); x < b.isi.right.floor(); x++) {
      final rx = ((x - b.isi.left) * w / b.isi.width).toInt();
      final (sx, sy) = switch (putar) {
        90 => (ry, img.height - 1 - rx),
        270 => (img.width - 1 - ry, rx),
        180 => (img.width - 1 - rx, img.height - 1 - ry),
        _ => (rx, ry),
      };
      final Y = py.bytes[sy * py.bytesPerRow + sx];
      final uv = (sy >> 1) * pu.bytesPerRow + (sx >> 1) * step;
      final u = pu.bytes[uv] - 128, v = pv.bytes[uv] - 128;
      final i = y * ukuran + x;
      data[i] = (Y + 1.402 * v).clamp(0, 255) / 255;
      data[luas + i] = (Y - 0.344 * u - 0.714 * v).clamp(0, 255) / 255;
      data[2 * luas + i] = (Y + 1.772 * u).clamp(0, 255) / 255;
    }
  }
  return (data, b);
}
