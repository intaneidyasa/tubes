import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'beranda.dart';
import 'firebase_options.dart';
import 'live_camera.dart';
import 'panduan.dart';
import 'profil.dart';
import 'riwayat.dart';
import 'splash_screen.dart';

/// Dipakai agar kamera Live dilepas sebelum halaman daftar wajah membukanya
final lepasKamera = ValueNotifier(0);
Future<void> kameraDilepas = Future.value();

const navy = Color(0xFF0B2545);
const biru = Color(0xFF1565C0);
const toska = Color(0xFF13A89E);
const latar = Color(0xFFF3F6FB);
const gradasi = LinearGradient(
    begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [navy, biru]);
const jenisKejadian = ['Masker fullface', 'Terlalu lama di pintu', 'Memegang gagang pintu',
  'Senjata terdeteksi', 'Mendobrak pintu', 'Memakai masker medis'];

DocumentReference<Map<String, dynamic>> get userDoc => FirebaseFirestore.instance
    .collection('users')
    .doc(FirebaseAuth.instance.currentUser!.uid);
CollectionReference<Map<String, dynamic>> get riwayat => userDoc.collection('riwayat');
CollectionReference<Map<String, dynamic>> get penghuni => userDoc.collection('penghuni');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    if (FirebaseAuth.instance.currentUser == null) {
      await FirebaseAuth.instance.signInAnonymously();
    }
  } catch (e) {
    runApp(MaterialApp(
      home: Scaffold(body: Center(child: Text('Gagal terhubung ke Firebase:\n$e'))),
    ));
    return;
  }
  runApp(MaterialApp(
    title: 'Jaga Pintu',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: biru, primary: biru),
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: latar),
    home: const SplashScreen(),
  ));
}

Widget kartu(Widget isi, {Color warna = Colors.white}) => Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: biru.withAlpha(25)),
          boxShadow: [
            BoxShadow(color: navy.withAlpha(28), blurRadius: 22, offset: const Offset(0, 10))
          ]),
      child: Material(color: warna, borderRadius: BorderRadius.circular(24), child: isi),
    );

Future<bool> konfirmasi(BuildContext context, String pesan) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.delete_forever, color: Colors.red, size: 40),
        title: const Text('Yakin?'),
        content: Text(pesan, textAlign: TextAlign.center),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Hapus')),
        ],
      ),
    ) ??
    false;

/// Rekaman CCTV tidak ikut dihapus karena dipakai bersama
Future<void> hapusKejadian(QueryDocumentSnapshot<Map<String, dynamic>> d) =>
    d.reference.delete();

/// Diputar lewat volume ALARM, jadi tetap bunyi walau nada dering dibisukan
Future<void> bunyikan(AudioPlayer audio, String file) async {
  await audio.setAudioContext(AudioContext(
      android: const AudioContextAndroid(
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.alarm,
          audioFocus: AndroidAudioFocus.gainTransient)));
  await audio.stop();
  await audio.play(
      AssetSource(file, mimeType: file.endsWith('.wav') ? 'audio/wav' : 'audio/mpeg'),
      volume: 1);
}

Widget judul(String t) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(t,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: navy)),
    );

Widget header(String t, String sub, IconData ikon) => Container(
      decoration: const BoxDecoration(
          gradient: gradasi, border: Border(bottom: BorderSide(color: toska, width: 3))),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Row(children: [
            Icon(ikon, color: toska, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
                Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 11)),
              ]),
            ),
          ]),
        ),
      ),
    );

Future<Directory> folderRekaman() async {
  final d = await getApplicationDocumentsDirectory();
  return Directory('${d.path}/rekaman').create();
}

IconData ikonJenis(String j) => j.contains('masker') || j.contains('Masker')
    ? Icons.masks
    : j.contains('Senjata')
        ? Icons.gpp_bad
        : j.contains('lama')
            ? Icons.timer
            : Icons.door_front_door;

