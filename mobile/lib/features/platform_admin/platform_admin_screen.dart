import '../auth/phone_auth_screen.dart';
import 'package:flutter/material.dart';
import '../../core/widgets/settled_dialog.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';

class PlatformAdminScreen extends StatefulWidget {
  const PlatformAdminScreen({super.key});

  @override
  State<PlatformAdminScreen> createState() => _PlatformAdminScreenState();
}

class _PlatformAdminScreenState extends State<PlatformAdminScreen> {
  final _client = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _applications;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _applications = _loadApplications();
  }

  Future<List<Map<String, dynamic>>> _loadApplications() async {
    final rows = await _client.rpc('platform_admin_list_owner_applications');
    return List<Map<String, dynamic>>.from(rows as List);
  }

  void _refresh() => setState(() { _applications = _loadApplications(); });

  Future<void> _review(Map<String, dynamic> application, String decision) async {
    final note = TextEditingController();
    final isReject = decision == 'rejected';
    final confirmed = await showSettledDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isReject ? 'Başvuruyu reddet' : 'Başvuruyu onayla'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${application['applicant_name']} • ${application['gym_name']}'),
            const SizedBox(height: 12),
            TextField(
              controller: note,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: isReject ? 'Ret gerekçesi (zorunlu)' : 'İnceleme notu (isteğe bağlı)',
              ),
            ),
            if (!isReject) ...[
              const SizedBox(height: 8),
              const Text('Onay için başvuru sahibinin aynı e-posta ile hesap oluşturmuş ve e-postasını doğrulamış olması gerekir.'),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              if (isReject && note.text.trim().isEmpty) return;
              Navigator.pop(dialogContext, true);
            },
            child: Text(isReject ? 'Reddet' : 'Onayla'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      note.dispose();
      return;
    }

    setState(() => _busy = true);
    try {
      await _client.rpc('platform_admin_review_owner_application', params: {
        'application_id': application['id'],
        'decision': decision,
        'decision_note': note.text.trim().isEmpty ? null : note.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isReject ? 'Başvuru reddedildi.' : 'Başvuru onaylandı. Salon sahibi yetkisi verildi.')),
        );
        _refresh();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('İşlem tamamlanamadı: $error')),
        );
      }
    } finally {
      note.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('PLATFORM YÖNETİMİ', style: TextStyle(fontWeight: FontWeight.w900)),
      actions: [
          const PhoneLinkButton(),
        IconButton(onPressed: _busy ? null : _refresh, icon: const Icon(Icons.refresh), tooltip: 'Yenile'),
        IconButton(onPressed: () => _client.auth.signOut(), icon: const Icon(Icons.logout), tooltip: 'Çıkış'),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _applications,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Başvurular yüklenemedi. Platform yöneticisi yetkisini ve migration durumunu kontrol edin.'),
          ));
        }
        final rows = snapshot.data ?? [];
        final pending = rows.where((row) => row['status'] == 'pending').toList();
        return RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('H2H FITNESS • TEK SALON', style: TextStyle(color: AppTheme.lime, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
              const SizedBox(height: 8),
              Text('Salon sahibi başvuruları', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              Card(child: ListTile(
                leading: const Icon(Icons.pending_actions, color: AppTheme.lime),
                title: const Text('Bekleyen başvuru'),
                trailing: Text('${pending.length}', style: Theme.of(context).textTheme.headlineSmall),
              )),
              if (rows.isEmpty) const Card(child: ListTile(title: Text('Henüz başvuru bulunmuyor.'))),
              ...rows.map((row) {
                final isPending = row['status'] == 'pending';
                final created = DateTime.tryParse(row['created_at']?.toString() ?? '')?.toLocal();
                return Card(
                  margin: const EdgeInsets.only(top: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(child: Text(row['gym_name']?.toString() ?? 'Salon başvurusu', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                          Chip(label: Text(row['status']?.toString().toUpperCase() ?? 'BİLİNMİYOR')),
                        ]),
                        Text(row['applicant_name']?.toString() ?? 'İsimsiz başvuru'),
                        const SizedBox(height: 4),
                        Text(row['email']?.toString() ?? ''),
                        Text(row['gym_phone']?.toString() ?? ''),
                        Text(row['gym_address']?.toString() ?? ''),
                        if ((row['business_registration_number']?.toString() ?? '').isNotEmpty)
                          Text('İşletme kayıt no: ${row['business_registration_number']}'),
                        if (created != null) Text('Başvuru: ${created.toString()}'),
                        if ((row['review_note']?.toString() ?? '').isNotEmpty)
                          Text('İnceleme notu: ${row['review_note']}'),
                        if (isPending) ...[
                          const SizedBox(height: 12),
                          Row(children: [
                            Expanded(child: OutlinedButton(
                              onPressed: _busy ? null : () => _review(row, 'rejected'),
                              child: const Text('Reddet'),
                            )),
                            const SizedBox(width: 10),
                            Expanded(child: FilledButton(
                              onPressed: _busy ? null : () => _review(row, 'approved'),
                              child: const Text('Onayla'),
                            )),
                          ]),
                        ],
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    ),
  );
}
