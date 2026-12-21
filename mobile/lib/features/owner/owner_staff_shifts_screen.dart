import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/mix4_ui.dart';
import '../../core/widgets/settled_dialog.dart';

class OwnerStaffShiftsScreen extends StatefulWidget {
 const OwnerStaffShiftsScreen({super.key});
 @override State<OwnerStaffShiftsScreen> createState()=>_OwnerStaffShiftsScreenState();
}
class _OwnerStaffShiftsScreenState extends State<OwnerStaffShiftsScreen>{
 final db=Supabase.instance.client; late Future<List<Map<String,dynamic>>> _staff; late Future<List<Map<String,dynamic>>> _shifts; late Future<List<Map<String,dynamic>>> _leave;
 @override void initState(){super.initState();_load();}
 void _load(){_staff=db.from('profiles').select('id,full_name,role').inFilter('role',['pt','dietitian','reception']).order('full_name').then((r)=>List<Map<String,dynamic>>.from(r));_shifts=db.from('staff_shifts').select('id,staff_id,starts_at,ends_at,shift_note,profiles(full_name)').order('starts_at',ascending:false).limit(100).then((r)=>List<Map<String,dynamic>>.from(r));_leave=db.from('staff_leave_requests').select('id,staff_id,starts_on,ends_on,reason,status,profiles(full_name)').order('starts_on',ascending:false).then((r)=>List<Map<String,dynamic>>.from(r));}
 String _fmt(Object? v)=>DateTime.tryParse(v?.toString()??'')?.toLocal().toString().substring(0,16)??v?.toString()??'';
 Future<void> _addShift() async {final staff=await _staff;if(!mounted||staff.isEmpty)return;String? id=staff.first['id'] as String;DateTime start=DateTime.now().add(const Duration(days:1));start=DateTime(start.year,start.month,start.day,9);DateTime end=start.add(const Duration(hours:8));final note=TextEditingController();final ok=await showSettledDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(title:const Text('Vardiya ekle'),content:Column(mainAxisSize:MainAxisSize.min,children:[DropdownButtonFormField<String>(value:id,items:staff.map((s)=>DropdownMenuItem(value:s['id'] as String,child:Text('${s['full_name']} • ${s['role']}'))).toList(),onChanged:(v)=>refresh(()=>id=v)),ListTile(title:Text('Başlangıç: ${_fmt(start.toIso8601String())}'),onTap:()async{final d=await showDatePicker(context:ctx,firstDate:DateTime.now(),lastDate:DateTime.now().add(const Duration(days:365)),initialDate:start);if(d!=null){final t=await showTimePicker(context:ctx,initialTime:TimeOfDay.fromDateTime(start));if(t!=null)refresh(()=>start=DateTime(d.year,d.month,d.day,t.hour,t.minute));}}),ListTile(title:Text('Bitiş: ${_fmt(end.toIso8601String())}'),onTap:()async{final d=await showDatePicker(context:ctx,firstDate:start,lastDate:start.add(const Duration(days:2)),initialDate:end);if(d!=null){final t=await showTimePicker(context:ctx,initialTime:TimeOfDay.fromDateTime(end));if(t!=null)refresh(()=>end=DateTime(d.year,d.month,d.day,t.hour,t.minute));}}),TextField(controller:note,decoration:const InputDecoration(labelText:'Not'))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Kaydet'))])));if(ok==true&&id!=null&&end.isAfter(start)){await db.from('staff_shifts').insert({'staff_id':id,'starts_at':start.toUtc().toIso8601String(),'ends_at':end.toUtc().toIso8601String(),'shift_note':note.text.trim(),'created_by':db.auth.currentUser!.id});if(mounted)setState(_load);}note.dispose();}
 Future<void> _addLeave() async {
  final staff=await _staff;
  if(!mounted||staff.isEmpty)return;
  String? staffId=staff.first['id'] as String;
  DateTime from=DateTime.now(),to=DateTime.now();
  final reason=TextEditingController();
  final ok=await showSettledDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(
   title:const Text('Personel izin kaydı'),
   content:Column(mainAxisSize:MainAxisSize.min,children:[
    DropdownButtonFormField<String>(value:staffId,isExpanded:true,items:staff.map((s)=>DropdownMenuItem(value:s['id'] as String,child:Text('${s['full_name']} • ${s['role']}'))).toList(),onChanged:(v)=>refresh(()=>staffId=v)),
    ListTile(title:Text('Başlangıç: ${from.day}.${from.month}.${from.year}'),onTap:()async{final d=await showDatePicker(context:ctx,initialDate:from,firstDate:DateTime.now().subtract(const Duration(days:365)),lastDate:DateTime.now().add(const Duration(days:730)));if(d!=null)refresh(()=>from=d);}),
    ListTile(title:Text('Bitiş: ${to.day}.${to.month}.${to.year}'),onTap:()async{final d=await showDatePicker(context:ctx,initialDate:to.isBefore(from)?from:to,firstDate:from,lastDate:DateTime.now().add(const Duration(days:730)));if(d!=null)refresh(()=>to=d);}),
    TextField(controller:reason,decoration:const InputDecoration(labelText:'Açıklama (isteğe bağlı)')),
   ]),
   actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('İzin kaydet'))],
  )));
  if(ok==true&&staffId!=null&&!to.isBefore(from)){
   try{
    await db.from('staff_leave_requests').insert({'staff_id':staffId,'starts_on':'${from.year}-${from.month.toString().padLeft(2,'0')}-${from.day.toString().padLeft(2,'0')}','ends_on':'${to.year}-${to.month.toString().padLeft(2,'0')}-${to.day.toString().padLeft(2,'0')}','reason':reason.text.trim(),'status':'approved','reviewed_by':db.auth.currentUser!.id,'reviewed_at':DateTime.now().toUtc().toIso8601String()});
    if(mounted)setState(_load);
   }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('İzin kaydı eklenemedi.')));}
  }
  reason.dispose();
 }
 Future<void> _review(String id,String status)async{await db.from('staff_leave_requests').update({'status':status,'reviewed_by':db.auth.currentUser!.id,'reviewed_at':DateTime.now().toUtc().toIso8601String()}).eq('id',id);if(mounted)setState(_load);}
 @override
 Widget build(BuildContext context) {
   return Scaffold(
     appBar: mix4AppBar(
       title: 'Vardiya ve izinler',
       eyebrow: 'SALON SAHİBİ',
       icon: Icons.event_available_outlined,
       actions: [IconButton(onPressed: () => setState(_load), icon: const Icon(Icons.refresh_rounded))],
     ),
     floatingActionButton: FloatingActionButton.extended(
       onPressed: _addShift,
       icon: const Icon(Icons.add_rounded),
       label: const Text('Vardiya ekle'),
     ),
     body: ListView(
       padding: const EdgeInsets.fromLTRB(18, 12, 18, 90),
       children: [
         const Mix4PageHeader(
           eyebrow: 'PERSONEL PLANI',
           title: 'Vardiyalar',
           subtitle: 'Vardiya takvimini ve izin kararlarını yönet.',
         ),
         const SizedBox(height: 18),
         const Mix4SectionTitle(title: 'Vardiya takvimi ve geçmişi'),
         const SizedBox(height: 8),
         FutureBuilder<List<Map<String, dynamic>>>(
           future: _shifts,
           builder: (context, snapshot) {
             if (snapshot.connectionState != ConnectionState.done) {
               return const LinearProgressIndicator();
             }
             if (snapshot.hasError) {
               return const Mix4EmptyState(icon: Icons.cloud_off_rounded, title: 'Vardiyalar yüklenemedi', message: 'Bağlantını kontrol edip yeniden dene.');
             }
             final rows = snapshot.data ?? [];
             if (rows.isEmpty) {
               return const Mix4EmptyState(icon: Icons.schedule_rounded, title: 'Henüz vardiya yok', message: 'Sağ alttaki butondan ilk vardiyayı ekle.');
             }
             return Column(
               children: rows.map((row) {
                 final profile = row['profiles'] as Map?;
                 return ListTile(
                   leading: const Mix4IconBadge(icon: Icons.schedule_rounded),
                   title: Text(profile?['full_name']?.toString() ?? 'Personel'),
                   subtitle: Text(
                     '${_fmt(row['starts_at'])} – ${_fmt(row['ends_at'])}',
                   ),
                 );
               }).toList(),
             );
           },
         ),
         const SizedBox(height: 22),
         Row(
           mainAxisAlignment: MainAxisAlignment.spaceBetween,
           children: [
             const Expanded(child: Mix4SectionTitle(title: 'İzin kayıtları')),
             TextButton.icon(onPressed: _addLeave, icon: const Icon(Icons.add_rounded), label: const Text('İzin ekle')),
           ],
         ),
         FutureBuilder<List<Map<String, dynamic>>>(
           future: _leave,
           builder: (context, snapshot) {
             if (snapshot.connectionState != ConnectionState.done) {
               return const LinearProgressIndicator();
             }
             if (snapshot.hasError) {
               return const Mix4EmptyState(icon: Icons.cloud_off_rounded, title: 'İzin kayıtları yüklenemedi', message: 'Bağlantını kontrol edip yeniden dene.');
             }
             final rows = snapshot.data ?? [];
             if (rows.isEmpty) {
               return const Mix4EmptyState(icon: Icons.beach_access_outlined, title: 'İzin kaydı yok', message: 'Personel izin talepleri burada listelenecek.');
             }
             return Column(
               children: rows.map((row) {
                 final profile = row['profiles'] as Map?;
                 final status = row['status']?.toString() ?? '';
                 return ListTile(
                   title: Text(profile?['full_name']?.toString() ?? 'Personel'),
                   subtitle: Text(
                     '${row['starts_on']} – ${row['ends_on']} • ${row['reason'] ?? ''}',
                   ),
                   trailing: status == 'pending'
                       ? PopupMenuButton<String>(
                           onSelected: (value) =>
                               _review(row['id'] as String, value),
                           itemBuilder: (_) => const [
                             PopupMenuItem(
                               value: 'approved',
                               child: Text('Onayla'),
                             ),
                             PopupMenuItem(
                               value: 'rejected',
                               child: Text('Reddet'),
                             ),
                           ],
                         )
                       : Chip(
                           label: Text(
                             status == 'approved' ? 'Onaylandı' : 'Reddedildi',
                           ),
                         ),
                 );
               }).toList(),
             );
           },
         ),
       ],
     ),
   );
 }
}
