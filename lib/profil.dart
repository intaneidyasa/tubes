import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'daftar_wajah.dart';
import 'main.dart';

class Profil extends StatelessWidget {
  const Profil({super.key});

  // Penghuni didaftarkan lewat kamera live, bukan galeri
  void tambah(BuildContext context) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => const DaftarWajah()));

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(20), children: [
      const CircleAvatar(
          radius: 44,
          backgroundColor: Color(0xFFE3EEFB),
          child: Icon(Icons.home_rounded, size: 44, color: biru)),
      judul('Pengaturan'),
      StreamBuilder(
        stream: userDoc.snapshots(),
        builder: (context, snap) {
          final data = snap.data?.data();
          final int detik = data?['batasDetik'] ?? 30;
          void simpan(Map<String, dynamic> m) => userDoc.set(m, SetOptions(merge: true));
          return kartu(Column(children: [
            ListTile(
              title: const Text('Batas waktu di depan pintu'),
              trailing: DropdownButton<int>(
                value: detik,
                items: [
                  for (final s in [10, 15, 30, 60])
                    DropdownMenuItem(value: s, child: Text('$s detik'))
                ],
                onChanged: (v) => simpan({'batasDetik': v}),
              ),
            ),
          ]));
        },
      ),
      judul('Foto Penghuni'),
      FilledButton.icon(
        onPressed: () => tambah(context),
        icon: const Icon(Icons.add_a_photo),
        label: const Text('Tambah foto penghuni'),
      ),
      StreamBuilder(
        stream: penghuni.snapshots(),
        builder: (context, snap) => Column(children: [
          for (final d in snap.data?.docs ?? [])
            kartu(ListTile(
              leading: CircleAvatar(backgroundImage: MemoryImage(base64Decode(d['foto']))),
              title: Text(d['nama']),
              trailing: IconButton(
                icon: const Icon(Icons.delete),
                onPressed: () => d.reference.delete(),
              ),
            )),
        ]),
      ),
    ]);
  }
}

