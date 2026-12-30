import 'dart:convert';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'detektor.dart';
import 'main.dart';
import 'wajah.dart';

/// Daftar penghuni langsung dari kamera live
class DaftarWajah extends StatefulWidget {
  const DaftarWajah({super.key});
  @override
  State<DaftarWajah> createState() => _DaftarWajahState();
}

class _DaftarWajahState extends State<DaftarWajah> {
  final namaInput = TextEditingController();
  final contoh = <List<double>>[];
  CameraController? kamera;
  Model? detektorWajah;
  PengenalWajah? pengenal;
  String? foto;
  String pesan = 'Isi nama, lalu tekan tombol';
  bool merekam = false, sibuk = false;
  int putar = 90;
  DateTime terakhir = DateTime(0);

  @override
  void initState() {
    super.initState();
    siapkanKamera();
  }

  Future<void> siapkanKamera() async {
    try {
      await Future.delayed(const Duration(milliseconds: 300));
      await kameraDilepas;
      detektorWajah = await Model.muat('wajah', kelasWajah);
      pengenal = await PengenalWajah.muat();
      final daftar = await availableCameras();
      putar = daftar.first.sensorOrientation;
      final k = CameraController(daftar.first, ResolutionPreset.medium,
          enableAudio: false, imageFormatGroup: ImageFormatGroup.yuv420);
      await k.initialize();
      if (!mounted) {
        await k.dispose();
        return tutup();
      }
      await k.startImageStream(proses);
      setState(() => kamera = k);
    } catch (e) {
      if (mounted) setState(() => pesan = 'Gagal memulai: $e');
    }
  }

  Future<void> proses(CameraImage gambar) async {
    if (!merekam || sibuk || !mounted) return;
    if (DateTime.now().difference(terakhir).inMilliseconds < 700) return;
    sibuk = true;
    try {
      final (input, _) = siapkan(gambar, putar);
      final muka = await detektorWajah!.deteksi(input);
      if (!mounted) return;
      if (muka.length != 1) {
        setState(() => pesan = 'Pastikan hanya satu wajah terlihat');
        return;
      }
      terakhir = DateTime.now();
      contoh.add(pengenal!.kode(input, muka.first.kotak));
      foto ??= base64Encode(img.encodeJpg(potongWajah(input, muka.first.kotak)));
      setState(() => pesan = 'Menoleh pelan... ${contoh.length}/5');
      if (contoh.length == 5) {
        merekam = false;
        await penghuni.add({
          'nama': namaInput.text.trim(),
          'foto': foto,
          'vektor': {for (var i = 0; i < 5; i++) '$i': contoh[i]},
        });
        if (mounted) Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) setState(() => pesan = 'Error: $e');
    } finally {
      sibuk = false;
      if (!mounted) tutup();
    }
  }

  void mulaiRekam() {
    if (namaInput.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      contoh.clear();
      foto = null;
      merekam = true;
    });
  }

  void tutup() {
    detektorWajah?.tutup();
    pengenal?.tutup();
    detektorWajah = null;
    pengenal = null;
  }

  @override
  void dispose() {
    kamera?.dispose();
    namaInput.dispose();
    if (!sibuk) tutup();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Daftar wajah penghuni')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          SizedBox(
            height: 360,
            child: Center(
                child: kamera == null
                    ? const CircularProgressIndicator(color: biru)
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: CameraPreview(kamera!))),
          ),
          TextField(
              controller: namaInput,
              decoration: const InputDecoration(labelText: 'Nama penghuni')),
          const SizedBox(height: 12),
          FilledButton(
              onPressed: kamera == null || merekam ? null : mulaiRekam,
              child: const Text('Daftarkan wajah')),
          const SizedBox(height: 8),
          Text(pesan, textAlign: TextAlign.center),
        ]),
      );
}
