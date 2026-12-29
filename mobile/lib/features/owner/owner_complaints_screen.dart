import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OwnerComplaintsScreen extends StatefulWidget {
  const OwnerComplaintsScreen({super.key});

  @override
  State<OwnerComplaintsScreen> createState() => _OwnerComplaintsScreenState();
}

class _OwnerComplaintsScreenState extends State<OwnerComplaintsScreen> {
  final _db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _reports;
  bool _busy = false;

  Future<List<Map<String, dynamic>>> _load() async {
    final data = await _db
        .from('complaints')
        .select('id,subject,message,status,created_at')
        .eq('subject', 'PT sohbeti bildirimi')
        .inFilter('status', ['open', 'in_progress'])
        .order('created_at')
        .limit(100);
    return List<Map<String, dynamic>>.from(data);
  }

  @override
  void initState() {
    super.initState();
    _reports = _load();
  }

  Future<void> _mark(String id, String oldStatus, String newStatus) async {
    setState(() => _busy = true);
    try {
      final updated = await _db
          .from('complaints')
          .update({'status': newStatus})
          .eq('id', id)
          .eq('subject', 'PT sohbeti bildirimi')
          .eq('status', oldStatus)
          .select('id')
          .maybeSingle();
      if (updated == null) throw StateError('Not updated');
      if (mounted) setState(() => _reports = _load());
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bildirim güncellenemedi.')),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('İçerik bildirimleri'), actions: [
          IconButton(
              onPressed:
                  _busy ? null : () => setState(() => _reports = _load()),
              icon: const Icon(Icons.refresh)),
        ]),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _reports,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError)
              return const Center(child: Text('Bildirimler yüklenemedi.'));
            final rows = snapshot.data ?? [];
            if (rows.isEmpty)
              return const Center(
                  child: Text('Bekleyen içerik bildirimi yok.'));
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: rows.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final row = rows[index];
                final status = row['status'] as String;
                return Card(
                    child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(row['subject']?.toString() ?? 'Bildirim',
                                style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 8),
                            Text(row['message']?.toString() ?? ''),
                            const SizedBox(height: 8),
                            Text(status == 'open' ? 'Yeni' : 'İnceleniyor'),
                            Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _mark(
                                          row['id'] as String,
                                          status,
                                          status == 'open'
                                              ? 'in_progress'
                                              : 'resolved'),
                                  child: Text(status == 'open'
                                      ? 'İncelemeye al'
                                      : 'İncelemeyi tamamla'),
                                )),
                          ],
                        )));
              },
            );
          },
        ),
      );
}
