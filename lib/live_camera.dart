import 'dart:io';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:camera/camera.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:path_provider/path_provider.dart';
import 'detektor.dart';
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
  bool modeTamu = false;
  DateTime awal = DateTime.now();
  String segmen = '';
  String status = 'Menyiapkan kamera...';
  bool alarmAktif = true, sibuk = false, atur = false, berbunyi = false;
  int batasDetik = 15, putar = 90;

  Future<Directory> folderRekaman() async {
    final dokumen = await getApplicationDocumentsDirectory();
    final folder = Directory('${dokumen.path}/rekaman');
    if (!await folder.exists()) await folder.create(recursive: true);
    return folder;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    pengaturan = userDoc.snapshots().listen((d) {
      alarmAktif = d.data()?['alarmAktif'] ?? true;
      batasDetik = d.data()?['batasDetik'] ?? 15;
      if (!alarmAktif) diamkan();
    });
    mulaiKamera();
  }

  Future<void> mulaiKamera() async {
    try {
      // Rekaman lebih dari 3 hari dihapus agar memori HP tidak penuh
      for (final f in (await folderRekaman()).listSync()) {
        if (DateTime.now().difference(f.statSync().modified).inDays >= 3) f.deleteSync();
      }
      models.add(await Model.muat('mencurigakan', kelasKeamanan));
      models.add(await Model.muat('pintu', kelasPintu));
      models.add(await Model.muat('masker', kelasMasker));
      models.add(await Model.muat('wajah', kelasWajah));
      final d = (await availableCameras()).first;
      putar = d.sensorOrientation;
      final k = CameraController(d, ResolutionPreset.medium,
          enableAudio: false,
          videoBitrate: 1000000,
          imageFormatGroup: ImageFormatGroup.yuv420);
      await k.initialize();
      if (!mounted) {
        await k.dispose();
        return;
      }
      kamera = k;
      await mulaiSegmen();
      await WakelockPlus.enable();
      jam = Timer.periodic(const Duration(seconds: 1), (_) {
        if (DateTime.now().difference(awal).inSeconds >= 60) gantiSegmen(true);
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
        if (DateTime.now().difference(awal).inSeconds >= 60) gantiSegmen(true);
        if (mounted) setState(() {});
      });
    }
  }

  // Picu jika kondisi bertahan selama [detik], jeda deteksi <5 detik diabaikan
  void cek(String jenis, double akurasi, int detik) {
    // Saat tamu, hanya senjata dan dobrak yang tetap membunyikan alarm
    if (modeTamu && jenis != jenisKejadian[3] && jenis != jenisKejadian[4]) return;
    final now = DateTime.now();
    final last = terakhir[jenis];
    if (last == null || now.difference(last).inMilliseconds > 5000) mulai[jenis] = now;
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
      audio.play(AssetSource(suara)).catchError((e) {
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

  // Hentikan alarm dan tandai orang ini sebagai tamu
  void tombolTamu() {
    setState(() {
      modeTamu = true;
      orangTerakhir = DateTime.now();
      diamkan();
      for (final r in aktif) {
        r.update({'tamu': true}).catchError((_) {});
      }
      aktif.clear();
      status = 'Ditandai sebagai tamu';
    });
  }

  Future<void> proses(CameraImage img) async {
    if (sibuk || !mounted) return;
    sibuk = true;
    try {
      final (input, b) = siapkan(img, putar);
      final hasil = [
        ...await models[0].deteksi(input),
        ...await models[1].deteksi(input),
        ...await models[2].deteksi(input),
      ];
      if (hasil.any((o) => o.label.startsWith('human'))) {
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
    }
  }

  void nilai(List<Objek> r) {
    // Tanda tamu berakhir sendiri setelah orangnya pergi (10 detik tidak terlihat)
    if (r.any((e) => e.label.startsWith('human') || e.label == 'face hiding')) {
      orangTerakhir = DateTime.now();
    } else if (modeTamu && DateTime.now().difference(orangTerakhir).inSeconds >= 10) {
      modeTamu = false;
      status = 'Memantau pintu';
    }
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
      if (orang.any((o) => o.kotak.overlaps(g.kotak))) cek(jenisKejadian[2], g.skor, 2);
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    jam?.cancel();
    pengaturan?.cancel();
    WakelockPlus.disable();
    gantiSegmen(false).then((_) => kamera?.dispose());
    audio.dispose();
    for (final m in models) {
      m.tutup();
    }
    super.dispose();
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
            child: Container(
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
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
                        '${p(n.day)}/${p(n.month)}/${n.year}  ${p(n.hour)}:${p(n.minute)}:${p(n.second)}')),
              ]),
            ),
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
