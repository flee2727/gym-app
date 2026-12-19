import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/owner/staff_calendar_view.dart';

void main(){
  final day=DateTime(2026,12,21);
  Map<String,dynamic> row(DateTime start,DateTime end)=>{'begins':start,'finishes':end,'category':'Randevu','staff_name':'Uzun isimli antrenör','title':'Örnek danışan','status':'pending'};
  test('day filters include overnight events but exclude midnight boundaries',(){
    final overnight=row(day.subtract(const Duration(hours:1)),day.add(const Duration(hours:1)));
    final later=row(day.add(const Duration(hours:9)),day.add(const Duration(hours:10)));
    final outside=row(day.subtract(const Duration(hours:1)),day);
    expect(calendarEventsOn(day,[later,outside,overnight]),[overnight,later]);
  });
  test('appointment status translated',()=>expect(calendarStatus('pending'),'Onay bekliyor'));
  testWidgets('calendar card fits narrow layout and displays details',(tester) async{
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Align(alignment:Alignment.topLeft,child:SizedBox(width:150,child:StaffCalendarEventCard(row:row(day,day.add(const Duration(hours:1)))))))));
    expect(find.textContaining('Onay bekliyor'),findsOneWidget);
    expect(tester.takeException(),isNull);
    await tester.tap(find.byType(InkWell).first);
    await tester.pumpAndSettle();
    expect(find.text('Kapat'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });
}
