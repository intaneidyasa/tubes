import 'dart:io';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:camera/camera.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'detektor.dart';
import 'wajah.dart';
import 'package:flutter/material.dart';
import 'main.dart';

class LiveCamera extends StatefulWidget {
  const LiveCamera({super.key});
  @override
  State<LiveCamera> createState() => _LiveCameraState();
}

class _LiveCameraState extends State<LiveCamera> with WidgetsBindingObserver {
  final audio = AudioPlayer()..setReleaseMode(ReleaseMode.loop);
  final mulai = <String, DateTime>{};
  final terakhir = <String, DateTime>{};
  final alarm = <String, DateTime>{};
  final aktif = <DocumentReference>[];
  final models = <Model>[];
  List<Objek> objek = [];
  Bingkai? bingkai;
  CameraController? kamera;
  StreamSubscription? pengaturan;
  Timer? jam;
  DateTime orangTerakhir = DateTime.now();
  List<Rect> tamu = [];
  PengenalWajah? pengenal;
  List<Map<String, dynamic>> daftar = [];
  StreamSubscription? dataPenghuni;
  final cocok = <String, int>{};
  final lihat = <String, DateTime>{};
  DateTime awal = DateTime.now();
  String segmen = '';
  String status = 'Menyiapkan kamera...';
  bool alarmAktif = true, sibuk = false, atur = false, berbunyi = false;
  int batasDetik = 15, putar = 90;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    pengaturan = userDoc.snapshots().listen((d) {
      alarmAktif = d.data()?['alarmAktif'] ?? true;
      batasDetik = d.data()?['batasDetik'] ?? 15;
      if (!alarmAktif) diamkan();
    });
    dataPenghuni = penghuni.snapshots().listen(
        (s) => daftar = s.docs.map((d) => d.data()).toList());
    mulaiKamera();
  }

  Future<void> mulaiKamera() async {
    try {
      await kameraDilepas; // tunggu kamera sebelumnya benar-benar lepas
      // Hanya rekaman TANPA peringatan yang dihapus setelah 3 hari
      try {
        final penting = (await riwayat.get())
            .docs
            .map((d) => '${d.data()['video']}'.split('/').last)
            .toSet();
        for (final f in (await folderRekaman()).listSync()) {
          if (!penting.contains(f.path.split('/').last) &&
              DateTime.now().difference(f.statSync().modified).inDays >= 3) {
            f.deleteSync();
          }
        }
      } catch (_) {
        // Riwayat tidak terbaca: jangan hapus apa pun
      }
      models.add(await Model.muat('mencurigakan', kelasKeamanan));
      models.add(await Model.muat('pintu', kelasPintu));
      models.add(await Model.muat('masker', kelasMasker));
      models.add(await Model.muat('wajah', kelasWajah));
      pengenal = await PengenalWajah.muat();
      final d = (await availableCameras()).first;
      putar = d.sensorOrientation;
      final k = CameraController(d, ResolutionPreset.medium,
          enableAudio: false,
          videoBitrate: 1000000,
          imageFormatGroup: ImageFormatGroup.yuv420);
      await k.initialize();
      if (!mounted) return k.dispose();
      kamera = k;
      await mulaiSegmen();
      if (!mounted) return; // menu sudah ditinggalkan
      await WakelockPlus.enable();
      jam = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
      setState(() => status = 'Memantau pintu');
    } catch (e) {
      if (mounted) setState(() => status = 'Gagal memulai: $e');
    }
  }

  Future<void> mulaiSegmen() async {
    awal = DateTime.now();
    segmen = '${(await folderRekaman()).path}/${awal.millisecondsSinceEpoch}.mp4';
    await kamera!.startVideoRecording(onAvailable: proses);
  }

  // Simpan potongan rekaman, lalu (jika lanjut) mulai potongan baru
  Future<void> gantiSegmen(bool lanjut) async {
    final k = kamera;
    if (k == null || atur) return;
    atur = true;
    try {
      if (k.value.isRecordingVideo) {
        final f = await k.stopVideoRecording();
        await File(f.path).copy(segmen);
        await File(f.path).delete();
      }
      if (k.value.isStreamingImages) await k.stopImageStream();
      if (lanjut) await mulaiSegmen();
    } catch (e) {
      if (mounted) setState(() => status = 'Rekaman gagal: $e');
    } finally {
      atur = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) {
      jam?.cancel();
      jam = null;
      diamkan();
      gantiSegmen(false);
    } else if (s == AppLifecycleState.resumed && jam == null && kamera != null) {
      gantiSegmen(true);
      jam = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  // Picu jika kondisi bertahan selama [detik], jeda deteksi <5 detik diabaikan
  void cek(String jenis, double akurasi, int detik) {
    final now = DateTime.now();
    final last = terakhir[jenis];
    if (last == null || now.difference(last).inMilliseconds > 10000) mulai[jenis] = now;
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
      berbunyi = true;
      bunyikan(audio, suara).catchError((e) {
        if (mounted) setState(() => status = 'Suara gagal: $e');
      });
    }
    final ref = riwayat.doc();
    ref.set({
      'jenis': jenis,
      'akurasi': akurasi,
      'waktu': Timestamp.now(),
      'video': segmen,
      'detik': now.difference(awal).inSeconds,
    });
    aktif.add(ref);
    status = 'Peringatan: $jenis';
  }

  void diamkan() {
    audio.stop();
    berbunyi = false;
  }

  bool get modeTamu => tamu.isNotEmpty;
  bool orangKah(Objek o) => o.label.startsWith('human') || o.label == 'face hiding';

  // Hentikan alarm dan ingat posisi orang yang sekarang terlihat sebagai tamu
  void tombolTamu() {
    setState(() {
      tamu = objek.where(orangKah).map((o) => o.kotak).toList();
      orangTerakhir = DateTime.now();
      diamkan();
      for (final r in aktif) {
        r.update({'tamu': true}).catchError((_) {});
      }
      aktif.clear();
      // Hitungan diulang supaya orang lain bisa langsung memicu alarm lagi
      mulai.clear();
      terakhir.clear();
      alarm.clear();
      status = modeTamu ? 'Ditandai sebagai tamu' : 'Tidak ada orang di kamera';
    });
  }

  bool dekat(Rect t, Objek o, double batas) =>
      (t.center - o.kotak.center).distance < t.width * batas;

  // Geser kotak tamu mengikuti orangnya, lalu buang semua deteksi milik tamu
  List<Objek> tanpaTamu(List<Objek> r) {
    if (!modeTamu) return r;
    final orang = r.where(orangKah).toList();
    var terlihat = false;
    tamu = tamu.map((t) {
      final calon = orang.where((o) => dekat(t, o, 0.8)).toList()
        ..sort((a, b) => (t.center - a.kotak.center)
            .distance
            .compareTo((t.center - b.kotak.center).distance));
      if (calon.isEmpty) return t;
      terlihat = true;
      return calon.first.kotak;
    }).toList();
    if (terlihat) {
      orangTerakhir = DateTime.now();
    } else if (DateTime.now().difference(orangTerakhir).inSeconds >= 10) {
      tamu = [];
      status = 'Memantau pintu';
    }
    return r.where((o) {
      // Senjata, dobrak, dan gagang selalu diperiksa
      if (const ['gun', 'weapon', 'human_brakingdoor', 'Handle-Door'].contains(o.label)) {
        return true;
      }
      if (orangKah(o)) return !tamu.any((t) => dekat(t, o, 0.4));
      return !tamu.any((t) => t.contains(o.kotak.center));
    }).toList();
  }

  // Dua kali cocok dalam 8 detik baru dianggap penghuni
  void percaya(String nama, Offset wajah, List<Objek> hasil) {
    final now = DateTime.now();
    if (now.difference(lihat[nama] ?? DateTime(0)).inSeconds > 8) cocok[nama] = 0;
    lihat[nama] = now;
    cocok[nama] = cocok[nama]! + 1;
    if (cocok[nama]! < 2) return;
    for (final o in hasil.where(orangKah)) {
      if (!o.kotak.contains(wajah)) continue;
      if (!tamu.any((t) => dekat(t, o, 0.4))) tamu = [...tamu, o.kotak];
      orangTerakhir = now;
      status = 'Penghuni: $nama';
      return;
    }
  }

  int putaran = 0, lamaMs = 0;
  List<Objek> pintu = []; // hasil model pintu terakhir
  bool orangTadi = false; // ada orang di frame sebelumnya

  Future<void> proses(CameraImage img) async {
    if (sibuk || !mounted) return;
    sibuk = true;
    final mulaiProses = DateTime.now();
    try {
      final (input, b) = siapkan(img, putar);
      final hasil = [
        ...await models[0].deteksi(input),
        // model pintu: tiap frame saat ada orang (kotak gagang harus pas),
        // sesekali saja kalau tidak ada orang
        ...(pintu = (orangTadi || putaran++ % 5 == 0)
            ? await models[1].deteksi(input)
            : []),
        ...await models[2].deteksi(input),
      ];
      // Tanpa orang, deteksi masker dibuang. Kelas yang tidak dipakai juga dibuang.
      final adaOrang = hasil
          .any((o) => o.label.startsWith('human') || o.label == 'face hiding');
      hasil.removeWhere((o) =>
          (o.label.startsWith('person-') && o.skor < (adaOrang ? 0.5 : 0.7)) ||
          o.label == 'Door' ||
          o.label == 'car');
      orangTadi = adaOrang;
      if (hasil.any((o) => o.label.startsWith('human'))) {
        hasil.addAll(await models[3].deteksi(input));
      }
      if (mounted) {
        for (final w in hasil.where((o) => o.label == 'face').toList()) {
          final nama = kenali(pengenal!.kode(input, w.kotak), daftar);
          if (nama != null) percaya(nama, w.kotak.center, hasil);
        }
        lamaMs = DateTime.now().difference(mulaiProses).inMilliseconds;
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
      if (!mounted) tutupModel();
    }
  }

  void nilai(List<Objek> semua) {
    final r = tanpaTamu(semua);
    Iterable<Objek> cari(String k) => r.where((e) => e.label == k);
    final orang = r.where((e) => e.label.startsWith('human'));
    for (final m in cari('face hiding')) {
      cek(jenisKejadian[0], m.skor, 1);
    }
    for (final m in cari('person-with-mask')) {
      cek(jenisKejadian[5], m.skor, 1);
    }
    for (final o in [...orang, ...cari('face hiding')]) {
      cek(jenisKejadian[1], o.skor, batasDetik);
    }
    for (final g in cari('Handle-Door')) {
      // Gagang asli itu kecil, dan harus berada di dekat/di dalam kotak orang
      final luas = g.kotak.width * g.kotak.height / (ukuran * ukuran);
      if (luas < 0.0005 || luas > 0.06) continue;
      if (orang.any((o) => o.kotak.inflate(30).contains(g.kotak.center))) {
        cek(jenisKejadian[2], g.skor, 1);
      }
    }
    for (final o in cari('human_lockunlocking')) {
      cek(jenisKejadian[2], o.skor, 0);
    }
    for (final s in [...cari('gun'), ...cari('weapon')]) {
      if (s.skor >= 0.6) cek(jenisKejadian[3], s.skor, 0);
    }
    for (final o in cari('human_brakingdoor')) {
      cek(jenisKejadian[4], o.skor, 1);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    jam?.cancel();
    pengaturan?.cancel();
    WakelockPlus.disable();
    dataPenghuni?.cancel();
    kameraDilepas = gantiSegmen(false).then((_) async => kamera?.dispose());
    audio.dispose();
    if (!sibuk) tutupModel();
    super.dispose();
  }

  void tutupModel() {
    for (final m in models) {
      m.tutup();
    }
    models.clear();
    pengenal?.tutup();
    pengenal = null;
  }

  Widget label(String t, {Color warna = Colors.black54}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: warna, borderRadius: BorderRadius.circular(20)),
        child: Text(t,
            style: const TextStyle(
                color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    String p(int x) => x.toString().padLeft(2, '0');
    final bahaya = status.startsWith('Peringatan');
    return Container(
      color: const Color(0xFF06101F),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
      child: SafeArea(
        bottom: false,
        child: Column(children: [
          Row(children: [
            const Icon(Icons.shield, color: toska),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('CAM 01 • Pintu Depan',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
            if (kamera?.value.isRecordingVideo ?? false)
              label('● REC', warna: Colors.red),
          ]),
          const SizedBox(height: 10),
          Expanded(
            child: Center(
              // Bingkai mengikuti ukuran gambar kamera
              child: AspectRatio(
                aspectRatio: kamera == null ? 0.75 : 1 / kamera!.value.aspectRatio,
                child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(24)),
              foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: bahaya ? Colors.red : toska, width: 2)),
              child: Stack(alignment: Alignment.center, children: [
                if (kamera == null)
                  const CircularProgressIndicator(color: toska)
                else
                  CameraPreview(kamera!,
                      child: CustomPaint(painter: Kotak(objek, bingkai))),
                Positioned(
                    left: 10,
                    top: 10,
                    child: label(
                        '${p(n.day)}/${p(n.month)}/${n.year}  ${p(n.hour)}:${p(n.minute)}:${p(n.second)}  •  ${(lamaMs / 1000).toStringAsFixed(1)} dtk/deteksi')),
              ]),
            ))),
          ),
          const SizedBox(height: 10),
          label(status, warna: bahaya ? Colors.red : Colors.white12),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: modeTamu ? Colors.orange : toska,
                    minimumSize: const Size.fromHeight(48)),
                onPressed: tombolTamu,
                icon: const Icon(Icons.emoji_people),
                label: const Text('Mode Tamu'),
              ),
            ),
            if (berbunyi) ...[
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: Colors.red, minimumSize: const Size.fromHeight(48)),
                  onPressed: () => setState(diamkan),
                  icon: const Icon(Icons.volume_off),
                  label: const Text('Matikan'),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }
}

class Kotak extends CustomPainter {
  Kotak(this.objek, this.bingkai);
  final List<Objek> objek;
  final Bingkai? bingkai;

  // Hanya untuk tampilan: satu kotak per benda, yang paling penting didahulukan
  List<Objek> ringkas() {
    const sembunyi = {'car', 'Door', 'face', 'human in hurry', 'person-without-mask'};
    const penting = ['gun', 'weapon', 'human_brakingdoor', 'face hiding',
      'person-with-mask', 'human_lockunlocking'];
    int urut(Objek o) => penting.contains(o.label) ? penting.indexOf(o.label) : penting.length;
    final semua = objek.where((o) => !sembunyi.contains(o.label)).toList()
      ..sort((a, b) =>
          urut(a) != urut(b) ? urut(a) - urut(b) : b.skor.compareTo(a.skor));
    final hasil = <Objek>[];
    for (final a in semua) {
      final dobel = hasil.any((b) {
        if (!a.kotak.overlaps(b.kotak)) return false;
        final x = a.kotak.intersect(b.kotak);
        final irisan = x.width * x.height;
        final gabung = a.kotak.width * a.kotak.height +
            b.kotak.width * b.kotak.height - irisan;
        return irisan / gabung > 0.5;
      });
      if (!dobel) hasil.add(a);
    }
    return hasil;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final b = bingkai;
    if (b == null) return;
    final garis = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = toska;
    for (final o in ringkas()) {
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
            style: const TextStyle(color: Colors.white, backgroundColor: Colors.black54)),
        textDirection: TextDirection.ltr,
      )
        ..layout()
        ..paint(canvas, r.topLeft);
    }
  }

  @override
  bool shouldRepaint(Kotak lama) => lama.objek != objek;
}
