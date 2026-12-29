import 'package:audioplayers/audioplayers.dart';
import 'package:camera/camera.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'detektor.dart';
import 'package:flutter/material.dart';
import 'main.dart';
import 'wajah.dart';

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
  static const lamaTamu = Duration(hours: 3);
  List<Map<String, dynamic>> daftarTamu = [];
  final contohAsing = <List<double>>[]; // wajah asing yang sedang terlihat
  DateTime? asingTerlihat, tamuTerlihat;
  int batasDetik = 30;
  PengenalWajah? pengenal;
  List<Map<String, dynamic>> daftarPenghuni = [];
  DateTime? penghuniTerlihat, sirineTerakhir;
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
      batasDetik = d?['batasDetik'] ?? 30;
      models.add(await Model.muat('mencurigakan', kelasKeamanan));
      models.add(await Model.muat('pintu', kelasPintu));
      models.add(await Model.muat('masker', kelasMasker));
      models.add(await Model.muat('wajah', kelasWajah));
      pengenal = await PengenalWajah.muat();
      daftarPenghuni =
          (await penghuni.get()).docs.map((d) => d.data()).toList();
      daftarTamu = (await tamu.get()).docs.map((d) => d.data()).toList();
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
      if (hasil.any((o) =>
          o.label.startsWith('human') ||
          o.label.startsWith('person') ||
          o.label == 'face hiding')) {
        final muka = await models[3].deteksi(input);
        daftarTamu.removeWhere(
            (t) => (t['sampai'] as Timestamp).toDate().isBefore(DateTime.now()));
        final asing = <List<double>>[];
        for (final m in muka) {
          final v = pengenal!.kode(input, m.kotak);
          m.teks = kenali(v, daftarPenghuni);
          if (m.teks != null) continue;
          if (kenali(v, daftarTamu) != null) {
            m.teks = 'Tamu';
          } else {
            asing.add(v);
          }
        }
        ingatAsing(asing);
        hasil.addAll(muka);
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

  // Simpan sampai 5 contoh dari SATU orang asing, untuk ditandai sebagai tamu
  void ingatAsing(List<List<double>> asing) {
    final now = DateTime.now();
    if (asing.length > 1 ||
        (asingTerlihat != null &&
            now.difference(asingTerlihat!).inSeconds > 5)) {
      contohAsing.clear();
    }
    if (asing.length != 1) return;
    if (contohAsing.isNotEmpty &&
        kenali(asing.first, [
              {'nama': 'x', 'vektor': {'0': contohAsing.last}}
            ]) ==
            null) {
      contohAsing.clear(); // orangnya sudah berganti
    }
    contohAsing.add(asing.first);
    if (contohAsing.length > 5) contohAsing.removeAt(0);
    asingTerlihat = now;
  }

  bool get bisaTandai =>
      contohAsing.isNotEmpty &&
      DateTime.now().difference(asingTerlihat!).inSeconds <= 5;

  Future<void> tandaiTamu() async {
    final data = {
      'nama': 'Tamu',
      'vektor': {
        for (var i = 0; i < contohAsing.length; i++) '$i': contohAsing[i]
      },
      'sampai': Timestamp.fromDate(DateTime.now().add(lamaTamu)),
    };
    setState(() {
      daftarTamu.add(data);
      contohAsing.clear();
      sirineTerakhir = null;
      status = 'Ditandai sebagai tamu (3 jam)';
    });
    await audio.stop();
    await tamu.add(data);
  }

  Future<void> hapusTamu() async {
    setState(() {
      daftarTamu.clear();
      tamuTerlihat = null;
    });
    for (final d in (await tamu.get()).docs) {
      await d.reference.delete();
    }
  }

  // Urutan: masker full face > penghuni > tamu > mencurigakan >
  // masker medis > belum dikenal
  void nilai(List<Objek> r) {
    Iterable<Objek> cari(String k) => r.where((e) => e.label == k);
    final orang = r.where((e) => e.label.startsWith('human')).toList();
    final muka = cari('face').toList();
    final sekarang = DateTime.now();
    final dikenal =
        muka.where((m) => m.teks != null && m.teks != 'Tamu').toList();
    final adaAsing = muka.any((m) => m.teks == null);
    if (muka.any((m) => m.teks == 'Tamu')) tamuTerlihat = sekarang;
    // Tanda tamu tidak melindungi orang asing yang ikut terlihat
    final adaTamu = !adaAsing &&
        tamuTerlihat != null &&
        sekarang.difference(tamuTerlihat!).inSeconds < 15;
    if (dikenal.isNotEmpty) penghuniTerlihat = sekarang;
    // Penghuni tetap dianggap ada 15 detik walau wajahnya tertutup sesaat
    final adaPenghuni = penghuniTerlihat != null &&
        sekarang.difference(penghuniTerlihat!).inSeconds < 15;
    final namaPenghuni = dikenal.isEmpty ? null : dikenal.first.teks;

    // Warna kotak
    for (final m in muka) {
      m.warna = m.teks == null
          ? Colors.blue
          : m.teks == 'Tamu'
              ? Colors.yellow
              : Colors.green;
      m.teks ??= 'Belum dikenal';
    }
    for (final k in [
      'face hiding',
      'gun',
      'weapon',
      'human_brakingdoor'
    ]) {
      for (final o in cari(k)) {
        o.warna = Colors.red;
      }
    }
    for (final o in cari('person-with-mask')) {
      o.warna = Colors.orange;
    }

    // Selalu sirine, siapa pun orangnya
    for (final m in cari('face hiding')) {
      sirine(jenisKejadian[0], m.skor, 2);
    }
    for (final s in [...cari('gun'), ...cari('weapon')]) {
      if (s.skor >= 0.6) sirine(jenisKejadian[3], s.skor, 0);
    }
    for (final o in cari('human_brakingdoor')) {
      sirine(jenisKejadian[4], o.skor, 1);
    }

    if (adaPenghuni) {
      info(namaPenghuni == null ? 'Penghuni' : 'Penghuni: $namaPenghuni');
      return;
    }
    if (adaTamu) {
      info('Tamu');
      return;
    }

    for (final o in [...orang, ...cari('face hiding')]) {
      sirine(jenisKejadian[1], o.skor, batasDetik);
    }
    for (final g in cari('Handle-Door')) {
      if (orang.any((o) => o.kotak.overlaps(g.kotak))) {
        sirine(jenisKejadian[2], g.skor, 2);
      }
    }
    for (final o in cari('human_lockunlocking')) {
      sirine(jenisKejadian[2], o.skor, 2);
    }

    if (cari('person-with-mask').isNotEmpty) {
      bunyi('medis', 'masker.mp3', 'Masker medis');
    } else if (muka.isNotEmpty) {
      bunyi('asing', 'asing.mp3', 'Belum dikenal');
    } else {
      info('Memantau pintu');
    }
  }

  bool get sirineBaru =>
      sirineTerakhir != null &&
      DateTime.now().difference(sirineTerakhir!).inSeconds < 8;

  // Tulisan status biasa, tidak menimpa peringatan yang baru muncul
  void info(String teks) {
    if (!sirineBaru) status = teks;
  }

  void tutup() {
    for (final m in models) {
      m.tutup();
    }
    models.clear();
    pengenal?.tutup();
    pengenal = null;
  }

  @override
  void dispose() {
    kamera?.dispose();
    audio.dispose();
    if (!sibuk) tutup();
    super.dispose();
  }

  // Benar jika kondisi bertahan [detik], jeda deteksi <5 detik diabaikan
  bool bertahan(String jenis, int detik) {
    final now = DateTime.now();
    final last = terakhir[jenis];
    if (last == null || now.difference(last).inMilliseconds > 5000) {
      mulai[jenis] = now;
    }
    terakhir[jenis] = now;
    return now.difference(mulai[jenis]!).inSeconds >= detik;
  }

  bool jeda(String jenis, int detik) {
    final now = DateTime.now();
    final a = alarm[jenis];
    if (a != null && now.difference(a).inSeconds < detik) return false;
    alarm[jenis] = now;
    return true;
  }

  // Sirine: berbunyi dan masuk Riwayat
  void sirine(String jenis, double akurasi, int detik) {
    if (!bertahan(jenis, detik) || !jeda(jenis, 60)) return;
    sirineTerakhir = DateTime.now();
    audio.play(AssetSource('alarm.wav'));
    riwayat.add({'jenis': jenis, 'akurasi': akurasi, 'waktu': Timestamp.now()});
    status = 'Peringatan: $jenis';
  }

  // Bunyi biasa: tidak masuk Riwayat
  void bunyi(String kunci, String file, String teks) {
    info(teks);
    if (!bertahan(kunci, 2) || sirineBaru || !jeda(kunci, 15)) return;
    audio.play(AssetSource(file));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Expanded(
          child: Center(
            child: kamera == null
                ? const CircularProgressIndicator(color: biru)
                : ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: CameraPreview(kamera!,
                        child: CustomPaint(painter: Kotak(objek, bingkai)))),
          ),
        ),
        const SizedBox(height: 12),
        kartu(ListTile(
          leading: Icon(
              status.startsWith('Peringatan')
                  ? Icons.warning_rounded
                  : Icons.verified_user,
              color: status.startsWith('Peringatan') ? Colors.red : toska),
          title: Text(status),
        )),
        FilledButton.icon(
          onPressed: bisaTandai ? tandaiTamu : null,
          icon: const Icon(Icons.how_to_reg),
          label: const Text('Tandai sebagai tamu'),
        ),
        if (daftarTamu.isNotEmpty)
          TextButton(
              onPressed: hapusTamu, child: const Text('Hapus tanda tamu')),
      ]),
    );
  }
}

class Kotak extends CustomPainter {
  Kotak(this.objek, this.bingkai);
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
      garis.color = o.warna ?? toska;
      canvas.drawRect(r, garis);
      TextPainter(
        text: TextSpan(
            text: '${o.teks ?? o.label} ${(o.skor * 100).round()}%',
            style: const TextStyle(
                color: Colors.white, backgroundColor: Colors.black54)),
        textDirection: TextDirection.ltr,
      )
        ..layout()
        ..paint(canvas, r.topLeft);
    }
  }

  @override
  bool shouldRepaint(Kotak lama) => lama.objek != objek;
}
