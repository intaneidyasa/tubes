import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'main.dart';

class Riwayat extends StatelessWidget {
  const Riwayat({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: riwayat.orderBy('waktu', descending: true).snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Gagal memuat: ${snap.error}'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return const Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.verified_user, size: 72, color: toska),
              SizedBox(height: 8),
              Text('Belum ada kejadian.'),
            ]),
          );
        }
        return ListView(padding: const EdgeInsets.all(20), children: [
          judul('${docs.length} kejadian tercatat'),
          for (final d in docs) kejadian(d),
        ]);
      },
    );
  }
}

class PutarVideo extends StatefulWidget {
  const PutarVideo(this.path, {super.key});
  final String path;
  @override
  State<PutarVideo> createState() => _PutarVideoState();
}

class _PutarVideoState extends State<PutarVideo> {
  late final video = VideoPlayerController.file(File(widget.path));
  String? error;

  @override
  void initState() {
    super.initState();
    video.initialize().then((_) {
      if (!mounted) return;
      video.setLooping(true);
      video.play();
      setState(() {});
    }).catchError((e) {
      if (mounted) setState(() => error = 'Video tidak bisa dibuka di HP ini.');
    });
  }

  @override
  void dispose() {
    video.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
          title: const Text('Rekaman kejadian'),
          backgroundColor: navy,
          foregroundColor: Colors.white),
      body: Center(
        child: error != null
            ? Text(error!, style: const TextStyle(color: Colors.white))
            : video.value.isInitialized
                ? AspectRatio(aspectRatio: video.value.aspectRatio, child: VideoPlayer(video))
                : const CircularProgressIndicator(),
      ),
    );
  }
}
