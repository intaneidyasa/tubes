import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:camera/camera.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'detektor.dart';
import 'package:flutter/material.dart';
import 'main.dart';

class LiveCamera extends StatefulWidget {
  const LiveCamera({super.key});
  @override
  State<LiveCamera> createState() => _LiveCameraState();
}

class _LiveCameraState extends State<LiveCamera> {
  final audio = AudioPlayer();
  final mulai = <String, DateTime>{};
  final terakhir = <String, DateTime>{};
  final alarm = <String, DateTime>{};
  bool modeTamu = false;
  bool alarmAktif = true;
  bool merekam = false;
  final antre = <DocumentReference>[];
  int batasDetik = 15;
  String status = 'Memantau pintu';

  CameraController? kamera;
  final models = <Model>[];
  List<Objek> objek = [];
  Bingkai? bingkai;
  bool sibuk = false;
  int putar = 90;

  @override
  void initState() {
    super.initState();
    mulaiKamera();
  }

  Future<void> mulaiKamera() async {
    try {
      final d = (await userDoc.get()).data();
      modeTamu = d?['modeTamu'] ?? false;
      batasDetik = d?['batasDetik'] ?? 15;
      alarmAktif = d?['alarmAktif'] ?? true;
      models.add(await Model.muat('mencurigakan', kelasKeamanan));
      models.add(await Model.muat('pintu', kelasPintu));
      models.add(await Model.muat('masker', kelasMasker));
      models.add(await Model.muat('wajah', kelasWajah));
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
      setState(() {
        kamera = k;
        if (modeTamu) status = 'Mode tamu aktif, alarm mati';
      });
    } catch (e) {
      if (mounted) setState(() => status = 'Gagal memulai: $e');
    }
  }

  Future<void> proses(CameraImage img) async {
    if (sibuk || !mounted) return;
    sibuk = true;
    try {
      final (input, b) = siapkan(img, putar);
      final hasil = [
        ...await models[0].deteksi(input),
        ...await models[1].deteksi(input)
      ];
      hasil.addAll(await models[2].deteksi(input));
      // Model wajah hanya dijalankan jika ada orang
      if (hasil.any(
          (o) => o.label.startsWith('human') || o.label == 'face hiding')) {
        hasil.addAll(await models[3].deteksi(input));
      }
      if (mounted) {
        nilai(hasil);
        setState(() {
          objek = hasil;
          bingkai = b;
        });
      }
    } catch (e) {
      if (mounted) setState(() => status = 'Error deteksi: $e');
    } finally {
      sibuk = false;
      if (!mounted) tutup();
    }
  }

  void nilai(List<Objek> r) {
    if (modeTamu) return;
    Iterable<Objek> cari(String k) => r.where((e) => e.label == k);
    final orang = r.where((e) => e.label.startsWith('human'));
    for (final m in cari('face hiding')) {
      cek(jenisKejadian[0], m.skor, 2);
    }
    for (final m in cari('person-with-mask')) {
      cek(jenisKejadian[5], m.skor, 2);
    }
    for (final o in [...orang, ...cari('face hiding')]) {
      cek(jenisKejadian[1], o.skor, batasDetik);
    }
    for (final g in cari('Handle-Door')) {
      if (orang.any((o) => o.kotak.overlaps(g.kotak)))
        cek(jenisKejadian[2], g.skor, 2);
    }
    for (final o in cari('human_lockunlocking')) {
      cek(jenisKejadian[2], o.skor, 2);
    }
    for (final s in [...cari('gun'), ...cari('weapon')]) {
      if (s.skor >= 0.6) cek(jenisKejadian[3], s.skor, 0);
    }
    for (final o in cari('human_brakingdoor')) {
      cek(jenisKejadian[4], o.skor, 1);
    }
  }

  void tutup() {
    for (final m in models) {
      m.tutup();
    }
    models.clear();
  }

  @override
  void dispose() {
    kamera?.dispose();
    audio.dispose();
    if (!sibuk) tutup();
    super.dispose();
  }

