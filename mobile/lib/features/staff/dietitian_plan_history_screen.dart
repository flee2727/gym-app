import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../member/program_period.dart';
import 'weekly_service_plan_screen.dart' show weekDayLabels;

class DietitianPlanHistoryScreen extends StatefulWidget {
  const DietitianPlanHistoryScreen({super.key, required this.memberId, required this.memberName});
  final String memberId, memberName;
  @override State<DietitianPlanHistoryScreen> createState() => _DietitianPlanHistoryScreenState();
}
class _DietitianPlanHistoryScreenState extends State<DietitianPlanHistoryScreen> {
  late Future<List<Map<String,dynamic>>> _history;
  @override void initState(){super.initState();_history=_load();}
  Future<List<Map<String,dynamic>>> _load() async {
    final rows=await Supabase.instance.client.from('nutrition_plans')
      .select('id,name,notes,active,version_number,starts_on,ends_on,nutrition_plan_items(meal_type,title,description,weekday,sort_order)')
      .eq('member_id',widget.memberId).order('created_at',ascending:false);
    return List<Map<String,dynamic>>.from(rows);
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text('${widget.memberName} • Plan geçmişi'),actions:[IconButton(onPressed:()=>setState(()=>_history=_load()),icon:const Icon(Icons.refresh))]),
    body:FutureBuilder<List<Map<String,dynamic>>>(future:_history,builder:(context,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return const Center(child:Text('Plan geçmişi yüklenemedi.'));
      final rows=s.data??[];
      if(rows.isEmpty)return const Center(child:Text('Henüz beslenme planı geçmişi yok.'));
      return ListView(padding:const EdgeInsets.all(16),children:[
        Text('Plan sürümleri',style:Theme.of(context).textTheme.titleLarge),
        const SizedBox(height:8),
        ...rows.map((p){
          final items=List<Map<String,dynamic>>.from(p['nutrition_plan_items']??[]);
          return Card(child:ExpansionTile(
            leading:Icon(p['active']==true?Icons.verified:Icons.history,color:p['active']==true?Colors.teal:null),
            title:Text('Sürüm ${p['version_number']} • ${p['name']}'),
            subtitle:Text('${programPeriodStatus(p)} • ${programPeriodLabel(p)??'Tarih yok'}'),
            children:[
              if((p['notes'] as String? ?? '').isNotEmpty)ListTile(title:const Text('Diyetisyen notu'),subtitle:Text(p['notes'] as String)),
              ...items.map((item)=>ListTile(
                title:Text('${item['weekday']==null?'Her gün':weekDayLabels[(item['weekday'] as int)-1]} • ${item['title']}'),
                subtitle:Text(item['description'] as String),
                isThreeLine:true,
              )),
            ],
          ));
        }),
      ]);
    }),
  );
}
