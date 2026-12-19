import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../member/appointment_slots.dart';

class PtAppointmentsScreen extends StatefulWidget {
  const PtAppointmentsScreen({super.key, this.ownerView = false});
  final bool ownerView;
  @override
  State<PtAppointmentsScreen> createState() => _PtAppointmentsScreenState();
}
class _PtAppointmentsScreenState extends State<PtAppointmentsScreen> {
  late Future<List<Map<String, dynamic>>> _appointments;
  bool _busy = false;
  @override
  void initState() { super.initState(); _load(); }
  void _load() {
    final client = Supabase.instance.client;
    final query = client.from('pt_appointments')
      .select('id,starts_at,ends_at,status,member_note,profiles!pt_appointments_member_id_fkey(full_name),trainer:profiles!pt_appointments_pt_id_fkey(full_name)');
    _appointments = (widget.ownerView ? query : query.eq('pt_id', client.auth.currentUser!.id))
      .order('starts_at', ascending: false)
      .then((rows) => List<Map<String, dynamic>>.from(rows));
  }
  String _date(String value) {
    final d = DateTime.tryParse(value)?.toUtc().add(const Duration(hours:3));
    if (d == null) return value;
    return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year} • ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
  Future<void> _setStatus(String id, String status) async {
    setState(() => _busy = true);
    try {
      final changed = await Supabase.instance.client.from('pt_appointments').update({'status': status}).eq('id', id).select('id');
      if (changed.isEmpty) throw StateError('Randevu güncellenmedi');
      if (mounted) setState(_load);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Randevu güncellenemedi.')));
    } finally { if (mounted) setState(() => _busy = false); }
  }
  Future<void> _planAppointment() async {
    if (_busy) return;
    setState(() => _busy = true);
    final db = Supabase.instance.client;
    try {
      final uid = db.auth.currentUser!.id;
      final results = await Future.wait([
        db.from('pt_assignments').select('member_id,starts_on,ends_on,profiles!pt_assignments_member_id_fkey(full_name)')
          .eq('staff_id', uid).eq('staff_role', 'pt').eq('active', true),
        db.from('staff_availability').select('weekday,starts_at,ends_at').eq('staff_id', uid).eq('active',true),
      ]);
      if (!mounted) return;
      final allSlots = publishedAppointmentSlots(List<Map<String,dynamic>>.from(results[1]), now: DateTime.now());
      final options = <String,List<DateTime>>{};
      final names = <String,String>{};
      for (final row in results[0]) {
        final id = row['member_id'].toString();
        final slots = allSlots.where((slot) {
          final day = slot.add(const Duration(hours:3)).toIso8601String().substring(0,10);
          return (row['starts_on'] == null || row['starts_on'].toString().compareTo(day)<=0) &&
            (row['ends_on'] == null || row['ends_on'].toString().compareTo(day)>=0);
        }).toList();
        if (slots.isEmpty) continue;
        options[id] = slots;
        names[id] = (row['profiles'] as Map?)?['full_name']?.toString() ?? 'Danışan';
      }
      if (options.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Uygun çalışma saati veya aktif danışan bulunamadı.')));
        return;
      }
      var member = options.keys.first;
      var slot = options[member]!.first;
      final choice = await showDialog<bool>(context: context, builder: (ctx) =>
        StatefulBuilder(builder: (ctx, update) => AlertDialog(
          title: const Text('Birebir ders planla'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(initialValue: member, isExpanded:true,
              decoration: const InputDecoration(labelText: 'Danışan'),
              items: names.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),
              onChanged: (v)=>update(() { if(v!=null){member=v;slot=options[v]!.first;} })),
            const SizedBox(height:12),
            DropdownButtonFormField<DateTime>(key:ValueKey(member),initialValue:slot,isExpanded:true,
              decoration:const InputDecoration(labelText:'Ders saati (Türkiye)'),
              items: options[member]!.map((s)=>DropdownMenuItem(value:s,child:Text(_date(s.toIso8601String())))).toList(),
              onChanged:(v)=>update((){if(v!=null)slot=v; })),
          ])),
          actions: [
            TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('İptal')),
            FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Planla')),
          ],
        )));
      if (choice != true || !mounted) return;
      await db.rpc('staff_plan_pt_appointment',params:{
        'target_member':member,'appointment_start':slot.toIso8601String(),
      });
      if(mounted){setState(_load);ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Ders planlandı.')));}
    } on PostgrestException catch(error) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(appointmentFailureMessage(error.code,error.message))));
    } catch (_) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Ders planlanamadı. Tekrar dene.')));
    } finally {if(mounted)setState(()=>_busy=false);}
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.ownerView ? 'Tüm PT randevuları' : 'Birebir PT randevuları'), actions: [
      if (!widget.ownerView) IconButton(tooltip:'Ders planla',onPressed:_busy?null:_planAppointment,icon:const Icon(Icons.add)),
      IconButton(onPressed: () => setState(_load), icon: const Icon(Icons.refresh)),
    ]),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _appointments,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Center(child: Text('Randevular yüklenemedi.'));
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) return Center(child: Column(mainAxisSize: MainAxisSize.min, children:[const Text('Henüz randevu talebi yok.'), if (!widget.ownerView) FilledButton.icon(onPressed:_busy?null:_planAppointment,icon:const Icon(Icons.add),label:const Text('Ders planla'))]));
        return ListView(padding: const EdgeInsets.all(16), children: rows.map((row) {
          final member = row['profiles'] as Map? ?? {};
          final status = row['status'] as String? ?? 'pending';
          return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(member['full_name'] as String? ?? 'Danışan', style: Theme.of(context).textTheme.titleMedium),
            if(widget.ownerView) Text('PT: ${(row['trainer'] as Map?)?['full_name'] ?? 'Personel'}'),
            Text('${_date(row['starts_at'] as String)} – ${_date(row['ends_at'] as String)}'),
            if ((row['member_note'] as String? ?? '').isNotEmpty) Text('Not: ${row['member_note']}'),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Chip(backgroundColor:const Color(0x22A6FF00),label: Text({'pending':'Onay bekliyor','confirmed':'Onaylandı','cancelled':'İptal edildi','completed':'Tamamlandı'}[status] ?? status)),
              if (status == 'pending') ...[
                TextButton(onPressed: _busy ? null : () => _setStatus(row['id'] as String, 'cancelled'), child: const Text('Reddet')),
                FilledButton(onPressed: _busy ? null : () => _setStatus(row['id'] as String, 'confirmed'), child: const Text('Onayla')),
              ],
              if (status == 'confirmed' && widget.ownerView) TextButton(onPressed: _busy ? null : () async {
                final ok = await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Ders iptal edilsin mi?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('İptal et'))]));
                if(ok==true && mounted) await _setStatus(row['id'] as String,'cancelled');
              },child:const Text('İptal et')),
              if (status == 'confirmed') FilledButton.tonal(onPressed: _busy ? null : () => _setStatus(row['id'] as String, 'completed'), child: const Text('Tamamlandı')),
            ]),
          ])));
        }).toList());
      },
    ),
  );
}
