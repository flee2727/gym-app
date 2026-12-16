import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
      .select('id,name,notes,active,version_number,created_at,replaced_at,nutrition_plan_items(meal_type,title,description,calories,protein_g,carbs_g,fat_g)')
      .eq('member_id',widget.memberId).order('created_at',ascending:false);
    return List<Map<String,dynamic>>.from(rows);
  }
  String _date(Object? value){final d=DateTime.tryParse(value as String? ?? '')?.toLocal();return d==null?'Tarih yok':'${d.day.toString().padLeft(2,'0')}.${d.month.toString().padLeft(2,'0')}.${d.year}';}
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
            subtitle:Text('${p['active']==true?'Güncel plan':'Arşiv'} • ${_date(p['created_at'])}'),
            children:[
              if((p['notes'] as String? ?? '').isNotEmpty)ListTile(title:const Text('Diyetisyen notu'),subtitle:Text(p['notes'] as String)),
              ...items.map((item)=>ListTile(
                title:Text('${item['meal_type']} • ${item['title']}'),
                subtitle:Text('${item['description']}\n${item['calories']==null?'':'${item['calories']} kcal'}'),
                isThreeLine:true,
              )),
            ],
          ));
        }),
      ]);
    }),
  );
}
