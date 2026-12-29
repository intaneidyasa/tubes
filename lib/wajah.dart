import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter_litert/flutter_litert.dart' show Interpreter;
import 'package:image/image.dart' as img;
import 'detektor.dart';

const batasMirip = 0.4; // naikkan jika orang asing dikira penghuni

/// Potong wajah dari gambar 640x640 (format input model) menjadi n x n
img.Image potongWajah(Float32List data, Rect kotak, [int n = 128]) {
  const luas = ukuran * ukuran;
  final hasil = img.Image(width: n, height: n);
  for (var j = 0; j < n; j++) {
    final y = (kotak.top + j * kotak.height / n).toInt().clamp(0, ukuran - 1);
    for (var i = 0; i < n; i++) {
      final x = (kotak.left + i * kotak.width / n).toInt().clamp(0, ukuran - 1);
      final p = y * ukuran + x;
      hasil.setPixelRgb(i, j, (data[p] * 255).round(),
          (data[luas + p] * 255).round(), (data[2 * luas + p] * 255).round());
    }
  }
  return hasil;
}

class PengenalWajah {
  PengenalWajah._(this.it);
  final Interpreter it;

  static Future<PengenalWajah> muat() async => PengenalWajah._(
      await Interpreter.fromAsset('assets/mobilefacenet.tflite'));

  List<double> kode(Float32List data, Rect kotak) {
    final muka = potongWajah(data, kotak);
    final input = [
      List.generate(
          128,
          (j) => List.generate(128, (i) {
                final p = muka.getPixel(i, j);
                return [p.r / 127.5 - 1, p.g / 127.5 - 1, p.b / 127.5 - 1];
              }))
    ];
    final shape = it.getOutputTensor(0).shape;
    final out =
        List.generate(shape[0], (_) => List<double>.filled(shape[1], 0));
    it.run(input, out);
    final v = out[0];
    final panjang = sqrt(v.fold<double>(0, (s, a) => s + a * a));
    return [for (final a in v) a / panjang];
  }

  void tutup() => it.close();
}

/// Nama penghuni yang paling mirip, atau null
String? kenali(List<double> v, List<Map<String, dynamic>> daftar) {
  String? nama;
  var skor = batasMirip;
  for (final d in daftar) {
    final vektor = d['vektor'];
    if (vektor is! Map) continue;
    for (final s in vektor.values) {
      final a = List<num>.from(s);
      if (a.length != v.length) continue;
      var dot = 0.0;
      for (var i = 0; i < v.length; i++) {
        dot += v[i] * a[i];
      }
      if (dot > skor) {
        skor = dot;
        nama = d['nama'];
      }
    }
  }
  return nama;
}
