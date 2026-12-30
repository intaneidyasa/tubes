import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'main.dart';
import 'register.dart';

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final email = TextEditingController();
  final sandi = TextEditingController();
  bool proses = false;

  Future<void> masuk() async {
    setState(() => proses = true);
    try {
      await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email.text.trim(), password: sandi.text);
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
          context, MaterialPageRoute(builder: (_) => const Utama()), (_) => false);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => proses = false);
      pesan(context, 'Gagal masuk: ${e.message}');
    }
  }

  @override
  void dispose() {
    email.dispose();
    sandi.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => kerangka('Masuk', [
        isian(email, 'Email', Icons.email),
        isian(sandi, 'Kata sandi', Icons.lock, rahasia: true),
        tombol('Masuk', proses ? null : masuk),
        TextButton(
          onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const Register())),
          child: const Text('Belum punya akun? Daftar'),
        ),
      ]);
}

void pesan(BuildContext context, String t) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

Widget isian(TextEditingController c, String label, IconData ikon, {bool rahasia = false}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        obscureText: rahasia,
        keyboardType: rahasia ? null : TextInputType.emailAddress,
        decoration: InputDecoration(
            labelText: label,
            prefixIcon: Icon(ikon, color: biru),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16))),
      ),
    );

Widget tombol(String t, VoidCallback? aksi) => FilledButton(
    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
    onPressed: aksi,
    child: Text(t));

Widget kerangka(String judulHalaman, List<Widget> isi) => Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: gradasi),
        alignment: Alignment.center,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Icon(Icons.shield, size: 80, color: Colors.white),
            const Text('Jaga Pintu',
                style: TextStyle(
                    color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            kartu(Padding(
              padding: const EdgeInsets.all(22),
              child: Column(children: [judul(judulHalaman), ...isi]),
            )),
          ]),
        ),
      ),
    );
