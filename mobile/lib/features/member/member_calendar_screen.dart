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
  bool _busy=false;
  @override void initState(){super.initState();_refresh();}
  void _refresh(){
    final client=Supabase.instance.client;
    final now=DateTime.now().toIso8601String();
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
  @override Widget build(BuildContext context)=>Scaffold(
    appBar: AppBar(title: const Row(children: [Icon(Icons.bolt, color: AppTheme.lime), SizedBox(width: 8), Text('TAKVİM & DERSLER', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .6))]), actions: [IconButton(onPressed: () => setState(_refresh), icon: const Icon(Icons.refresh))]),
    body:RefreshIndicator(onRefresh:()async=>setState(_refresh),child:ListView(padding:const EdgeInsets.fromLTRB(18,16,18,28),children:[
      Text('RANDEVU VE ETKİNLİKLER',style:const TextStyle(color:AppTheme.lime,fontWeight:FontWeight.w800,letterSpacing:1.5,fontSize:11)),
      const SizedBox(height:8),
      Text('Eğitmenler',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
      Card(child:ListTile(leading:const Icon(Icons.schedule),title:const Text('Eğitmen çalışma saatleri'),subtitle:const Text('Aktif eğitmenleri ve yayınladıkları saatleri gör.'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const StaffAvailabilityScreen())))),
      const SizedBox(height:12),
      Text('Birebir PT randevusu',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
      Card(child: ListTile(
        leading: const Icon(Icons.fitness_center),
        title: const Text('PT eğitmeninden randevu iste'),
        subtitle: const Text('Sana atanmış PT eğitmeninden birebir seans talep et.'),
        trailing: const Icon(Icons.chevron_right),
        onTap: _busy ? null : _requestPtAppointment,
      )),
      const Divider(height:32),
      Text('Rezervasyonlarım',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
      FutureBuilder<List<Map<String,dynamic>>>(future:_bookings,builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
        if(s.hasError)return const ListTile(title:Text('Rezervasyonlar yüklenemedi.'));
        final rows=s.data??[];if(rows.isEmpty)return const Card(child:ListTile(title:Text('Aktif rezervasyonun yok.')));
        return Column(children:rows.map((b){final cls=b['group_classes'] as Map? ?? {};return Card(child:ListTile(
          leading:const Icon(Icons.event_available),title:Text(cls['title'] as String? ?? 'Grup dersi'),
          subtitle:Text(_date(cls['starts_at'])),trailing:IconButton(onPressed:_busy?null:()=>_cancel(b['id'] as String),icon:const Icon(Icons.cancel_outlined),tooltip:'İptal et'),
        ));}).toList());
      }),
      const Divider(height:32),
      Text('Yaklaşan grup dersleri',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
      FutureBuilder<List<Map<String,dynamic>>>(future:_classes,builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
        if(s.hasError)return const ListTile(title:Text('Dersler yüklenemedi.'));
        final rows=s.data??[];if(rows.isEmpty)return const Card(child:ListTile(title:Text('Şu anda planlanmış grup dersi yok.')));
        return Column(children:rows.map((cls)=>Card(child:ListTile(
          leading:const CircleAvatar(backgroundColor:Color(0x2222FF00),child:Icon(Icons.groups,color:AppTheme.lime)),title:Text(cls['title'] as String),
          subtitle:Text('${_date(cls['starts_at'])}\n${cls['description']??'Açıklama yok'}'),
          isThreeLine:true,trailing:FilledButton(onPressed:_busy?null:()=>_book(cls['id'] as String),child:const Text('Katıl')),
        ))).toList());
      }),
    ])),
  );
}
