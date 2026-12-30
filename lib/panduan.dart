import 'package:flutter/material.dart';
import 'main.dart';

class Panduan extends StatelessWidget {
  const Panduan({super.key});

  @override
  Widget build(BuildContext context) {
    const langkah = [
      (Icons.phone_android, 'Pasang kamera', 'Letakkan HP stabil menghadap pintu dan sambungkan ke charger.'),
      (Icons.videocam, 'Mulai pantau', 'Buka menu Live. Rekaman berjalan selama aplikasi terbuka.'),
      (Icons.notifications_active, 'Saat alarm', 'Cek layar, lalu tekan Matikan jika sudah aman.'),
      (Icons.emoji_people, 'Ada tamu', 'Tekan Mode Tamu saat tamu terlihat. Orang lain tetap memicu alarm.'),
      (Icons.history, 'Cek riwayat', 'Lihat peringatan dan rekaman per hari.'),
    ];
    return ListView(padding: const EdgeInsets.all(20), children: [
      for (var i = 0; i < langkah.length; i++)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Column(children: [
              CircleAvatar(
                  radius: 20,
                  backgroundColor: i.isEven ? biru : toska,
                  child: Icon(langkah[i].$1, color: Colors.white, size: 20)),
              if (i < langkah.length - 1)
                Expanded(child: Container(width: 2, color: biru.withAlpha(60))),
            ]),
            const SizedBox(width: 14),
            Expanded(
              child: kartu(Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('LANGKAH ${i + 1}',
                      style: const TextStyle(
                          fontSize: 10, color: toska, fontWeight: FontWeight.w800)),
                  Text(langkah[i].$2,
                      style: const TextStyle(fontWeight: FontWeight.w700, color: navy)),
                  const SizedBox(height: 4),
                  Text(langkah[i].$3,
                      style: const TextStyle(fontSize: 12, color: Colors.blueGrey)),
                ]),
              )),
            ),
          ]),
        ),
    ]);
  }
}
