import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'staff_availability_screen.dart';
import '../../core/widgets/settled_dialog.dart';

class MemberCalendarScreen extends StatefulWidget {
  const MemberCalendarScreen({super.key});
  @override
  State<MemberCalendarScreen> createState()=>_MemberCalendarScreenState();
}
class _MemberCalendarScreenState extends State<MemberCalendarScreen>{
  late Future<List<Map<String,dynamic>>> _classes;
  late Future<List<Map<String,dynamic>>> _bookings;
  bool _busy=false;
  @override void initState(){super.initState();_refresh();}
  void _refresh(){
    final client=Supabase.instance.client;
    final now=DateTime.now().toUtc().toIso8601String();
    _classes=client.from('group_classes').select('id,title,description,starts_at,ends_at,capacity')
      .eq('active',true).gte('starts_at',now).order('starts_at').limit(50)
      .then((rows)=>List<Map<String,dynamic>>.from(rows));
    _bookings=client.from('class_bookings').select('id,status,group_classes(id,title,starts_at,ends_at)')
      .eq('member_id',client.auth.currentUser!.id).eq('status','booked').order('booked_at',ascending:false)
      .then((rows)=>List<Map<String,dynamic>>.from(rows));
  }
  String _date(dynamic value){
    final d=DateTime.tryParse(value?.toString()??'')?.toLocal();
    if(d==null)return 'Tarih belirtilmedi';
    return '${d.day.toString().padLeft(2,'0')}.${d.month.toString().padLeft(2,'0')}.${d.year} • ${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';
  }
  Future<void> _requestPtAppointment() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    try {
      final assignments = await client.from('pt_assignments').select('staff_id')
        .eq('member_id', uid).eq('staff_role', 'pt').eq('active', true);
      final ids = assignments.map((r) => r['staff_id'] as String).toList();
      if (ids.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Henüz sana atanmış PT bulunmuyor.')));
        return;
      }
      final trainers = await client.from('profiles').select('id,full_name').inFilter('id', ids);
      if (!mounted) return;
      if (trainers.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Atanmış PT henüz çalışma saatlerini yayınlamadı. Önce Eğitmen çalışma saatleri ekranını kontrol et.')));
        return;
      }
      String? ptId = trainers.first['id'] as String;
      DateTime starts = DateTime.now().add(const Duration(days: 1));
      starts = DateTime(starts.year, starts.month, starts.day, 17);
      final note = TextEditingController();
      final ok = await showSettledDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
        title: const Text('Birebir PT randevusu iste'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: ptId, isExpanded: true,
            decoration: const InputDecoration(labelText: 'PT eğitmenin'),
            items: trainers.map((t) => DropdownMenuItem(value: t['id'] as String, child: Text(t['full_name'] as String? ?? 'PT'))).toList(),
            onChanged: (v) => refresh(() => ptId = v),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Tarih ve saat'),
            subtitle: Text(_date(starts.toIso8601String())),
            onTap: () async {
              final d = await showDatePicker(context: ctx, initialDate: starts, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 90)));
              if (d != null) {
                final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(starts));
                if (t != null) refresh(() => starts = DateTime(d.year, d.month, d.day, t.hour, t.minute));
              }
            },
          ),
          TextField(controller: note, maxLines: 2, decoration: const InputDecoration(labelText: 'Not (isteğe bağlı)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Talep gönder')),
        ],
      )));
      if (ok == true && ptId != null) {
        await client.rpc('member_request_pt_appointment', params: {
          'target_pt': ptId,
          'appointment_start': starts.toUtc().toIso8601String(),
          'member_message': note.text.trim(),
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Randevu talebin PT eğitmenine gönderildi. Onaylandığında kesinleşecek.')));
          setState(_refresh);
        }
      }
      note.dispose();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PT randevusu talebi gönderilemedi.')));
    }
  }
  Future<void> _book(String classId) async{
    setState(()=>_busy=true);
    try{
      await Supabase.instance.client.from('class_bookings').insert({'class_id':classId,'member_id':Supabase.instance.client.auth.currentUser!.id});
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Ders rezervasyonun oluşturuldu.')));
      if(mounted)setState(_refresh);
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Rezervasyon yapılamadı. Kontenjan dolmuş veya zaten kayıtlı olabilirsin.')));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _cancel(String bookingId) async{
    setState(()=>_busy=true);
    try{
      await Supabase.instance.client.from('class_bookings').update({'status':'cancelled'}).eq('id',bookingId);
      if(mounted)setState(_refresh);
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Rezervasyon iptal edilemedi.')));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      titleSpacing: 18,
      title: const _CalendarBrand(),
      actions: [
        IconButton(
          onPressed: () => setState(_refresh),
          icon: const Icon(Icons.refresh_rounded),
          tooltip: 'Yenile',
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: () async => setState(_refresh),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
        children: [
          const Text(
            'PLANIN',
            style: TextStyle(
              color: AppTheme.muted,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 7),
          Text('Takvim', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 4),
          const Text(
            'Derslerini ve PT randevularını yönet.',
            style: TextStyle(color: AppTheme.muted, fontSize: 12),
          ),
          const SizedBox(height: 16),
          const _WeekStrip(),
          const SizedBox(height: 20),
          const _SectionTitle(title: 'Rezervasyonlarım'),
          const SizedBox(height: 9),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _bookings,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator(minHeight: 2);
              }
              if (snapshot.hasError) {
                return const _EmptyCard(message: 'Rezervasyonlar yüklenemedi.');
              }
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) {
                return const _EmptyCard(message: 'Aktif rezervasyonun yok.');
              }
              return Column(
                children: rows.map((booking) {
                  final cls = booking['group_classes'] as Map? ?? {};
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _ClassRow(
                      title: cls['title'] as String? ?? 'Grup dersi',
                      subtitle: _date(cls['starts_at']),
                      leading: Icons.event_available_rounded,
                      trailing: IconButton(
                        onPressed: _busy ? null : () => _cancel(booking['id'] as String),
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'İptal et',
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 20),
          const _SectionTitle(title: 'Yaklaşan grup dersleri'),
          const SizedBox(height: 9),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _classes,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                );
              }
              if (snapshot.hasError) {
                return const _EmptyCard(message: 'Dersler yüklenemedi.');
              }
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) {
                return const _EmptyCard(message: 'Şu anda planlanmış grup dersi yok.');
              }
              return Column(
                children: rows.map((cls) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: _ClassCard(
                      title: cls['title'] as String? ?? 'Grup dersi',
                      date: _date(cls['starts_at']),
                      description: cls['description'] as String? ?? 'Açıklama yok',
                      busy: _busy,
                      onJoin: () => _book(cls['id'] as String),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 20),
          const _SectionTitle(title: 'Birebir PT'),
          const SizedBox(height: 9),
          _ActionTile(
            icon: Icons.schedule_rounded,
            title: 'Eğitmen çalışma saatleri',
            subtitle: 'Aktif eğitmenleri ve yayınladıkları saatleri gör.',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const StaffAvailabilityScreen()),
            ),
          ),
          const SizedBox(height: 8),
          _ActionTile(
            icon: Icons.fitness_center_rounded,
            title: 'PT eğitmeninden randevu iste',
            subtitle: 'Sana atanmış PT eğitmeninden birebir seans talep et.',
            onTap: _busy ? null : _requestPtAppointment,
          ),
        ],
      ),
    ),
  );
}

class _CalendarBrand extends StatelessWidget {
  const _CalendarBrand();

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppTheme.lime.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.lime.withValues(alpha: 0.25)),
            ),
            child: const Icon(Icons.calendar_month_outlined, color: AppTheme.lime, size: 17),
          ),
          const SizedBox(width: 10),
          const Text(
            'TAKVİM',
            style: TextStyle(
              fontFamily: AppTheme.displayFont,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      );
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip();

  @override
  Widget build(BuildContext context) {
    const dayNames = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
    final today = DateTime.now();
    final monday = today.subtract(Duration(days: today.weekday - 1));
    return Row(
      children: List.generate(7, (index) {
        final day = monday.add(Duration(days: index));
        final selected = day.year == today.year && day.month == today.month && day.day == today.day;
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: index == 6 ? 0 : 5),
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              color: selected ? AppTheme.lime : AppTheme.panel,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? AppTheme.lime : AppTheme.line),
            ),
            child: Column(
              children: [
                Text(
                  dayNames[index],
                  style: TextStyle(
                    color: selected ? AppTheme.onAccent.withValues(alpha: 0.88) : AppTheme.muted,
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${day.day}',
                  style: TextStyle(
                    fontFamily: AppTheme.displayFont,
                    color: selected ? AppTheme.onAccent : AppTheme.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({
    required this.title,
    required this.date,
    required this.description,
    required this.busy,
    required this.onJoin,
  });

  final String title;
  final String date;
  final String description;
  final bool busy;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppTheme.panel,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontFamily: AppTheme.displayFont,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppTheme.lime.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'AÇIK',
                    style: TextStyle(
                      color: AppTheme.lime,
                      fontSize: 7.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              date,
              style: const TextStyle(color: AppTheme.lime, fontSize: 10, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 5),
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppTheme.muted, fontSize: 10.5, height: 1.45),
            ),
            const SizedBox(height: 11),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: busy ? null : onJoin,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(94, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                child: const Text('Katıl'),
              ),
            ),
          ],
        ),
      );
}

class _ClassRow extends StatelessWidget {
  const _ClassRow({
    required this.title,
    required this.subtitle,
    required this.leading,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final IconData leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: AppTheme.panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.line),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppTheme.lime.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(leading, color: AppTheme.lime, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(color: AppTheme.muted, fontSize: 9.5)),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.icon, required this.title, required this.subtitle, this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppTheme.panel,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.line),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppTheme.lime.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: AppTheme.lime, size: 19),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: const TextStyle(color: AppTheme.muted, fontSize: 9.5, height: 1.4)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppTheme.muted, size: 20),
              ],
            ),
          ),
        ),
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Text(
        title,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 17),
      );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppTheme.panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.line),
        ),
        child: Text(message, style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
      );
}
