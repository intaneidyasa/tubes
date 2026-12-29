import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'beranda.dart';
import 'firebase_options.dart';
import 'live_camera.dart';
import 'panduan.dart';
import 'profil.dart';
import 'riwayat.dart';
import 'splash_screen.dart';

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

Future<void> hapusKejadian(QueryDocumentSnapshot<Map<String, dynamic>> d) async {
  final video = d.data()['video'];
  d.reference.delete();
  if (video != null && await File(video).exists()) await File(video).delete();
}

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
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      decoration: const BoxDecoration(
          gradient: gradasi,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(32))),
      child: SafeArea(
        bottom: false,
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
              Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ]),
          ),
          CircleAvatar(
              radius: 26,
              backgroundColor: Colors.white24,
              child: Icon(ikon, color: Colors.white)),
        ]),
      ),
    );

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
      title: Text(jenis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      subtitle: Text(
          '${p(t.day)}/${p(t.month)}/${t.year} ${p(t.hour)}.${p(t.minute)} • ${(d['akurasi'] * 100).round()}%',
          style: const TextStyle(fontSize: 12)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (video != null)
          IconButton(
            tooltip: 'Putar video',
            icon: const Icon(Icons.play_circle_fill, color: biru, size: 30),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => PutarVideo(video))),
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
                  color: i == n ? biru.withAlpha(30) : Colors.transparent,
                  borderRadius: BorderRadius.circular(14)),
              child: Icon(ikon, color: i == n ? biru : Colors.blueGrey.shade300),
            ),
            Text(label,
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: i == n ? FontWeight.w700 : FontWeight.w400,
                    color: i == n ? navy : Colors.blueGrey)),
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
    final halaman = switch (i) {
      0 => Beranda(bukaKamera: () => setState(() => i = 2)),
      1 => const Panduan(),
      2 => const LiveCamera(),
      3 => const Riwayat(),
      _ => const Profil(),
    };
    return Scaffold(
      body: i == 0
          ? halaman
          : Column(children: [
              header(nama[i], info[i - 1].$1, info[i - 1].$2),
              Expanded(child: halaman),
            ]),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: GestureDetector(
        onTap: () => setState(() => i = 2),
        child: Container(
          width: 76,
          height: 76,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                    color: toska.withAlpha(i == 2 ? 170 : 90),
                    blurRadius: 22,
                    offset: const Offset(0, 6))
              ]),
          child: const DecoratedBox(
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [toska, biru, navy])),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.videocam_rounded, color: Colors.white, size: 28),
              Text('LIVE',
                  style: TextStyle(
                      color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      ),
      bottomNavigationBar: BottomAppBar(
        color: Colors.white,
        height: 76,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          menu(0, Icons.home_rounded, 'Beranda'),
          menu(1, Icons.menu_book_rounded, 'Panduan'),
          const SizedBox(width: 90),
          menu(3, Icons.history_rounded, 'Riwayat'),
          menu(4, Icons.person_rounded, 'Profil'),
        ]),
      ),
    );
  }
}

