import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'main.dart';

class Profil extends StatelessWidget {
  const Profil({super.key});

  Future<void> tambah(BuildContext context) async {
    // Foto dikecilkan lalu disimpan di Firestore, tidak perlu Firebase Storage
    final foto = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: 400, maxHeight: 400, imageQuality: 60);
    if (foto == null || !context.mounted) return;
    var nama = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nama penghuni'),
        content: TextField(autofocus: true, onChanged: (v) => nama = v),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true || nama.trim().isEmpty) return;
    await penghuni.add({'nama': nama.trim(), 'foto': base64Encode(await foto.readAsBytes())});
  }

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
          final int detik = data?['batasDetik'] ?? 15;
          void simpan(Map<String, dynamic> m) => userDoc.set(m, SetOptions(merge: true));
          return kartu(Column(children: [
            SwitchListTile(
              title: const Text('Mode tamu'),
              subtitle: const Text('Matikan alarm saat ada tamu'),
              value: data?['modeTamu'] ?? false,
              onChanged: (v) => simpan({'modeTamu': v}),
            ),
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