  // Picu jika kondisi bertahan selama [detik], jeda deteksi <5 detik diabaikan
  void cek(String jenis, double akurasi, int detik) {
    final now = DateTime.now();
    final last = terakhir[jenis];
    if (last == null || now.difference(last).inMilliseconds > 5000)
      mulai[jenis] = now;
    terakhir[jenis] = now;
    if (now.difference(mulai[jenis]!).inSeconds < detik) return;
    final a = alarm[jenis];
    if (a != null && now.difference(a).inSeconds < 60) return;
    alarm[jenis] = now;
    final suara = jenis.toLowerCase().contains('masker')
        ? 'masker.wav'
        : (jenis == jenisKejadian[3] || jenis == jenisKejadian[4])
            ? 'siren.mpeg'
            : 'asing.mpeg';
    if (alarmAktif) {
      bunyikan(audio, suara).catchError((e) {
        if (mounted) setState(() => status = 'Suara gagal: $e');
      });
    }
    final ref = riwayat.doc();
    ref.set({'jenis': jenis, 'akurasi': akurasi, 'waktu': Timestamp.now()});
    antre.add(ref);
    if (!merekam) Future.microtask(rekam);
    if (mounted) setState(() => status = 'Peringatan: $jenis');
  }

  // Rekam 8 detik setelah alarm, disimpan di HP; Firestore hanya menyimpan lokasinya
  Future<void> rekam() async {
    final k = kamera;
    if (k == null || merekam || !mounted) return;
    merekam = true;
    try {
      await k.stopImageStream();
      await k.startVideoRecording(onAvailable: proses);
      await Future.delayed(const Duration(seconds: 8));
      if (!mounted) return;
      final hasil = await k.stopVideoRecording();
      final folder = await getApplicationDocumentsDirectory();
      // Satu file per kejadian, supaya menghapus satu tidak merusak yang lain
      for (final ref in antre) {
        final file =
            await File(hasil.path).copy('${folder.path}/${ref.id}.mp4');
        ref.update({'video': file.path}).catchError((_) {});
      }
    } catch (e) {
      if (mounted) setState(() => status = 'Rekaman gagal: $e');
    } finally {
      antre.clear();
      merekam = false;
      if (mounted && !k.value.isStreamingImages)
        await k.startImageStream(proses);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = kamera;
    return Scaffold(
      body: k == null || !k.value.isInitialized
          ? Center(child: Text(status))
          : Stack(
              fit: StackFit.expand,
              children: [
                CameraPreview(k),
                CustomPaint(
                  painter: KotakPainter(objek: objek, bingkai: bingkai),
                ),
              ],
            ),
    );
  }
}

class KotakPainter extends CustomPainter {
  KotakPainter({required this.objek, required this.bingkai});

  final List<Objek> objek;
  final Bingkai? bingkai;

  @override
  void paint(Canvas canvas, Size size) {
    final b = bingkai;
    if (b == null) return;

    final garis = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = toska;

    for (final o in objek) {
      final r = Rect.fromLTRB(
        (o.kotak.left - b.isi.left) / b.isi.width * size.width,
        (o.kotak.top - b.isi.top) / b.isi.height * size.height,
        (o.kotak.right - b.isi.left) / b.isi.width * size.width,
        (o.kotak.bottom - b.isi.top) / b.isi.height * size.height,
      );
      canvas.drawRect(r, garis);
      TextPainter(
        text: TextSpan(
          text: '${o.label} ${(o.skor * 100).round()}%',
          style: const TextStyle(
            color: Colors.white,
            backgroundColor: Colors.black54,
          ),
        ),
        textDirection: TextDirection.ltr,
      )
        ..layout()
        ..paint(canvas, r.topLeft);
    }
  }

  @override
  bool shouldRepaint(KotakPainter lama) {
    return lama.objek != objek || lama.bingkai != bingkai;
  }
}
