import 'package:flutter/material.dart';
import 'main.dart';

class Panduan extends StatelessWidget {
  const Panduan({super.key});

  @override
  Widget build(BuildContext context) {
    const langkah = [
      ('Pasang kamera', 'Letakkan HP stabil menghadap pintu, gagang terlihat jelas.'),
      ('Mulai pantau', 'Tekan tombol kamera di tengah. Pemantauan hanya jalan di halaman itu.'),
      ('Alarm', 'Berbunyi jika ada masker, senjata, orang lama di pintu, atau gagang dipegang.'),
      ('Ada tamu', 'Tekan Mode Tamu di Live Camera untuk menghentikan alarm dan menandai orang itu sebagai tamu.'),
      ('Cek riwayat', 'Semua kejadian tersimpan. Geser kartu untuk menghapus.'),
    ];
    return ListView(padding: const EdgeInsets.all(20), children: [
      for (var i = 0; i < langkah.length; i++)
        kartu(ListTile(
          contentPadding: const EdgeInsets.all(14),
          leading: CircleAvatar(
              backgroundColor: biru,
              foregroundColor: Colors.white,
              child: Text('${i + 1}')),
          title: Text(langkah[i].$1),
          subtitle: Text(langkah[i].$2),
        )),
    ]);
  }
}

