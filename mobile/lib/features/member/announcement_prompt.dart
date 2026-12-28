import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/settled_dialog.dart';
import '../../core/widgets/startup_destination.dart';

/// The acknowledgement is stored for the authenticated member, not the device.
class AnnouncementPrompt extends StatefulWidget {
  const AnnouncementPrompt({super.key});

  @override
  State<AnnouncementPrompt> createState() => _AnnouncementPromptState();
}

class _AnnouncementPromptState extends State<AnnouncementPrompt> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appVisible = StartupDestination.canInteractOf(context);
    final routeVisible = ModalRoute.isCurrentOf(context) == true;
    if (appVisible && routeVisible && !_checked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            _checked ||
            !StartupDestination.canInteractOf(context) ||
            ModalRoute.of(context)?.isCurrent != true) {
          return;
        }
        _checked = true;
        _showUnread();
      });
    }
  }

  bool _checked = false;

  Future<void> _showUnread() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final announcements = await client
          .from('announcements')
          .select('id,title,body')
          .eq('published', true)
          .order('published_at', ascending: false)
          .limit(20)
          .timeout(const Duration(seconds: 10));
      if (announcements.isEmpty ||
          !mounted ||
          client.auth.currentUser?.id != uid) {
        return;
      }
      final receipts = await client
          .from('announcement_reads')
          .select('announcement_id')
          .eq('member_id', uid)
          .inFilter('announcement_id',
              announcements.map((a) => a['id'] as String).toList())
          .timeout(const Duration(seconds: 10));
      final seen = receipts.map((row) => row['announcement_id']).toSet();
      // Show at most one announcement on entry; the full list remains below.
      final unread = announcements.where((a) => !seen.contains(a['id']));
      if (unread.isEmpty || !mounted || client.auth.currentUser?.id != uid) {
        return;
      }
      if (ModalRoute.of(context)?.isCurrent != true) {
        _checked = false;
        return;
      }
      final announcement = unread.first;
      final confirmed = await showSettledDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
                icon: Icon(Icons.campaign_outlined,
                    color: Theme.of(dialogContext).colorScheme.primary),
                title:
                    Text(announcement['title'] as String? ?? 'Salon duyurusu'),
                content: SingleChildScrollView(
                    child: Text(announcement['body'] as String? ?? '')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: const Text('Sonra')),
                  FilledButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      child: const Text('Tamam')),
                ],
              ));
      if (confirmed != true || client.auth.currentUser?.id != uid) return;
      // The database derives member_id and read_at, and the primary key protects against duplicate acknowledgements.
      try {
        await client
            .from('announcement_reads')
            .insert({'announcement_id': announcement['id']});
      } on PostgrestException catch (error) {
        if (error.code != '23505') rethrow;
      }
    } catch (_) {
      // A temporarily unavailable receipt service must never block the home screen.
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