Widget kejadian(QueryDocumentSnapshot<Map<String, dynamic>> d) {
  final t = (d['waktu'] as Timestamp).toDate();
  String p(int n) => n.toString().padLeft(2, '0');
  final String jenis = d['jenis'];
  final String? video = d.data()['video'];
  final warna = jenis.contains('Senjata') || jenis.contains('Mendobrak')
      ? Colors.red
      : Colors.orange;
  return Builder(
    builder: (context) => kartu(ListTile(
      contentPadding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: warna.withAlpha(30), borderRadius: BorderRadius.circular(14)),
        child: Icon(ikonJenis(jenis), color: warna),
      ),
      title: Text(d.data()['tamu'] == true ? '$jenis (Tamu)' : jenis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      subtitle: Text(
          '${p(t.day)}/${p(t.month)}/${t.year} ${p(t.hour)}.${p(t.minute)} • ${(d['akurasi'] * 100).round()}%',
          style: const TextStyle(fontSize: 12)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (video != null)
          IconButton(
            tooltip: 'Putar video',
            icon: const Icon(Icons.play_circle_fill, color: biru, size: 30),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => PutarVideo(video, d.data()['detik'] ?? 0))),
          ),
        IconButton(
          tooltip: 'Hapus',
          icon: const Icon(Icons.delete_outline, color: Colors.red),
          onPressed: () async {
            if (await konfirmasi(context, 'Hapus kejadian ini?')) await hapusKejadian(d);
          },
        ),
      ]),
    )),
  );
}

class Utama extends StatefulWidget {
  const Utama({super.key});
  @override
  State<Utama> createState() => _UtamaState();
}

class _UtamaState extends State<Utama> {
  int i = 0;
  bool kameraDibuka = false;

  @override
  void initState() {
    super.initState();
    lepasKamera.addListener(() => setState(() => kameraDibuka = false));
  }

  Widget menu(int n, IconData ikon, String label) => InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => setState(() => i = n),
        child: SizedBox(
          width: 64,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              decoration: BoxDecoration(
                  color: i == n ? toska.withAlpha(60) : Colors.transparent,
                  borderRadius: BorderRadius.circular(14)),
              child: Icon(ikon, color: i == n ? toska : Colors.white54),
            ),
            Text(label,
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: i == n ? FontWeight.w700 : FontWeight.w400,
                    color: i == n ? Colors.white : Colors.white54)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    const nama = ['Beranda', 'Panduan', 'Live Camera', 'Riwayat', 'Profil'];
    const info = [
      ('Cara memakai aplikasi', Icons.menu_book),
      ('Pantauan langsung', Icons.videocam),
      ('Catatan kejadian', Icons.history),
      ('Pengaturan dan penghuni', Icons.person),
    ];
    if (i == 2) kameraDibuka = true;
    final halaman = switch (i) {
      0 => Beranda(bukaKamera: () => setState(() => i = 2)),
      1 => const Panduan(),
      3 => const Riwayat(),
      4 => const Profil(),
      _ => const SizedBox(),
    };
    return Scaffold(
      // Kamera tetap hidup saat pindah menu, seperti CCTV
      body: IndexedStack(index: i == 2 ? 1 : 0, children: [
        i == 0 || i == 2
            ? halaman
            : Column(children: [
                header(nama[i], info[i - 1].$1, info[i - 1].$2),
                Expanded(child: halaman),
              ]),
        kameraDibuka ? const LiveCamera() : const SizedBox(),
      ]),
      bottomNavigationBar: Container(
        color: navy,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              menu(0, Icons.home_rounded, 'Beranda'),
              menu(1, Icons.menu_book_rounded, 'Panduan'),
              menu(2, Icons.videocam_rounded, 'Live'),
              menu(3, Icons.history_rounded, 'Riwayat'),
              menu(4, Icons.person_rounded, 'Profil'),
            ]),
          ),
        ),
      ),
    );
  }
}
