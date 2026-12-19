import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'program_period.dart';
import '../staff/weekly_service_plan_screen.dart' show weekDayLabels;
import '../../core/widgets/settled_dialog.dart';

class MemberNutritionScreen extends StatefulWidget {
  const MemberNutritionScreen({super.key});
  @override
  State<MemberNutritionScreen> createState()=>_MemberNutritionScreenState();
}
class _MemberNutritionScreenState extends State<MemberNutritionScreen>{
  late Future<bool> _hasActivePt;
  late Future<List<Map<String,dynamic>>> _meals;
  late Future<List<Map<String,dynamic>>> _water;
  late Future<List<Map<String,dynamic>>> _plans;
  final _description=TextEditingController();
  String _type='breakfast';
  bool _busy=false;
  bool _showPlanArchive=false;
  DateTime _day=DateUtils.dateOnly(DateTime.now());
  bool get _today=>DateUtils.isSameDay(_day,DateTime.now());
  @override void initState(){super.initState();_refresh();}
  @override void dispose(){_description.dispose();super.dispose();}
  void _refresh(){_hasActivePt=_loadActivePtAssignment();_meals=_hasActivePt.then((allowed)=>allowed?_loadMeals():<Map<String,dynamic>>[],onError:(_)=> <Map<String,dynamic>>[]);_water=_hasActivePt.then((allowed)=>allowed?_loadWater():<Map<String,dynamic>>[],onError:(_)=> <Map<String,dynamic>>[]);_plans=_hasActivePt.then((allowed)=>allowed?_loadPlans():<Map<String,dynamic>>[],onError:(_)=> <Map<String,dynamic>>[]);}
  Future<bool> _loadActivePtAssignment() async {
    final client=Supabase.instance.client;
    final user=client.auth.currentUser;
    if(user==null)return false;
    return await client.rpc('member_has_active_pt') == true;
  }
  Future<List<Map<String,dynamic>>> _loadPlans() async {
    final uid=Supabase.instance.client.auth.currentUser!.id;
    final rows=await Supabase.instance.client.from('nutrition_plans').select('id,name,notes,active,version_number,starts_on,ends_on,nutrition_plan_items(id,meal_type,title,description,sort_order,weekday)').eq('member_id',uid).order('active',ascending:false).order('starts_on',ascending:false).limit(30);
    return List<Map<String,dynamic>>.from(rows);
  }
  Future<List<Map<String,dynamic>>> _loadMeals() async {
    final uid=Supabase.instance.client.auth.currentUser!.id;
    final start=_day.toUtc().toIso8601String(),end=DateTime(_day.year,_day.month,_day.day+1).toUtc().toIso8601String();
    final rows=await Supabase.instance.client.from('meals').select('id,meal_type,description,eaten_at').eq('member_id',uid).gte('eaten_at',start).lt('eaten_at',end).order('eaten_at',ascending:false).limit(100);
    return List<Map<String,dynamic>>.from(rows);
  }
  Future<List<Map<String,dynamic>>> _loadWater() async {
    final uid=Supabase.instance.client.auth.currentUser!.id;
    final start=_day.toUtc().toIso8601String();
    final end=DateTime(_day.year,_day.month,_day.day+1).toUtc().toIso8601String();
    final rows=await Supabase.instance.client.from('water_logs').select('id,amount_ml,logged_at').eq('member_id',uid).gte('logged_at',start).lt('logged_at',end).order('logged_at',ascending:false).limit(1000);
    return List<Map<String,dynamic>>.from(rows);
  }
  Future<void> _chooseDay()async{final picked=await showDatePicker(context:context,initialDate:_day,firstDate:DateTime(2020),lastDate:DateTime.now());if(mounted&&picked!=null)setState((){_day=picked;_refresh();});}
  Future<void> _remove(String table,Map<String,dynamic> row)async{
    if(_busy)return;
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Kayıt silinsin mi?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Sil'))]));
    if(!mounted||confirmed!=true)return;
    setState(()=>_busy=true);
    try{final client=Supabase.instance.client;final changed=await client.from(table).delete().eq('id',row['id']).eq('member_id',client.auth.currentUser!.id).select('id').maybeSingle();if(changed==null)throw StateError('Record not removed');if(mounted)setState(_refresh);}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Kayıt silinemedi.')));}finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _editMeal(Map<String,dynamic> row)async{
    if(_busy)return;
    final text=TextEditingController(text:row['description'] as String? ?? '');
    final accepted=await showSettledDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Öğünü düzenle'),content:TextField(controller:text,maxLines:4,maxLength:2000,decoration:const InputDecoration(labelText:'Öğün açıklaması')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Kaydet'))]));
    final value=text.text.trim();text.dispose();
    if(!mounted||accepted!=true||value.isEmpty)return;
    setState(()=>_busy=true);
    try{final client=Supabase.instance.client;final changed=await client.from('meals').update({'description':value}).eq('id',row['id']).eq('member_id',client.auth.currentUser!.id).select('id').maybeSingle();if(changed==null)throw StateError('Record not updated');if(mounted)setState(_refresh);}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Öğün düzenlenemedi.')));}finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _addMeal() async {
    if(_busy || !_today || _description.text.trim().isEmpty)return;
    setState(()=>_busy=true);
    try{
      final client=Supabase.instance.client; final uid=client.auth.currentUser!.id;
      await client.from('meals').insert({'member_id':uid,'meal_type':_type,'description':_description.text.trim()});
      if(!mounted)return;
      _description.clear();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Öğün kaydedildi.')));
      setState(_refresh);
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Öğün kaydedilemedi.')));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _addWater(int ml) async{
    if(_busy||!_today)return;
    setState(()=>_busy=true);
    try{await Supabase.instance.client.from('water_logs').insert({'member_id':Supabase.instance.client.auth.currentUser!.id,'amount_ml':ml});if(mounted){setState(_refresh);ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Su kaydı eklendi.')));}}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Su kaydı eklenemedi.')));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  String _label(String value)=>const {'breakfast':'Kahvaltı','lunch':'Öğle','dinner':'Akşam','snack':'Ara öğün'}[value]??value;
  @override Widget build(BuildContext context)=>Scaffold(
    appBar: AppBar(title: const Row(children: [Icon(Icons.bolt, color: AppTheme.lime), SizedBox(width: 8), Text('BESLENMEM', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .6))]), actions: [IconButton(onPressed: () => setState(_refresh), icon: const Icon(Icons.refresh))]),
    body:FutureBuilder<bool>(future:_hasActivePt,builder:(context,assignment){
      if(assignment.connectionState!=ConnectionState.done){
        return const Center(child:CircularProgressIndicator());
      }
      if(assignment.hasError){
        return Center(child:Padding(padding:const EdgeInsets.all(24),child:Text(
          'PT ataması kontrol edilemedi. İnternet bağlantını kontrol edip yeniden dene.',
          textAlign:TextAlign.center,style:TextStyle(color:Theme.of(context).colorScheme.error),
        )));
      }
      if(assignment.data!=true){
        return Center(child:Padding(padding:const EdgeInsets.all(24),child:Container(
          padding:const EdgeInsets.all(24),
          decoration:BoxDecoration(color:AppTheme.panel,borderRadius:BorderRadius.circular(24),border:Border.all(color:const Color(0xFF263650))),
          child:Column(mainAxisSize:MainAxisSize.min,children:[
            const Icon(Icons.lock_outline,color:AppTheme.lime,size:42),
            const SizedBox(height:14),
            Text('Beslenme alanı PT üyelerine özel',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800),textAlign:TextAlign.center),
            const SizedBox(height:8),
            const Text('Bu alan, aktif PT ataman olduğunda açılır. PT ataman etkinleştirildiğinde sana özel beslenme planı, öğün ve su takibi burada kullanılabilir.',textAlign:TextAlign.center,style:TextStyle(color:AppTheme.muted)),
            const SizedBox(height:16),
            OutlinedButton.icon(onPressed:()=>setState(_refresh),icon:const Icon(Icons.refresh),label:const Text('Tekrar kontrol et')),
          ]),
        )));
      }
      return ListView(padding:const EdgeInsets.all(16),children:[
      Row(children:[Expanded(child:Text(_today?'Bugün':'${_day.day}.${_day.month}.${_day.year}',style:Theme.of(context).textTheme.headlineSmall)),OutlinedButton.icon(onPressed:_busy?null:_chooseDay,icon:const Icon(Icons.calendar_today),label:const Text('Tarih seç'))]),
      const SizedBox(height:12),
      Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF263B50),Color(0xFF142236)]),borderRadius:BorderRadius.circular(23),border:Border.all(color:AppTheme.lime.withValues(alpha:.35))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[const Icon(Icons.water_drop,color:AppTheme.lime),const SizedBox(width:9),Text('Su kayıtları',style:Theme.of(context).textTheme.titleLarge)]),
        FutureBuilder<List<Map<String,dynamic>>>(future:_water,builder:(c,s){if(s.hasError)return const Text('Su kayıtları yüklenemedi.');if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();final rows=s.data??[];final amount=rows.fold<int>(0,(sum,row)=>sum+(row['amount_ml'] as int));return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${(amount/1000).toStringAsFixed(2)} L',style:Theme.of(context).textTheme.headlineMedium),if(rows.isNotEmpty)ExpansionTile(title:const Text('Kayıtları görüntüle'),children:[for(final row in rows)ListTile(title:Text('${row['amount_ml']} ml'),trailing:IconButton(tooltip:'Su kaydını sil',onPressed:_busy?null:()=>_remove('water_logs',row),icon:const Icon(Icons.delete_outline)))])]);}),
        if(_today)Wrap(spacing:8,children:[250,500].map((ml)=>OutlinedButton.icon(onPressed:_busy?null:()=>_addWater(ml),icon:const Icon(Icons.water_drop),label:Text('+$ml ml'))).toList())
      ])),
      const SizedBox(height:12),
      Text('Diyetisyenimin planı',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
      Wrap(spacing:8,children:[ChoiceChip(label:const Text('Güncel plan'),selected:!_showPlanArchive,onSelected:(_)=>setState(()=>_showPlanArchive=false)), ChoiceChip(label:const Text('Arşiv'),selected:_showPlanArchive,onSelected:(_)=>setState(()=>_showPlanArchive=true))]),
      FutureBuilder<List<Map<String,dynamic>>>(future:_plans,builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
        if(s.hasError)return const ListTile(title:Text('Beslenme planı yüklenemedi.'));
        final plans=(s.data??[]).where((p)=>_showPlanArchive ? programPeriodStatus(p)=='Arşiv' : programPeriodStatus(p)!='Arşiv').toList();
        if(plans.isEmpty)return const Card(child:ListTile(title:Text('Henüz sana özel bir beslenme planı atanmadı.')));
        return Column(children:plans.map((plan){
          final items=List<Map<String,dynamic>>.from(plan['nutrition_plan_items']??[])..sort((a,b)=>((a['sort_order'] as num?)??0).compareTo((b['sort_order'] as num?)??0));
          return Card(child:ExpansionTile(
            leading:const Icon(Icons.assignment_turned_in),
            title:Text(plan['name'] as String),
            subtitle:Text('${programPeriodStatus(plan)} • ${programPeriodLabel(plan) ?? 'Tarih belirtilmedi'}'),
            children:[if ((plan['notes'] as String? ?? '').isNotEmpty) Padding(padding:const EdgeInsets.all(12),child:Text(plan['notes'] as String)), for(final day in <int?>[null,1,2,3,4,5,6,7]) if(items.any((item)=>item['weekday']==day)) ...[Padding(padding:const EdgeInsets.all(12),child:Align(alignment:Alignment.centerLeft,child:Text(day==null?'Her gün':weekDayLabels[day-1],style:const TextStyle(fontWeight:FontWeight.bold)))),...items.where((item)=>item['weekday']==day).map((item){
              final labels={'breakfast':'Kahvaltı','lunch':'Öğle','dinner':'Akşam','snack':'Ara öğün'};
              return ListTile(leading:const Icon(Icons.restaurant),title:Text('${labels[item['meal_type']]??item['meal_type']} • ${item['title']}'),subtitle:Text(item['description'] as String));
            })]],
          ));
        }).toList());
      }),
      const SizedBox(height:12),
      if(_today)...[Text('Öğün ekle',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
      const SizedBox(height:8),
      DropdownButtonFormField<String>(value:_type,decoration:const InputDecoration(labelText:'Öğün türü'),items:const [
        DropdownMenuItem(value:'breakfast',child:Text('Kahvaltı')),DropdownMenuItem(value:'lunch',child:Text('Öğle')),DropdownMenuItem(value:'dinner',child:Text('Akşam')),DropdownMenuItem(value:'snack',child:Text('Ara öğün'))],onChanged:(v)=>setState(()=>_type=v??'breakfast')),
      const SizedBox(height:8),TextField(controller:_description,maxLines:3,decoration:const InputDecoration(labelText:'Yediklerini yaz',hintText:'Örn. yumurta, peynir, tam buğday ekmeği')),
      const SizedBox(height:8),FilledButton.icon(onPressed:_busy?null:_addMeal,icon:const Icon(Icons.add),label:Text(_busy?'Kaydediliyor...':'Öğünü kaydet'))],
      const Divider(height:32),Text('Öğün kayıtları',style:Theme.of(context).textTheme.titleLarge),
      FutureBuilder<List<Map<String,dynamic>>>(future:_meals,builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
        if(s.hasError)return const Text('Öğün geçmişi yüklenemedi.');
        final rows=s.data??[];if(rows.isEmpty)return const Text('Henüz öğün kaydı yok.');
        return Column(children:rows.map((meal){final date=DateTime.tryParse(meal['eaten_at']?.toString()??'')?.toLocal();return Card(child:ListTile(leading:const Icon(Icons.restaurant),title:Text(_label(meal['meal_type'] as String)),subtitle:Text('${meal['description']} ${date==null?'':'\n${date.hour.toString().padLeft(2,'0')}:${date.minute.toString().padLeft(2,'0')}'}'),trailing:PopupMenuButton<String>(enabled:!_busy,onSelected:(action){if(action=='edit'){_editMeal(meal);}else{_remove('meals',meal);}},itemBuilder:(_)=>const [PopupMenuItem(value:'edit',child:Text('Düzenle')),PopupMenuItem(value:'delete',child:Text('Sil'))])));}).toList());
      }),
    ]);
    }),
  );
}
