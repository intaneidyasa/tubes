import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'main.dart';

class Riwayat extends StatefulWidget {
  const Riwayat({super.key});
  @override
  State<Riwayat> createState() => _RiwayatState();
}

class _RiwayatState extends State<Riwayat> {
  DateTime? tanggal;

  Future<void> pilihTanggal() async {
    final d = await showDatePicker(
        context: context,
        initialDate: tanggal ?? DateTime.now(),
        firstDate: DateTime(2025),
        lastDate: DateTime.now());
    if (d != null && mounted) setState(() => tanggal = d);
  }

  @override
  Widget build(BuildContext context) {
    final t = tanggal;
    return DefaultTabController(
      length: 2,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: kartu(ListTile(
            leading: const Icon(Icons.calendar_month_rounded, color: biru),
            title: Text(t == null ? 'Semua tanggal' : '${t.day}/${t.month}/${t.year}'),
            subtitle: const Text('Ketuk untuk pilih tanggal', style: TextStyle(fontSize: 11)),
            onTap: pilihTanggal,
            trailing: t == null
                ? const Icon(Icons.expand_more)
                : IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => tanggal = null)),
          )),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
              color: biru.withAlpha(25), borderRadius: BorderRadius.circular(30)),
          child: TabBar(
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator:
                BoxDecoration(gradient: gradasi, borderRadius: BorderRadius.circular(26)),
            labelColor: Colors.white,
            unselectedLabelColor: navy,
            tabs: const [Tab(text: 'Peringatan'), Tab(text: 'Rekaman CCTV')],
          ),
        ),
        Expanded(child: TabBarView(children: [peringatan(), Rekaman(tanggal)])),
      ]),
    );
  }

  Widget peringatan() {
    return StreamBuilder(
      stream: riwayat.orderBy('waktu', descending: true).snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Gagal memuat: ${snap.error}'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snap.data!.docs
            .where((d) =>
                tanggal == null || DateUtils.isSameDay(d['waktu'].toDate(), tanggal))
            .toList();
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
  const Rekaman(this.tanggal, {super.key});
  final DateTime? tanggal;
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
          if (widget.tanggal != null && !DateUtils.isSameDay(t, widget.tanggal)) continue;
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
                        if (!await konfirmasi(
                            context, 'Hapus rekaman ini beserta peringatannya?')) {
                          return;
                        }
                        // Hanya peringatan dalam 1 menit milik rekaman ini
                        final nama = f.uri.pathSegments.last;
                        final awal = DateTime.fromMillisecondsSinceEpoch(
                            int.parse(nama.split('.').first));
                        final akhir = awal.add(const Duration(seconds: 61));
                        for (final d in (await riwayat.get()).docs) {
                          final DateTime w = d['waktu'].toDate();
                          if ('${d.data()['video']}'.endsWith('/$nama') &&
                              !w.isBefore(awal) &&
                              w.isBefore(akhir)) {
                            await hapusKejadian(d).timeout(
                                const Duration(seconds: 2), onTimeout: () {});
                          }
                        }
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
