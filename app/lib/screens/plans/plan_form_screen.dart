import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/plan.dart';
import '../../services/tiffin_service.dart';
import '../../widgets/ui.dart';

/// Create a plan, or edit [plan] when provided.
class PlanFormScreen extends StatefulWidget {
  const PlanFormScreen({super.key, this.plan});
  final TiffinPlan? plan;

  @override
  State<PlanFormScreen> createState() => _PlanFormScreenState();
}

class _PlanFormScreenState extends State<PlanFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.plan?.name);
  late final _description = TextEditingController(text: widget.plan?.description);
  late final _price = TextEditingController(text: widget.plan?.pricePerDay.toStringAsFixed(2));
  late final _duration = TextEditingController(text: '${widget.plan?.durationDays ?? 30}');
  late String _mealType = widget.plan?.mealType ?? 'veg';
  late int _mealsPerDay = widget.plan?.mealsPerDay ?? 2;
  bool _busy = false;

  bool get _editing => widget.plan != null;

  @override
  void initState() {
    super.initState();
    _price.addListener(() => setState(() {}));
    _duration.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [_name, _description, _price, _duration]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final body = {
      'name': _name.text.trim(),
      'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
      'meal_type': _mealType,
      'meals_per_day': _mealsPerDay,
      'price_per_day': double.parse(_price.text).toStringAsFixed(2),
      'duration_days': int.parse(_duration.text),
    };
    try {
      final saved = _editing
          ? await TiffinService.updatePlan(widget.plan!.id, body)
          : await TiffinService.createPlan(body);
      if (!mounted) return;
      toast(context, _editing ? 'Plan updated' : 'Plan created');
      Navigator.pop(context, saved);
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final price = double.tryParse(_price.text) ?? 0;
    final days = int.tryParse(_duration.text) ?? 0;
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Edit plan' : 'New plan')),
      body: Constrained(
        maxWidth: 560,
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Plan name'),
              validator: (v) => (v ?? '').trim().length < 2 ? 'Enter a name' : null,
            ),
            fieldGap,
            TextFormField(
              controller: _description,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Description (optional)'),
            ),
            const SectionLabel('Meal type'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in mealTypes)
                ChoiceChip(
                  label: Text(label(t)),
                  selected: _mealType == t,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _mealType = t),
                ),
            ]),
            const SectionLabel('Meals per day'),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 1, label: Text('1')),
                ButtonSegment(value: 2, label: Text('2')),
                ButtonSegment(value: 3, label: Text('3')),
              ],
              selected: {_mealsPerDay},
              onSelectionChanged: (s) => setState(() => _mealsPerDay = s.first),
            ),
            const SectionLabel('Pricing'),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: TextFormField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                  decoration: const InputDecoration(labelText: 'Price per day', prefixText: '₹ '),
                  validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Enter a price' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _duration,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Duration', suffixText: 'days'),
                  validator: (v) {
                    final n = int.tryParse(v ?? '') ?? 0;
                    return n < 1 || n > 365 ? '1 – 365 days' : null;
                  },
                ),
              ),
            ]),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                const Text('Plan total', style: TextStyle(color: AppColors.muted)),
                const Spacer(),
                Text(money(price * days), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              ]),
            ),
            const SizedBox(height: 24),
            BusyButton(label: _editing ? 'Save changes' : 'Create plan', loading: _busy, onPressed: _save),
          ]),
        ),
      ),
    );
  }
}
