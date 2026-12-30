import 'package:firebase_auth/firebase_auth.dart';
import 'login.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'daftar_wajah.dart';
import 'main.dart';

class Profil extends StatelessWidget {
  const Profil({super.key});

  void ubahNama(BuildContext context, DocumentReference ref, String lama) {
    var nama = lama;
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Ubah nama penghuni'),
        content: TextFormField(initialValue: lama, onChanged: (v) => nama = v),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Batal')),
          FilledButton(
              onPressed: () {
                if (nama.trim().isEmpty) return;
                ref.update({'nama': nama.trim()});
                Navigator.pop(c);
              },
              child: const Text('Simpan')),
        ],
      ),
    );
  }

  void tambah(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const DaftarWajah()));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(20), children: [
      const CircleAvatar(
          radius: 44,
          backgroundColor: Color(0xFFE3EEFB),
          child: Icon(Icons.home_rounded, size: 44, color: biru)),
      const SizedBox(height: 20),
      // Nama akun yang dipakai pada sapaan di Beranda
      StreamBuilder(
        stream: FirebaseAuth.instance.userChanges(),
        builder: (context, snap) {
          final akun = FirebaseAuth.instance.currentUser;
          final nama = akun?.displayName ?? '';
          return kartu(ListTile(
            leading: const Icon(Icons.badge, color: biru),
            title: Text(nama.isEmpty ? 'Nama belum diisi' : nama),
            subtitle: Text(akun?.email ?? ''),
            trailing: const Icon(Icons.edit, color: biru),
            onTap: () {
              var baru = nama;
              showDialog(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Ubah nama akun'),
                  content: TextFormField(initialValue: nama, onChanged: (v) => baru = v),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c), child: const Text('Batal')),
                    FilledButton(
                        onPressed: () {
                          if (baru.trim().isEmpty) return;
                          akun?.updateDisplayName(baru.trim());
                          Navigator.pop(c);
                        },
                        child: const Text('Simpan')),
                  ],
                ),
              );
            },
          ));
        },
      ),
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
      judul('Penghuni Rumah'),
      StreamBuilder(
        stream: penghuni.snapshots(),
        builder: (context, snap) => Wrap(spacing: 12, children: [
          for (final d in snap.data?.docs ?? [])
            SizedBox(
              width: 104,
              child: kartu(Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Column(children: [
                  CircleAvatar(
                      radius: 33,
                      backgroundColor: toska,
                      child: CircleAvatar(
                          radius: 30,
                          backgroundImage: MemoryImage(base64Decode(d['foto'])))),
                  const SizedBox(height: 8),
                  Text(d['nama'],
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconButton(
                      icon: const Icon(Icons.edit, color: biru, size: 20),
                      onPressed: () => ubahNama(context, d.reference, d['nama'])),
                  IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                      onPressed: () async {
                        if (await konfirmasi(context, 'Hapus penghuni ini?')) {
                          await d.reference.delete();
                        }
                      }),
                  ]),
                ]),
              )),
            ),
          SizedBox(
            width: 104,
            child: kartu(
              InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => tambah(context),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 41),
                  child: Column(children: [
                    Icon(Icons.person_add_alt_1, color: Colors.white, size: 34),
                    SizedBox(height: 8),
                    Text('Tambah', style: TextStyle(color: Colors.white)),
                  ]),
                ),
              ),
              warna: biru,
            ),
          ),
        ]),
      ),
      judul('Data'),
      tombolAksi(
        Icons.delete_sweep_rounded,
        'Reset semua riwayat',
        'Hapus semua kejadian dan rekaman CCTV',
        Colors.red,
        () async {
          if (!await konfirmasi(context, 'Hapus SEMUA riwayat dan rekaman CCTV?')) return;
          final semua = await riwayat.get();
          for (final d in semua.docs) {
            await hapusKejadian(d);
          }
          for (final f in (await folderRekaman()).listSync()) {
            f.deleteSync();
          }
          if (context.mounted) pesan(context, 'Riwayat berhasil dihapus');
        },
      ),
      tombolAksi(
        Icons.logout_rounded,
        'Keluar akun',
        'Keluar dari akun ini',
        biru,
        () async {
          if (!await konfirmasi(context, 'Yakin ingin keluar dari akun ini?',
              ikon: Icons.logout_rounded, warna: biru, tombol: 'Keluar')) {
            return;
          }
          await FirebaseAuth.instance.signOut();
          if (!context.mounted) return;
          Navigator.pushAndRemoveUntil(
              context, MaterialPageRoute(builder: (_) => const Login()), (_) => false);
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
      kartu(Column(children: [
        for (final n in const [
          ('Intan Pratama Meidyasari', '1062539'),
          ('Tiara Citra Lestari', '1062558'),
        ])
          ListTile(
            leading: CircleAvatar(
                backgroundColor: biru, foregroundColor: Colors.white, child: Text(n.$1[0])),
            title: Text(n.$1,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            subtitle: Text('NIM ${n.$2}', style: const TextStyle(fontSize: 12)),
          ),
        const Divider(indent: 20, endIndent: 20),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 18),
          child: Text(
            'Mahasiswa Prodi D4 Teknologi Rekayasa Perangkat Lunak, Jurusan Informatika dan Bisnis, Politeknik Manufaktur Negeri Bangka Belitung',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.blueGrey),
          ),
        ),
      ])),
    ]);
  }
}

Widget tombolAksi(
        IconData ikon, String teks, String sub, Color warna, VoidCallback aksi) =>
    kartu(InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: aksi,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          CircleAvatar(
              backgroundColor: warna.withAlpha(30), child: Icon(ikon, color: warna)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(teks,
                  style: TextStyle(fontWeight: FontWeight.w700, color: warna)),
              Text(sub, style: const TextStyle(fontSize: 11, color: Colors.blueGrey)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: warna),
        ]),
      ),
    ));
