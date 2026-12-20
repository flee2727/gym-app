import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OwnerAuditHistoryScreen extends StatefulWidget {
  const OwnerAuditHistoryScreen({super.key});
  @override
  State<OwnerAuditHistoryScreen> createState() => _OwnerAuditHistoryScreenState();
}

class _OwnerAuditHistoryScreenState extends State<OwnerAuditHistoryScreen> {
  final _db = Supabase.instance.client;
  late Future<List<Map<String,dynamic>>> _records;
  String _filter = 'Tümü';

  @override
  void initState() { super.initState(); _records = _load(); }

  Future<List<Map<String,dynamic>>> _load() async {
    final rows = await _db.from('audit_log').select('id,actor_id,action,resource_type,created_at').order('created_at',ascending:false).limit(200).timeout(const Duration(seconds:15));
    final ids = rows.map((r)=>r['actor_id']).whereType<String>().toSet().toList();
    final profiles = ids.isEmpty ? <Map<String,dynamic>>[] : await _db.from('profiles').select('id,full_name').inFilter('id',ids).timeout(const Duration(seconds:15));
    final names = {for(final p in profiles) p['id']:p['full_name']};
    return rows.map((r)=>{...r, 'actor_name': names[r['actor_id']]}).toList();
  }

  String _category(Object? resource) => switch (resource) {
    'membership' || 'freeze_request' || 'membership_package' => 'Üyelik',
    'profile' || 'staff_applications' || 'staff_shifts' => 'Personel',
    'announcements' => 'Duyuru',
    _ => 'Diğer',
  };
  String _action(Object? action) => switch (action) {
    'insert' || 'create' => 'Oluşturuldu',
    'update' => 'Güncellendi',
    'delete' => 'Silindi',
    'staff_role_granted' || 'review_approved' || 'approve' => 'Onaylandı',
    'staff_role_revoked' => 'Yetki kaldırıldı',
    'review_rejected' || 'reject' => 'Reddedildi',
    'terminate' || 'cancel' => 'Sonlandırıldı',
    _ => 'İşlem kaydedildi',
  };
  String _date(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    return date == null ? 'Tarih yok' : '${date.day}.${date.month}.${date.year} • ${date.hour.toString().padLeft(2,'0')}:${date.minute.toString().padLeft(2,'0')}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('İşlem geçmişi'), actions: [IconButton(tooltip:'Yenile',onPressed:()=>setState(()=>_records=_load()),icon:const Icon(Icons.refresh))]),
    body: FutureBuilder<List<Map<String,dynamic>>>(future:_records,builder:(context,snapshot){
      if(snapshot.connectionState!=ConnectionState.done) return const Center(child:CircularProgressIndicator());
      if(snapshot.hasError) return Center(child:TextButton(onPressed:()=>setState(()=>_records=_load()),child:const Text('Kayıtları yeniden yükle')));
      final rows=(snapshot.data??[]).where((r)=>_filter=='Tümü'||_category(r['resource_type'])==_filter).toList();
      return ListView(padding:const EdgeInsets.all(16),children:[
        Text('Son yönetim işlemleri',style:Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height:8),
        const Text('Son 200 kayıt. Bu kayıtlar değiştirilemez.'),
        Wrap(spacing:8,children:[for(final category in ['Tümü','Üyelik','Personel','Duyuru','Diğer']) ChoiceChip(label:Text(category),selected:_filter==category,onSelected:(_)=>setState(()=>_filter=category))]),
        const SizedBox(height:12),
        if(rows.isEmpty) const Card(child:ListTile(title:Text('Bu kategoride kayıt bulunmuyor.'))),
        for(final row in rows) Card(child:ListTile(leading:const Icon(Icons.history),title:Text('${_category(row['resource_type'])} • ${_action(row['action'])}'),subtitle:Text('${row['actor_name']??'Sistem / eski hesap'}\n${_date(row['created_at'])}'))),
      ]);
    }),
  );
}
