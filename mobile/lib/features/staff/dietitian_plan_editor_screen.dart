import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/mix4_ui.dart';
import '../../core/widgets/settled_dialog.dart';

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

  Future<void> _addMeal() async {
    String type = 'breakfast';
    final title = TextEditingController();
    final description = TextEditingController();
    final calories = TextEditingController();
    final protein = TextEditingController();
    final carbs = TextEditingController();
    final fat = TextEditingController();
    final ok = await showSettledDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
      title: const Text('Öğün planına ekle'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(value: type, decoration: const InputDecoration(labelText: 'Öğün'), items: const [
          DropdownMenuItem(value:'breakfast',child:Text('Kahvaltı')), DropdownMenuItem(value:'lunch',child:Text('Öğle')),
          DropdownMenuItem(value:'dinner',child:Text('Akşam')), DropdownMenuItem(value:'snack',child:Text('Ara öğün')),
        ], onChanged: (v) => refresh(() => type = v ?? 'breakfast')),
        TextField(controller: title, decoration: const InputDecoration(labelText: 'Öğün başlığı')),
        TextField(controller: description, maxLines: 3, decoration: const InputDecoration(labelText: 'Önerilen içerik / porsiyon notu')),
        TextField(controller: calories, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Tahmini kalori')),
        TextField(controller: protein, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Protein (g)')),
        TextField(controller: carbs, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Karbonhidrat (g)')),
        TextField(controller: fat, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Yağ (g)')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ekle'))],
    )));
    if (ok == true && title.text.trim().isNotEmpty && description.text.trim().isNotEmpty) {
      setState(() => _items.add(_MealDraft(type, title.text.trim(), description.text.trim(), double.tryParse(calories.text.replaceAll(',', '.')), double.tryParse(protein.text.replaceAll(',', '.')), double.tryParse(carbs.text.replaceAll(',', '.')), double.tryParse(fat.text.replaceAll(',', '.')))));
    }
    title.dispose(); description.dispose(); calories.dispose(); protein.dispose(); carbs.dispose(); fat.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _items.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Plan adı ve en az bir öğün gerekli.'))); return; }
    setState(() => _saving = true);
    try {
      final payload = _items.asMap().entries.map((entry) {
        final item = entry.value;
        return {
          'meal_type': item.type, 'title': item.title, 'description': item.description,
          'calories': item.calories, 'protein_g': item.protein, 'carbs_g': item.carbs,
          'fat_g': item.fat, 'sort_order': entry.key,
        };
      }).toList();
      await _client.rpc('create_individual_nutrition_plan', params: {
        'target_member': widget.memberId,
        'plan_name': _name.text.trim(),
        'plan_notes': _notes.text.trim(),
        'plan_items': payload,
      });
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kişiye özel beslenme planı ${widget.memberName} adlı danışana atandı.'))); Navigator.pop(context, true); }
    } catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Plan kaydedilemedi. Diyetisyen atamasını ve Stage 5 migration durumunu kontrol et.'))); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: mix4AppBar(title: 'Beslenme planı', eyebrow: widget.memberName, icon: Icons.restaurant_menu_rounded),
    body: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 28), children: [
      const Mix4PageHeader(
        eyebrow: 'DİYETİSYEN',
        title: 'Yeni plan',
        subtitle: 'Bu plan yalnızca seçilen danışana atanır. Öğünleri ekleyip planı gönder.',
      ),
      const SizedBox(height: 18),
      TextField(controller: _name, decoration: const InputDecoration(labelText: 'Plan adı', border: OutlineInputBorder())),
      const SizedBox(height: 8),
      TextField(controller: _notes, maxLines: 3, decoration: const InputDecoration(labelText: 'Genel diyetisyen notu', border: OutlineInputBorder())),
      const SizedBox(height: 18),
      const Mix4SectionTitle(title: 'Öğünler'),
      const SizedBox(height: 8),
      ..._items.asMap().entries.map((entry) { final item = entry.value; final labels = {'breakfast':'Kahvaltı','lunch':'Öğle','dinner':'Akşam','snack':'Ara öğün'}; return Card(child: ListTile(leading: const Icon(Icons.restaurant_menu), title: Text('${labels[item.type]} • ${item.title}'), subtitle: Text('${item.description}\n${item.calories == null ? '' : '${item.calories} kcal'}'), isThreeLine: true, trailing: IconButton(onPressed: () => setState(() => _items.removeAt(entry.key)), icon: const Icon(Icons.delete_outline)))); }),
      OutlinedButton.icon(onPressed: _addMeal, icon: const Icon(Icons.add), label: const Text('Öğün ekle')),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: _saving ? null : _save, icon: const Icon(Icons.send), label: Text(_saving ? 'Danışana atanıyor...' : 'Beslenme planını danışana gönder')),
    ]),
  );
}

class _MealDraft {
  _MealDraft(this.type, this.title, this.description, this.calories, this.protein, this.carbs, this.fat);
  final String type, title, description;
  final double? calories, protein, carbs, fat;
}