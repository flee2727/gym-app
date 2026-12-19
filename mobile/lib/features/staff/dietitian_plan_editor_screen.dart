import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/settled_dialog.dart';
import 'weekly_service_plan_screen.dart' show weekDayLabels;

class DietitianPlanEditorScreen extends StatefulWidget {
  const DietitianPlanEditorScreen({super.key, required this.memberId, required this.memberName});
  final String memberId;
  final String memberName;
  @override State<DietitianPlanEditorScreen> createState() => _DietitianPlanEditorScreenState();
}

class _DietitianPlanEditorScreenState extends State<DietitianPlanEditorScreen> {
  final _client = Supabase.instance.client;
  final _name = TextEditingController();
  final _notes = TextEditingController();
  final List<_MealDraft> _items = [];
  bool _saving = false;
  @override void dispose() { _name.dispose(); _notes.dispose(); super.dispose(); }

  Future<void> _addMeal(int? weekday) async {
    String type = 'breakfast';
    final title = TextEditingController();
    final description = TextEditingController();
    final ok = await showSettledDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
      title: Text(weekday==null?'Her gün • Öğün ekle':'${weekDayLabels[weekday-1]} • Öğün ekle'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(value: type, decoration: const InputDecoration(labelText: 'Öğün'), items: const [
          DropdownMenuItem(value:'breakfast',child:Text('Kahvaltı')), DropdownMenuItem(value:'lunch',child:Text('Öğle')),
          DropdownMenuItem(value:'dinner',child:Text('Akşam')), DropdownMenuItem(value:'snack',child:Text('Ara öğün')),
        ], onChanged: (v) => refresh(() => type = v ?? 'breakfast')),
        TextField(controller: title, decoration: const InputDecoration(labelText: 'Öğün başlığı')),
        TextField(controller: description, maxLines: 3, maxLength:2000, decoration: const InputDecoration(labelText: 'Öğün içeriği / diyetisyen notu')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ekle'))],
    )));
    if (mounted && ok == true && title.text.trim().isNotEmpty && description.text.trim().isNotEmpty) {
      setState(() => _items.add(_MealDraft(type, title.text.trim(), description.text.trim(), weekday)));
    }
    title.dispose(); description.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_name.text.trim().isEmpty || _items.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Plan adı ve en az bir öğün gerekli.'))); return; }
    setState(() => _saving = true);
    try {
      final payload = _items.asMap().entries.map((entry) {
        final item = entry.value;
        return {
          'meal_type': item.type, 'title': item.title, 'description': item.description,
          'weekday': item.weekday, 'sort_order': entry.key,
        };
      }).toList();
      await _client.rpc('create_individual_nutrition_plan', params: {
        'target_member': widget.memberId,
        'plan_name': _name.text.trim(),
        'plan_notes': _notes.text.trim(),
        'plan_items': payload,
      });
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kişiye özel beslenme planı ${widget.memberName} adlı danışana atandı.'))); Navigator.pop(context, true); }
    } catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Plan kaydedilemedi. Bağlantını ve danışan yetkisini kontrol et.'))); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('${widget.memberName} • Beslenme planı')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Bu aylık plan yalnızca seçilen danışana atanır ve bugünden itibaren bir takvim ayı geçerlidir.'),
      const SizedBox(height: 8),
      TextField(controller: _name, decoration: const InputDecoration(labelText: 'Plan adı', border: OutlineInputBorder())),
      const SizedBox(height: 8),
      TextField(controller: _notes, maxLines: 3, decoration: const InputDecoration(labelText: 'Genel diyetisyen notu', border: OutlineInputBorder())),
      const SizedBox(height: 16), Text('Haftalık öğün tablosu', style: Theme.of(context).textTheme.titleLarge),
      for(final day in <int?>[null,1,2,3,4,5,6,7]) Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text(day==null?'Her gün':weekDayLabels[day-1],style:Theme.of(context).textTheme.titleMedium),
        for(final entry in _items.asMap().entries.where((entry)=>entry.value.weekday==day)) ListTile(leading:const Icon(Icons.restaurant_menu),title:Text(entry.value.title),subtitle:Text(entry.value.description),trailing:IconButton(onPressed:_saving?null:()=>setState(()=>_items.removeAt(entry.key)),icon:const Icon(Icons.delete_outline))),
        OutlinedButton.icon(onPressed:_saving||_items.length>=40?null:()=>_addMeal(day),icon:const Icon(Icons.add),label:const Text('Öğün ekle')),
      ]))),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: _saving ? null : _save, icon: const Icon(Icons.send), label: Text(_saving ? 'Danışana atanıyor...' : 'Beslenme planını danışana gönder')),
    ]),
  );
}

class _MealDraft {
  _MealDraft(this.type, this.title, this.description, this.weekday);
  final String type, title, description;
  final int? weekday;
}
