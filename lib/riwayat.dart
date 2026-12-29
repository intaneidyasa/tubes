import 'package:flutter/material.dart';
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
        if (docs.isEmpty) return const Center(child: Text('Belum ada kejadian.'));
        return ListView(padding: const EdgeInsets.all(20), children: [
          for (final d in docs)
            Dismissible(
              key: ValueKey(d.id),
              onDismissed: (_) => d.reference.delete(),
              child: kejadian(d),
            ),
        ]);
      },
    );
  }
}

