import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'login.dart';
import 'main.dart';

class Register extends StatefulWidget {
  const Register({super.key});
  @override
  State<Register> createState() => _RegisterState();
}

class _RegisterState extends State<Register> {
  final nama = TextEditingController();
  final email = TextEditingController();
  final sandi = TextEditingController();
  final ulang = TextEditingController();
  bool proses = false;

  String galat(FirebaseAuthException e) => switch (e.code) {
        'email-already-in-use' => 'Email ini sudah terdaftar',
        'invalid-email' => 'Format email tidak valid',
        'weak-password' => 'Kata sandi terlalu lemah',
        'network-request-failed' => 'Tidak ada koneksi internet',
        _ => e.message ?? e.code,
      };

  Future<void> daftar() async {
    final n = nama.text.trim();
    if (n.isEmpty) return pesan(context, 'Nama wajib diisi');
    if (email.text.trim().isEmpty) return pesan(context, 'Email wajib diisi');
    if (sandi.text.length < 6) return pesan(context, 'Kata sandi minimal 6 karakter');
    if (sandi.text != ulang.text) return pesan(context, 'Kata sandi tidak sama');
    setState(() => proses = true);
    try {
      final akun = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email.text.trim(), password: sandi.text);
      await akun.user?.updateDisplayName(n);
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
          context, MaterialPageRoute(builder: (_) => const Utama()), (_) => false);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => proses = false);
      pesan(context, 'Gagal daftar: ${galat(e)}');
    }
  }

  @override
  void dispose() {
    nama.dispose();
    email.dispose();
    sandi.dispose();
    ulang.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => kerangka(
        'Buat Akun',
        sub: 'Isi data di bawah untuk mulai menjaga rumahmu',
        kembali: true,
        [
          isian(nama, 'Nama lengkap', Icons.person, jenis: TextInputType.name),
          isian(email, 'Email', Icons.email),
          isian(sandi, 'Kata sandi (min. 6 karakter)', Icons.lock, rahasia: true),
          isian(ulang, 'Ulangi kata sandi', Icons.lock_outline, rahasia: true),
          const SizedBox(height: 4),
          tombol('Daftar', proses ? null : daftar, memuat: proses),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Sudah punya akun? Masuk'),
          ),
        ],
      );
}
