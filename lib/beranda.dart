import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'main.dart';

class Beranda extends StatelessWidget {
  const Beranda({super.key, required this.bukaKamera});
  final VoidCallback bukaKamera;

  Widget lingkaran(int n, String label, Color warna) => Column(children: [
        Container(
          width: 70,
          height: 70,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: warna.withAlpha(90), width: 7)),
          child: Text('$n',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: warna)),
        ),
        const SizedBox(height: 6),
        Text(label, style: TextStyle(fontSize: 12, color: warna)),
      ]);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final jam = now.hour;
    final waktu = jam < 11 ? 'Pagi' : jam < 15 ? 'Siang' : jam < 18 ? 'Sore' : 'Malam';
    return StreamBuilder(
      stream: riwayat.orderBy('waktu', descending: true).snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Gagal memuat: ${snap.error}'));
        final docs = snap.data?.docs ?? [];
        final hari = docs
            .where((d) => DateUtils.isSameDay(d['waktu'].toDate(), now))
            .length;
        final minggu = docs
            .where((d) => now.difference(d['waktu'].toDate()).inDays < 7)
            .length;
        return ListView(padding: EdgeInsets.zero, children: [
          header('Selamat $waktu', 'Rumahmu kami jaga', Icons.shield),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          kartu(
            ListTile(
              contentPadding: const EdgeInsets.all(18),
              onTap: bukaKamera,
              leading: const Icon(Icons.security, color: Colors.white, size: 40),
              title: const Text('Aktifkan pemantauan',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              subtitle: const Text('Ketuk untuk membuka Live Camera',
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white),
            ),
            warna: toska,
          ),
          judul('Ringkasan Dashboard'),
          kartu(Padding(
            padding: const EdgeInsets.all(16),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              lingkaran(hari, 'Hari ini', biru),
              lingkaran(minggu, '7 hari', Colors.orange),
              lingkaran(docs.length, 'Total', toska),
            ]),
          )),
          judul('Perlu Perhatian'),
          if (docs.isEmpty)
            kartu(const ListTile(
              leading: Icon(Icons.check_circle_outline, color: Colors.green),
              title: Text('Semua aman!'),
              subtitle: Text('Belum ada kejadian mencurigakan.'),
            )),
          for (final d in docs.take(3)) kejadian(d),
            ]),
          ),
        ]);
      },
    );
  }
}

