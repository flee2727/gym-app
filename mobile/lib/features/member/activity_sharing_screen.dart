import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The member controls whether each daily device reading is shared. No calorie
/// or body measurements are collected by this feature.
class ActivitySharingScreen extends StatefulWidget {
  const ActivitySharingScreen({super.key,required this.steps,required this.measuredAt});
  final int? steps;
  final DateTime? measuredAt;
  @override
  State<ActivitySharingScreen> createState()=>_ActivitySharingScreenState();
}

class _ActivitySharingScreenState extends State<ActivitySharingScreen> {
  final _db=Supabase.instance.client;
  late Future<({bool paused, bool enabled})> _enabled;
  bool _busy=false;
  String? get _uid=>_db.auth.currentUser?.id;
  @override void initState(){super.initState();_enabled=_load();}
  Future<({bool paused, bool enabled})> _load() async {
    final uid = _uid;
    if (uid == null) return (paused: true, enabled: false);
    final paused = await _db.rpc<bool>('optional_health_collection_paused');
    final row=await _db.from('activity_share_preferences').select('share_steps').eq('member_id',uid).maybeSingle().timeout(const Duration(seconds:10));
    return (paused: paused, enabled: row?['share_steps'] == true);
  }
  void _message(String text)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));
  Future<void> _setSharing(bool enabled)async {
    if(_busy||_uid==null)return;
    setState(()=>_busy=true);
    try{await _db.from('activity_share_preferences').upsert({'member_id':_uid,'share_steps':enabled});if(mounted){setState(()=>_enabled=_load());_message(enabled?'Paylaşım izni açıldı.':'Paylaşım kapatıldı. Personel artık kayıtları göremez.');}}
    catch(_){if(mounted)_message('Tercih kaydedilemedi.');}finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _publish()async {
    if(_busy||widget.steps==null||_uid==null)return;
    setState(()=>_busy=true);
    try{
      String salonDay(DateTime value)=>value.toUtc().add(const Duration(hours:3)).toIso8601String().substring(0,10);
      final day=salonDay(DateTime.now());
      if(widget.measuredAt==null||salonDay(widget.measuredAt!)!=day){if(mounted)_message('Önce sağlık ekranını yeniden yenile.');return;}
      await _db.from('shared_daily_activity').upsert({'member_id':_uid,'activity_date':day,'steps':widget.steps});
      if(mounted)_message('Bugünkü adım bilgisi paylaşıldı.');
    }catch(_){if(mounted)_message('Paylaşım tamamlanamadı. İznini ve bağlantını kontrol et.');}finally{if(mounted)setState(()=>_busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Aktivite paylaşımı')),body:FutureBuilder<({bool paused, bool enabled})>(future:_enabled,builder:(context,snapshot){
    if(snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
    if(snapshot.hasError)return Center(child:TextButton(onPressed:()=>setState(()=>_enabled=_load()),child:const Text('Tekrar dene')));
    final state = snapshot.data!;
    final enabled = state.enabled;
    final paused = state.paused;
    return ListView(padding:const EdgeInsets.all(18),children:[
      Text('Kimler görebilir?',style:Theme.of(context).textTheme.titleLarge),
      const Text('Yalnızca salon yöneticisi ve sana atanmış PT veya diyetisyen, paylaşmayı seçtiğin adım kayıtlarını görebilir. Paylaşım zorunlu değildir ve istediğin zaman kapatabilirsin.'),
      if (paused)
        const Text('Adım bilgilerini gönderme geçici olarak kapalı. Cihazındaki adımları görüntüleyebilirsin.'),
      const SizedBox(height:16),
      Card(child:SwitchListTile(value:enabled,onChanged:_busy||(paused&&!enabled)?null:_setSharing,title:const Text('Adım bilgisi paylaşımına izin ver'),subtitle:const Text('Varsayılan olarak kapalıdır.'))),
      const SizedBox(height:10),
      if(enabled&&!paused) FilledButton.icon(onPressed:_busy||widget.steps==null?null:_publish,icon:const Icon(Icons.share_outlined),label:const Text('Bugünkü adım kaydını paylaş')),
      if(enabled&&!paused&&widget.steps==null) const Text('Cihaz bilgisi henüz alınmadı. Sağlık ekranında bağlantıyı kontrol et.'),
    ]);
  }));
}
