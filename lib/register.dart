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
  final email = TextEditingController();
  final sandi = TextEditingController();
  final ulang = TextEditingController();
  bool proses = false;

  Future<void> daftar() async {
    if (sandi.text != ulang.text) return pesan(context, 'Kata sandi tidak sama');
    setState(() => proses = true);
    try {
      await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email.text.trim(), password: sandi.text);
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
          context, MaterialPageRoute(builder: (_) => const Utama()), (_) => false);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => proses = false);
      pesan(context, 'Gagal daftar: ${e.message}');
    }
  }

  @override
  void dispose() {
    email.dispose();
    sandi.dispose();
    ulang.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => kerangka('Daftar Akun', [
        isian(email, 'Email', Icons.email),
        isian(sandi, 'Kata sandi (min. 6 karakter)', Icons.lock, rahasia: true),
        isian(ulang, 'Ulangi kata sandi', Icons.lock_outline, rahasia: true),
        tombol('Daftar', proses ? null : daftar),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Sudah punya akun? Masuk'),
        ),
      ]);
}
