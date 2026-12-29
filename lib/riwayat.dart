import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';
import 'main.dart';

Future<Directory> folderRekaman() async {
  final root = await getApplicationDocumentsDirectory();
  final folder = Directory('${root.path}/rekaman');
  if (!await folder.exists()) {
    await folder.create(recursive: true);
  }
  return folder;
}

Future<bool> konfirmasi(BuildContext context, String pesan) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Konfirmasi'),
          content: Text(pesan),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Hapus'),
            ),
          ],
        ),
      ) ??
      false;
}

class Riwayat extends StatelessWidget {
  const Riwayat({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(children: [
        const TabBar(tabs: [Tab(text: 'Peringatan'), Tab(text: 'Rekaman CCTV')]),
        Expanded(child: TabBarView(children: [peringatan(), const Rekaman()])),
      ]),
    );
  }

  Widget peringatan() {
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

class Rekaman extends StatefulWidget {
  const Rekaman({super.key});
  @override
  State<Rekaman> createState() => _RekamanState();
}

class _RekamanState extends State<Rekaman> {
  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: folderRekaman().then((d) =>
          d.listSync().whereType<File>().toList()..sort((a, b) => b.path.compareTo(a.path))),
      builder: (context, snap) {
        final hari = <String, List<(File, DateTime)>>{};
        for (final f in snap.data ?? <File>[]) {
          final ms = int.tryParse(f.uri.pathSegments.last.split('.').first);
          if (ms == null) continue;
          final t = DateTime.fromMillisecondsSinceEpoch(ms);
          hari.putIfAbsent('${t.day}/${t.month}/${t.year}', () => []).add((f, t));
        }
        if (hari.isEmpty) return const Center(child: Text('Belum ada rekaman.'));
        return ListView(padding: const EdgeInsets.all(20), children: [
          for (final h in hari.entries)
            kartu(ExpansionTile(
              shape: const Border(),
              leading: const Icon(Icons.calendar_month, color: biru),
              title: Text(h.key),
              subtitle: Text('${h.value.length} potongan rekaman'),
              children: [
                for (final (f, t) in h.value)
                  ListTile(
                    leading: const Icon(Icons.play_circle_fill, color: biru),
                    title: Text(TimeOfDay.fromDateTime(t).format(context)),
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => PutarVideo(f.path, 0))),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () async {
                        if (!await konfirmasi(context, 'Hapus rekaman ini?')) return;
                        await f.delete();
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
              ],
            )),
        ]);
      },
    );
  }
}

class PutarVideo extends StatefulWidget {
  const PutarVideo(this.path, this.detik, {super.key});
  final String path;
  final int detik;
  @override
  State<PutarVideo> createState() => _PutarVideoState();
}

class _PutarVideoState extends State<PutarVideo> {
  late final video = VideoPlayerController.file(File(widget.path));
  String? error;

  @override
  void initState() {
    super.initState();
    video.initialize().then((_) async {
      // Mulai 10 detik sebelum peringatan
      await video.seekTo(Duration(seconds: widget.detik > 10 ? widget.detik - 10 : 0));
      if (!mounted) return;
      video.setLooping(true);
      video.play();
      setState(() {});
    }).catchError((e) {
      if (mounted) setState(() => error = 'Rekaman belum selesai (tunggu 1 menit) atau sudah dihapus.');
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
                ? AspectRatio(
                    aspectRatio: video.value.aspectRatio,
                    child: Stack(alignment: Alignment.bottomCenter, children: [
                      VideoPlayer(video),
                      VideoProgressIndicator(video, allowScrubbing: true),
                    ]))
                : const CircularProgressIndicator(),
      ),
    );
  }
}
