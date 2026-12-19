import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

String calendarStatus(Object? status) => switch(status) {
  'pending' => 'Onay bekliyor', 'confirmed' => 'Onaylı',
  'completed' => 'Tamamlandı', 'cancelled' => 'İptal',
  _ => '',
};

List<Map<String,dynamic>> calendarEventsOn(DateTime day, List<Map<String,dynamic>> rows) {
  final start = DateTime(day.year,day.month,day.day);
  final end = DateTime(day.year,day.month,day.day+1);
  return rows.where((e)=>(e['begins'] as DateTime).isBefore(end) && (e['finishes'] as DateTime).isAfter(start)).toList()
    ..sort((a,b)=>(a['begins'] as DateTime).compareTo(b['begins'] as DateTime));
}

String calendarTime(DateTime d) => '${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';
String calendarDate(DateTime d) => '${d.day.toString().padLeft(2,'0')}.${d.month.toString().padLeft(2,'0')}';
Color calendarColor(Map<String,dynamic> row) => switch (row['category']) {
  'İzin' => const Color(0xFFB9A3ED),
  'Vardiya' => AppTheme.muted,
  'Grup dersi' => const Color(0xFF9DC8F5),
  _ => row['status']=='pending'?AppTheme.warning:AppTheme.success,
};

class StaffCalendarEventCard extends StatelessWidget {
  const StaffCalendarEventCard({super.key,required this.row});
  final Map<String,dynamic> row;
  @override
  Widget build(BuildContext context) {
    final color=calendarColor(row);
    final start=row['begins'] as DateTime, end=row['finishes'] as DateTime;
    final time=row['category']=='İzin'?'Tüm gün':'${calendarTime(start)} – ${calendarTime(end)}';
    final title=row['staff_name']?.toString()??'Personel';
    final category=row['category']?.toString()??'Plan';
    final status=calendarStatus(row['status']);
    return Padding(padding:const EdgeInsets.only(bottom:8),child:Material(
      color:color.withValues(alpha:.10),borderRadius:BorderRadius.circular(10),
      child:InkWell(borderRadius:BorderRadius.circular(10),onTap:()=>showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
        title:Text(title),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(category),Text('${calendarDate(start)} ${calendarTime(start)} – ${calendarDate(end)} ${calendarTime(end)}'),
          if(row['title']!=null) Text(row['title'].toString()),if(status.isNotEmpty) Text(status),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Kapat'))],
      )),child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(time,style:TextStyle(color:color,fontWeight:FontWeight.w800)),
        const SizedBox(height:4),Text(title,style:const TextStyle(fontWeight:FontWeight.w700)),
        if(row['title']!=null) Text(row['title'].toString()),
        Text(status.isEmpty?category:'$category · $status',style:Theme.of(context).textTheme.bodySmall),
      ]))),
    ));
  }
}
