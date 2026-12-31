import 'package:firebase_auth/firebase_auth.dart';
import 'login.dart';
import 'package:flutter/material.dart';
import 'main.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) {
        final u = FirebaseAuth.instance.currentUser;
        return u == null || u.isAnonymous ? const Login() : const Utama();
      }));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: gradasi),
        child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Image(image: AssetImage('assets/logo/icon.png'), width: 130, height: 130),
          SizedBox(height: 16),
          Text('Jaga Pintu',
              style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold)),
          Text('Keamanan rumah berbasis AI', style: TextStyle(color: Colors.white70)),
          SizedBox(height: 40),
          CircularProgressIndicator(color: toska),
        ]),
      ),
    );
  }
}
