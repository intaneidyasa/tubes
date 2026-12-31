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
        tombol('Masuk', proses ? null : masuk, memuat: proses),
        TextButton(
          onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const Register())),
          child: const Text('Belum punya akun? Daftar'),
        ),
      ]);
}

void pesan(BuildContext context, String t) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

/// Kolom isian. Kalau [rahasia], ada ikon mata untuk melihat atau menyembunyikan isinya.
class KolomIsian extends StatefulWidget {
  const KolomIsian(this.c, this.label, this.ikon,
      {super.key, this.rahasia = false, this.jenis});
  final TextEditingController c;
  final String label;
  final IconData ikon;
  final bool rahasia;
  final TextInputType? jenis;
  @override
  State<KolomIsian> createState() => _KolomIsianState();
}

class _KolomIsianState extends State<KolomIsian> {
  bool sembunyi = true;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: widget.c,
          obscureText: widget.rahasia && sembunyi,
          keyboardType: widget.jenis,
          textCapitalization: widget.jenis == TextInputType.name
              ? TextCapitalization.words
              : TextCapitalization.none,
          decoration: InputDecoration(
            labelText: widget.label,
            prefixIcon: Icon(widget.ikon, color: biru),
            suffixIcon: widget.rahasia
                ? IconButton(
                    tooltip: sembunyi ? 'Lihat kata sandi' : 'Sembunyikan kata sandi',
                    icon: Icon(
                        sembunyi ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: Colors.blueGrey),
                    onPressed: () => setState(() => sembunyi = !sembunyi),
                  )
                : null,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      );
}

Widget isian(TextEditingController c, String label, IconData ikon,
        {bool rahasia = false, TextInputType? jenis}) =>
    KolomIsian(c, label, ikon,
        rahasia: rahasia,
        jenis: jenis ?? (rahasia ? null : TextInputType.emailAddress));

Widget tombol(String t, VoidCallback? aksi, {bool memuat = false}) => FilledButton(
    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
    onPressed: aksi,
    child: memuat
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
        : Text(t));

Widget kerangka(String judulHalaman, List<Widget> isi,
        {String? sub, bool kembali = false}) =>
    Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: gradasi),
        child: Stack(children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
              Image.asset('assets/logo/icon.png', width: 100, height: 100, fit: BoxFit.contain,),                const Text('Jaga Pintu',
                    style: TextStyle(
                        color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
                const SizedBox(height: 24),
                kartu(Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(children: [
                    judul(judulHalaman),
                    if (sub != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(sub,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12, color: Colors.blueGrey)),
                      ),
                    ...isi,
                  ]),
                )),
              ]),
            ),
          ),
          if (kembali)
            SafeArea(
              child: Builder(
                builder: (context) => Padding(
                  padding: const EdgeInsets.all(8),
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
