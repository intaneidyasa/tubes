import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'main.dart';

class Profil extends StatelessWidget {
  const Profil({super.key});

  Future<Directory> folderRekaman() async {
    final root = await getApplicationDocumentsDirectory();
    final folder = Directory('${root.path}/rekaman');
    if (!await folder.exists()) await folder.create(recursive: true);
    return folder;
  }

  Future<void> hapusKejadian(QueryDocumentSnapshot<Map<String, dynamic>> d) async {
    await d.reference.delete();
  }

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
              secondary: const Icon(Icons.notifications_active, color: biru),
              title: const Text('Alarm suara'),
              subtitle: const Text('Aktif atau nonaktif'),
              value: data?['alarmAktif'] ?? true,
              onChanged: (v) => simpan({'alarmAktif': v}),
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
      judul('Data'),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red, minimumSize: const Size.fromHeight(50)),
        icon: const Icon(Icons.delete_sweep),
        label: const Text('Reset semua riwayat'),
        onPressed: () async {
          final konfirmasi = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Konfirmasi'),
              content: const Text('Hapus SEMUA riwayat dan rekaman CCTV?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Batal'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Hapus'),
                ),
              ],
            ),
          );
          if (konfirmasi != true) return;
          final semua = await riwayat.get();
          for (final d in semua.docs) {
            await hapusKejadian(d);
          }
          for (final f in (await folderRekaman()).listSync()) {
            f.deleteSync();
          }
        },
      ),
      judul('Tentang Aplikasi'),
      kartu(const ListTile(
        leading: Icon(Icons.shield, color: toska),
        title: Text('Jaga Pintu'),
        subtitle: Text(
            'Aplikasi keamanan rumah berbasis computer vision yang mendeteksi aktivitas mencurigakan di depan pintu, membunyikan alarm, dan mencatat riwayat.'),
      )),
      judul('Pengembang'),
      for (final p in const [
        ('Intan Pratama Meidyasari', '1062539'),
        ('Tiara Citra Lestari', '1062558'),
      ])
        kartu(ListTile(
          leading: CircleAvatar(
              backgroundColor: biru, foregroundColor: Colors.white, child: Text(p.$1[0])),
          title: Text(p.$1),
          subtitle: Text(p.$2),
        )),
      const Text(
        'Mahasiswa Prodi D4 Teknologi Rekayasa Perangkat Lunak,\nJurusan Informatika dan Bisnis,\nPoliteknik Manufaktur Negeri Bangka Belitung',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: Colors.blueGrey),
      ),
    ]);
  }
}

