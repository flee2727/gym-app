import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'program_period.dart';
import '../staff/weekly_service_plan_screen.dart' show weekDayLabels;

class MemberNutritionScreen extends StatefulWidget {
  const MemberNutritionScreen({super.key});
  @override
  State<MemberNutritionScreen> createState()=>_MemberNutritionScreenState();
}
class _MemberNutritionScreenState extends State<MemberNutritionScreen>{
  late Future<bool> _hasActivePt;
  late Future<List<Map<String,dynamic>>> _meals;
  late Future<int> _water;
  late Future<List<Map<String,dynamic>>> _plans;
  final _description=TextEditingController();
  String _type='breakfast';
  bool _busy=false;
  bool _showPlanArchive=false;
  @override void initState(){super.initState();_refresh();}
  @override void dispose(){_description.dispose();super.dispose();}
  void _refresh(){_hasActivePt=_loadActivePtAssignment();_meals=_loadMeals();_water=_loadWater();_plans=_loadPlans();}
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
    final rows=await Supabase.instance.client.from('meals').select('id,meal_type,description,eaten_at').eq('member_id',uid).order('eaten_at',ascending:false).limit(30);
    return List<Map<String,dynamic>>.from(rows);
  }
  Future<int> _loadWater() async {
    final uid=Supabase.instance.client.auth.currentUser!.id;
    final now=DateTime.now();
    final start=DateTime(now.year,now.month,now.day).toUtc().toIso8601String();
    final end=DateTime(now.year,now.month,now.day+1).toUtc().toIso8601String();
    final rows=await Supabase.instance.client.from('water_logs').select('amount_ml').eq('member_id',uid).gte('logged_at',start).lt('logged_at',end);
    return rows.fold<int>(0,(sum,row)=>sum+(row['amount_ml'] as int));
  }
  Future<void> _addMeal() async {
    if(_busy || _description.text.trim().isEmpty)return;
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
    if(_busy)return;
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
      Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF263B50),Color(0xFF142236)]),borderRadius:BorderRadius.circular(23),border:Border.all(color:AppTheme.lime.withValues(alpha:.35))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[const Icon(Icons.water_drop,color:AppTheme.lime),const SizedBox(width:9),Text('BUGÜNKÜ SU TAKİBİ',style:Theme.of(context).textTheme.labelLarge?.copyWith(color:AppTheme.lime,fontWeight:FontWeight.w800,letterSpacing:1))]),
        const SizedBox(height:10),Text('Bugünkü su tüketimi',style:Theme.of(context).textTheme.titleLarge),
        FutureBuilder<int>(future:_water,builder:(c,s)=>s.hasError?const Text('Su kayıtları yüklenemedi.'):s.connectionState!=ConnectionState.done?const LinearProgressIndicator():Text('${((s.data??0)/1000).toStringAsFixed(2)} L',style:Theme.of(context).textTheme.headlineMedium)),
        const SizedBox(height:8),Wrap(spacing:8,children:[250,500].map((ml)=>OutlinedButton.icon(onPressed:_busy?null:()=>_addWater(ml),icon:const Icon(Icons.water_drop),label:Text('+$ml ml'))).toList())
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
      Text('Öğün ekle',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
      const SizedBox(height:8),
      DropdownButtonFormField<String>(value:_type,decoration:const InputDecoration(labelText:'Öğün türü'),items:const [
        DropdownMenuItem(value:'breakfast',child:Text('Kahvaltı')),DropdownMenuItem(value:'lunch',child:Text('Öğle')),DropdownMenuItem(value:'dinner',child:Text('Akşam')),DropdownMenuItem(value:'snack',child:Text('Ara öğün'))],onChanged:(v)=>setState(()=>_type=v??'breakfast')),
      const SizedBox(height:8),TextField(controller:_description,maxLines:3,decoration:const InputDecoration(labelText:'Yediklerini yaz',hintText:'Örn. yumurta, peynir, tam buğday ekmeği')),
      const SizedBox(height:8),FilledButton.icon(onPressed:_busy?null:_addMeal,icon:const Icon(Icons.add),label:Text(_busy?'Kaydediliyor...':'Öğünü kaydet')),
      const Divider(height:32),Text('Son öğünler',style:Theme.of(context).textTheme.titleLarge),
      FutureBuilder<List<Map<String,dynamic>>>(future:_meals,builder:(c,s){
        if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
        if(s.hasError)return const Text('Öğün geçmişi yüklenemedi.');
        final rows=s.data??[];if(rows.isEmpty)return const Text('Henüz öğün kaydı yok.');
        return Column(children:rows.map((meal){final date=DateTime.tryParse(meal['eaten_at']?.toString()??'')?.toLocal();return Card(child:ListTile(leading:const Icon(Icons.restaurant),title:Text(_label(meal['meal_type'] as String)),subtitle:Text('${meal['description']} ${date==null?'':'\n${date.day}.${date.month}.${date.year}'}')));}).toList());
      }),
    ]);
    }),
  );
}
