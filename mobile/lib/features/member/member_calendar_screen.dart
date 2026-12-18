import 'package:flutter/material.dart';
import '../../core/widgets/settled_dialog.dart';
import '../../core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'staff_availability_screen.dart';

class MemberCalendarScreen extends StatefulWidget {
  const MemberCalendarScreen({super.key});
  @override
  State<MemberCalendarScreen> createState()=>_MemberCalendarScreenState();
}
class _MemberCalendarScreenState extends State<MemberCalendarScreen>{
  late Future<List<Map<String,dynamic>>> _classes;
  late Future<List<Map<String,dynamic>>> _bookings;
  late Future<List<Map<String,dynamic>>> _ptAppointments;
  int _section = 0;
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
    _ptAppointments = client.from('pt_appointments').select('id,starts_at,ends_at,status,member_note')
      .eq('member_id', client.auth.currentUser!.id).order('starts_at', ascending: false).limit(50)
      .then((rows) => List<Map<String,dynamic>>.from(rows));
    for (final future in [_classes, _bookings, _ptAppointments]) {
      future.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    }
  }
  String _date(dynamic value){
    final d=DateTime.tryParse(value?.toString()??'')?.toLocal();
    if(d==null)return 'Tarih belirtilmedi';
    return '${d.day.toString().padLeft(2,'0')}.${d.month.toString().padLeft(2,'0')}.${d.year} • ${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';
  }
  Future<void> _requestPtAppointment() async {
    if (_busy) return;
    setState(() => _busy = true);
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
      try {
      final ok = await showSettledDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
        title: const Text('Birebir PT randevusu iste'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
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
              if (d != null && ctx.mounted) {
                final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(starts));
                if (t != null && ctx.mounted) refresh(() => starts = DateTime(d.year, d.month, d.day, t.hour, t.minute));
              }
            },
          ),
          TextField(controller: note, maxLines: 2, decoration: const InputDecoration(labelText: 'Not (isteğe bağlı)')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Talep gönder')),
        ],
      )));
      if (ok == true && ptId != null) {
        if (!starts.isAfter(DateTime.now())) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gelecekte bir tarih ve saat seç.')));
          return;
        }
        await client.rpc('member_request_pt_appointment', params: {
          'target_pt': ptId,
          'appointment_start': starts.toUtc().toIso8601String(),
          'member_message': note.text.trim(),
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Randevu talebin PT eğitmenine gönderildi. Onaylandığında kesinleşecek.')));
          setState(() { _section = 2; _refresh(); });
        }
      }
      } finally { note.dispose(); }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PT randevusu talebi gönderilemedi.')));
    } finally { if (mounted) setState(() => _busy = false); }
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
  Widget _empty(IconData icon, String message) => Card(
    child: Padding(padding: const EdgeInsets.all(24), child: Column(children: [
      Icon(icon, color: AppTheme.muted, size: 32),
      const SizedBox(height: 12),
      Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted)),
    ])),
  );

  Widget _list(Future<List<Map<String,dynamic>>> future, String empty, Widget Function(Map<String,dynamic>) item) =>
    FutureBuilder<List<Map<String,dynamic>>>(future: future, builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done && !snapshot.hasData) return const LinearProgressIndicator();
      if (snapshot.hasError) return Card(child: ListTile(title: const Text('Kayıtlar yüklenemedi.'), trailing: IconButton(onPressed: () => setState(_refresh), icon: const Icon(Icons.refresh), tooltip: 'Tekrar dene')));
      final items = snapshot.data ?? [];
      if (items.isEmpty) return _empty(Icons.event_busy_outlined, empty);
      return Column(children: items.map(item).toList());
    });

  Widget _classCard(Map<String,dynamic> cls, {required bool booked, String? bookingId}) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const CircleAvatar(backgroundColor: AppTheme.panelRaised, child: Icon(Icons.groups_outlined)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(cls['title']?.toString() ?? 'Grup dersi', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 4),
          Text(_date(cls['starts_at']), style: const TextStyle(color: AppTheme.muted)),
        ])),
      ]),
      if (!booked && (cls['description']?.toString().trim() ?? '').isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 12), child: Text(cls['description'].toString())),
      const SizedBox(height: 12),
      if (booked)
        OutlinedButton.icon(onPressed: _busy || bookingId == null ? null : () => _cancel(bookingId), icon: const Icon(Icons.close), label: const Text('Rezervasyonu iptal et'))
      else
        SizedBox(width: double.infinity, child: FilledButton(onPressed: _busy ? null : () => _book(cls['id'] as String), child: const Text('Derse katıl'))),
    ])),
  );

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ders ve randevu'), actions: [
      IconButton(onPressed: _busy ? null : () => setState(_refresh), icon: const Icon(Icons.refresh), tooltip: 'Yenile'),
    ]),
    body: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: SizedBox(width: double.infinity, child: SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: 0, label: Text('Dersler'), icon: Icon(Icons.groups_outlined, size: 17)),
          ButtonSegment(value: 1, label: Text('PT'), icon: Icon(Icons.event_outlined, size: 17)),
          ButtonSegment(value: 2, label: Text('Kayıtlarım')),
        ],
        showSelectedIcon: false, selected: {_section}, onSelectionChanged: (v) => setState(() => _section = v.first),
      ))),
      if (_busy) const LinearProgressIndicator(),
      Expanded(child: RefreshIndicator(onRefresh: () async {
        setState(_refresh);
        try { await Future.wait([_classes, _bookings, _ptAppointments]); } catch (_) {}
      }, child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (_section == 0) ...[
            Text('Yaklaşan grup dersleri', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            _list(_classes, 'Şu anda planlanmış grup dersi yok.', (cls) => _classCard(cls, booked: false)),
          ],
          if (_section == 1) ...[
            Text('Birebir randevu', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Antrenöründen görüşme iste', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
              const SizedBox(height: 6),
              const Text('Antrenörünü ve uygun tarihi seç. Randevu, onaylandığında kesinleşir.', style: TextStyle(color: AppTheme.muted)),
              const SizedBox(height: 14),
              SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _busy ? null : _requestPtAppointment, icon: const Icon(Icons.add), label: const Text('Randevu iste'))),
              SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StaffAvailabilityScreen())), icon: const Icon(Icons.schedule), label: const Text('Çalışma saatleri'))),
            ]))),
          ],
          if (_section == 2) ...[
            Text('PT randevularım', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            _list(_ptAppointments, 'Henüz PT randevun yok.', (row) {
              final status = {'pending': 'Onay bekliyor', 'confirmed': 'Onaylandı', 'cancelled': 'İptal edildi', 'completed': 'Tamamlandı'}[row['status']] ?? 'Durum bilinmiyor';
              return Card(child: ListTile(
                leading: const Icon(Icons.calendar_today_outlined),
                title: Text(_date(row['starts_at'])),
                subtitle: Text(status),
              ));
            }),
            const SizedBox(height: 20),
            Text('Grup dersi rezervasyonlarım', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            _list(_bookings, 'Aktif grup dersi rezervasyonun yok.', (b) => _classCard(Map<String,dynamic>.from(b['group_classes'] as Map? ?? {}), booked: true, bookingId: b['id'] as String)),
          ],
        ],
      ))),
    ]),
  );
}
