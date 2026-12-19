import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium_widgets.dart';
import '../../core/widgets/settled_dialog.dart';
import 'workout_history_data.dart';
import 'offline_workout_queue.dart';

class MemberExerciseLogScreen extends StatefulWidget {
  const MemberExerciseLogScreen({super.key});

  @override
  State<MemberExerciseLogScreen> createState() => _MemberExerciseLogScreenState();
}

class _MemberExerciseLogScreenState extends State<MemberExerciseLogScreen> {
  final _client = Supabase.instance.client;
  final _search = TextEditingController();
  late Future<List<Map<String, dynamic>>> _exercises;
  late Future<List<Map<String, dynamic>>> _history;
  String _group = 'Tümü';
  bool _saving = false;
  OfflineWorkoutQueue? _queue;
  bool _cachedCatalogue=false;

  @override
  void initState() {
    super.initState();
    _exercises = _loadExercises();
    _history = _loadHistory();
    _initQueue();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _loadExercises() async {
    final prefs=kIsWeb?null:await SharedPreferences.getInstance();
    try {
      final rows = await _client.from('exercises')
        .select('id,name,muscle_group,instructions')
        .order('muscle_group')
        .order('name').timeout(const Duration(seconds:12));
      if(prefs!=null)await prefs.setString('exercise_catalogue_cache_v1',jsonEncode(rows));
      _cachedCatalogue=false;
      return List<Map<String, dynamic>>.from(rows);
    }catch(_){
      final cached=prefs?.getString('exercise_catalogue_cache_v1');
      if(cached==null)rethrow;
      _cachedCatalogue=true;
      return List<Map<String,dynamic>>.from(jsonDecode(cached) as List);
    }
  }

  Future<void> _initQueue()async {
    final uid=_client.auth.currentUser?.id;
    if(kIsWeb||uid==null)return;
    try{final queue=OfflineWorkoutQueue(prefs:await SharedPreferences.getInstance(),accountId:uid);final count=queue.records.length;if(!mounted||_client.auth.currentUser?.id!=uid)return;setState(()=>_queue=queue);if(queue.enabled&&count>0)await _syncQueue();}catch(_){}
  }
  Future<void> _send(List<Map<String,dynamic>> rows)async {await _client.from('workout_logs').upsert(rows,onConflict:'id',ignoreDuplicates:true).timeout(const Duration(seconds:15));}
  Future<void> _syncQueue()async {
    if(_saving||_queue==null)return;
    setState(()=>_saving=true);
    try{await _queue!.flush(currentAccount:()=>_client.auth.currentUser?.id,send:_send);if(mounted)setState(()=>_history=_loadHistory());}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Bekleyen kayıtlar henüz gönderilemedi.')));}
    finally{if(mounted)setState(()=>_saving=false);}
  }
  Future<void> _toggleOffline(bool value)async {
    if(_saving||_queue==null)return;
    setState(()=>_saving=true);
    try{
      if(!value&&_queue!.records.isNotEmpty){
        final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Bekleyen kayıtlar silinsin mi?'),content:const Text('Henüz sunucuya gönderilmeyen yerel kayıtlar bu cihazdan silinecek.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Sil ve kapat'))]));
        if(confirmed!=true||!mounted)return;
        await _queue!.discard();
      }
      await _queue!.setEnabled(value);if(mounted)setState((){});
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Çevrimdışı tercih kaydedilemedi.')));}
    finally{if(mounted)setState(()=>_saving=false);}
  }

  Future<List<Map<String, dynamic>>> _loadHistory() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return [];
    final rows = await _client.from('workout_logs')
        .select('id,exercise_id,workout_item_id,performed_at,set_number,reps,weight,exercises(name,muscle_group),workout_items(exercises(name,muscle_group))')
        .eq('member_id', uid)
        .order('performed_at', ascending: false)
        .limit(40);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _record(Map<String, dynamic> exercise) async {
    final sets = TextEditingController();
    final reps = TextEditingController();
    final load = TextEditingController(text: '0');
    final form = GlobalKey<FormState>();
    final accepted = await showSettledDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(exercise['name']?.toString() ?? 'Hareket kaydı'),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: sets,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Set sayısı'),
              validator: (v) {
                final n = int.tryParse(v ?? '');
                return n == null || n < 1 || n > 20 ? '1–20 arasında sayı gir' : null;
              },
            ),
            TextFormField(
              controller: reps,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Her sette tekrar'),
              validator: (v) {
                final n = int.tryParse(v ?? '');
                return n == null || n < 0 ? 'Geçerli tekrar sayısı gir' : null;
              },
            ),
            TextFormField(
              controller: load,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Ağırlık (kg, kullanmadıysan 0)'),
              validator: (v) {
                final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                return n == null || n < 0 ? 'Geçerli değer gir' : null;
              },
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () {
            if (form.currentState?.validate() == true) Navigator.pop(dialogContext, true);
          }, child: const Text('Kaydet')),
        ],
      ),
    );

    if (accepted == true && mounted) {
      setState(() => _saving = true);
      try {
        final uid = _client.auth.currentUser!.id;
        final count = int.parse(sets.text);
        final repCount = int.parse(reps.text);
        final weight = double.parse(load.text.replaceAll(',', '.'));
        final performedAt=DateTime.now().toUtc().toIso8601String();
        final records = List.generate(count, (index) => <String,dynamic>{
          'id':newWorkoutRecordId(),
          'member_id': uid,
          'exercise_id': exercise['id'],
          'workout_item_id': null,
          'set_number': index+1,
          'reps': repCount,
          'weight': weight,
          'performed_at':performedAt,
        });
        final queue=_queue;
        var synced=true;
        if(queue!=null&&queue.enabled&&queue.accountId==uid){
          await queue.append(records);
          try{await queue.flush(currentAccount:()=>_client.auth.currentUser?.id,send:_send);}catch(_){synced=false;if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Kayıt cihazında saklandı. Bağlantı geldiğinde eşitleyebilirsin.')));}
        }else{await _send(records);}
        if (mounted && synced) {
          setState(() => _history = _loadHistory());
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Antrenman kaydın eklendi.')));
        }
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kayıt yapılamadı. Bağlantını ve oturumunu kontrol et.')),
        );
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
    sets.dispose();
    reps.dispose();
    load.dispose();
  }

  String _date(Object? raw) {
    final value = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (value == null) return 'Tarih yok';
    return '${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')}.${value.year} • ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('HAREKET KÜTÜPHANESİ'),
      actions: [IconButton(onPressed: () => setState(() {
        _exercises = _loadExercises();
        _history = _loadHistory();
      }), icon: const Icon(Icons.refresh))],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _exercises,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Center(child: Text('Hareket listesi yüklenemedi.'));
        final all = snapshot.data ?? [];
        final groups = all.map((e) => e['muscle_group']?.toString() ?? '').where((e) => e.isNotEmpty).toSet().toList()..sort();
        groups.insert(0, 'Tümü');
        final query = _search.text.trim().toLowerCase();
        final filtered = all.where((e) {
          final matchesGroup = _group == 'Tümü' || e['muscle_group'] == _group;
          final matchesText = query.isEmpty || (e['name']?.toString().toLowerCase().contains(query) ?? false) || (e['muscle_group']?.toString().toLowerCase().contains(query) ?? false);
          return matchesGroup && matchesText;
        }).toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            const GymEditorialBanner(title: 'Antrenman kaydı', subtitle: 'Yaptığın hareketleri seç ve kaydet', catalogue: true),
            if(_cachedCatalogue)const Text('Çevrimdışı hareket kütüphanesi'),
            if(_queue!=null) Card(child:Column(children:[
              SwitchListTile(value:_queue!.enabled,onChanged:_saving?null:_toggleOffline,title:const Text('Çevrimdışı kayıt'),subtitle:const Text('Antrenman kayıtları cihazda yerel olarak bekleyebilir. Ortak cihazlarda kapalı tut.')),
              if(_queue!.records.isNotEmpty) ListTile(title:Text('${_queue!.records.length} bekleyen kayıt'),trailing:TextButton(onPressed:_saving?null:_syncQueue,child:const Text('Eşitle'))),
            ])),
            const SizedBox(height: 14),
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Hareket veya kas grubu ara'),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: groups.map((g) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(g), selected: _group == g, onSelected: (_) => setState(() => _group = g)),
                )).toList(),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Text('Hareketler', style: Theme.of(context).textTheme.titleLarge)),
              Text('${filtered.length} hareket', style: const TextStyle(color: AppTheme.muted)),
            ]),
            if (filtered.isEmpty) const Padding(padding: EdgeInsets.all(18), child: Text('Eşleşen hareket yok.')),
            ...filtered.map((exercise) => ExerciseCatalogueTile(
              name: exercise['name']?.toString() ?? 'Egzersiz',
              group: exercise['muscle_group']?.toString() ?? '',
              icon: exerciseCategoryIcon(exercise['muscle_group']?.toString() ?? ''),
              onOpen: () { if (!_saving) _record(exercise); },
              onAdd: _saving ? null : () => _record(exercise),
            )),
            const Divider(height: 32),
            Text('Son antrenman kayıtlarım', style: Theme.of(context).textTheme.titleLarge),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _history,
              builder: (context, history) {
                if (history.connectionState != ConnectionState.done) return const LinearProgressIndicator();
                if (history.hasError) return const ListTile(title: Text('Antrenman geçmişi yüklenemedi.'));
                final rows = history.data ?? [];
                if (rows.isEmpty) return const ListTile(title: Text('Henüz kayıt yok. Bir hareket seçerek başlayabilirsin.'));
                final grouped=groupWorkoutHistory(rows);
                return Column(children:[for(final day in grouped.entries)...[Padding(padding:const EdgeInsets.only(top:12),child:Text(day.key,style:Theme.of(context).textTheme.titleMedium)),for(final sets in day.value.values)ExpansionTile(title:Text(workoutExercise(sets.first)['name']?.toString()??'Egzersiz'),subtitle:Text(workoutSetSummary(sets)),children:[for(final row in sets)ListTile(dense:true,title:Text('${row['reps']} tekrar • ${row['weight']} kg'),subtitle:Text(_date(row['performed_at'])))])]]);
              },
            ),
          ],
        );
      },
    ),
  );
}
