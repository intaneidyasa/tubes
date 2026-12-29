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
CollectionReference<Map<String, dynamic>> get tamu => userDoc.collection('tamu');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (FirebaseAuth.instance.currentUser == null) {
    await FirebaseAuth.instance.signInAnonymously();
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
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(color: navy.withAlpha(22), blurRadius: 16, offset: const Offset(0, 6))
          ]),
      child: Material(color: warna, borderRadius: BorderRadius.circular(22), child: isi),
    );

Widget judul(String t) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(t,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: navy)),
    );

Widget header(String t, String sub, IconData ikon) => Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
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
  return kartu(ListTile(
    leading: CircleAvatar(
        backgroundColor: Color(0xFFE3EEFB),
        child: Icon(ikonJenis(d['jenis']), color: biru)),
    title: Text(d['jenis']),
    subtitle: Text('${p(t.day)}/${p(t.month)}/${t.year} ${p(t.hour)}.${p(t.minute)}'),
    trailing: Text('${(d['akurasi'] * 100).round()}%'),
  ));
}

class Utama extends StatefulWidget {
  const Utama({super.key});
  @override
  State<Utama> createState() => _UtamaState();
}

class _UtamaState extends State<Utama> {
  int i = 0;

  Widget menu(int n, IconData ikon, String label) => InkWell(
        onTap: () => setState(() => i = n),
        child: SizedBox(
          width: 64,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(ikon, color: i == n ? biru : Colors.grey),
            Text(label,
                style: TextStyle(fontSize: 11, color: i == n ? biru : Colors.grey)),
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
      floatingActionButton: FloatingActionButton.large(
        backgroundColor: biru,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        onPressed: () => setState(() => i = 2),
        child: const Icon(Icons.shield),
      ),
      bottomNavigationBar: BottomAppBar(
        color: Colors.white,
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

