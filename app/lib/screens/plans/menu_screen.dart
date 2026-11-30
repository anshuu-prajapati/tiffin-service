import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../models/menu_item.dart';
import '../../models/plan.dart';
import '../../services/tiffin_service.dart';
import '../../widgets/ui.dart';
import 'plan_detail_screen.dart';

/// Admin: add, edit and delete menu items for a plan.
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key, required this.plan});
  final TiffinPlan plan;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  late Future<List<MenuItem>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() => _future = TiffinService.menu(widget.plan.id));

  Future<void> _edit([MenuItem? item]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MenuItemSheet(planId: widget.plan.id, item: item),
    );
    if (saved == true) _load();
  }

  Future<void> _delete(MenuItem item) async {
    if (!await confirmDialog(context,
        title: 'Delete "${item.name}"?',
        message: 'It will be removed from ${weekdays[item.dayOfWeek]} ${item.mealSlot}.',
        confirm: 'Delete',
        destructive: true)) {
      return;
    }
    try {
      await TiffinService.deleteMenuItem(item.id);
      if (mounted) toast(context, 'Menu item deleted');
      _load();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Menu · ${widget.plan.name}')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _edit(),
          icon: const Icon(Icons.add),
          label: const Text('Add item'),
        ),
        body: AsyncBuilder<List<MenuItem>>(
          future: _future,
          onRetry: _load,
          builder: (context, items) => items.isEmpty
              ? const EmptyState(
                  icon: Icons.menu_book_outlined,
                  title: 'No menu items',
                  message: 'Add dishes for each day and meal slot.',
                )
              : Constrained(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    children: [WeeklyMenu(items: items, onTap: _edit, onDelete: _delete)],
                  ),
                ),
        ),
      );
}

class MenuItemSheet extends StatefulWidget {
  const MenuItemSheet({super.key, required this.planId, this.item});
  final int planId;
  final MenuItem? item;

  @override
  State<MenuItemSheet> createState() => _MenuItemSheetState();
}

class _MenuItemSheetState extends State<MenuItemSheet> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.item?.name);
  late final _description = TextEditingController(text: widget.item?.description);
  late int _day = widget.item?.dayOfWeek ?? 0;
  late String _slot = widget.item?.mealSlot ?? 'lunch';
  late bool _veg = widget.item?.isVeg ?? true;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final body = <String, dynamic>{
      'day_of_week': _day,
      'meal_slot': _slot,
      'name': _name.text.trim(),
      'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
      'is_veg': _veg,
    };
    try {
      if (widget.item == null) {
        await TiffinService.createMenuItem({...body, 'plan_id': widget.planId});
      } else {
        await TiffinService.updateMenuItem(widget.item!.id, body);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: Constrained(
          maxWidth: 520,
          child: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(widget.item == null ? 'Add menu item' : 'Edit menu item',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: _day,
                decoration: const InputDecoration(labelText: 'Day'),
                items: [for (var i = 0; i < 7; i++) DropdownMenuItem(value: i, child: Text(weekdays[i]))],
                onChanged: (v) => setState(() => _day = v ?? 0),
              ),
              fieldGap,
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [for (final s in mealSlots) ButtonSegment(value: s, label: Text(label(s)))],
                selected: {_slot},
                onSelectionChanged: (s) => setState(() => _slot = s.first),
              ),
              fieldGap,
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Dish name'),
                validator: (v) => (v ?? '').trim().length < 2 ? 'Enter a dish name' : null,
              ),
              fieldGap,
              TextFormField(
                controller: _description,
                decoration: const InputDecoration(labelText: 'Description (optional)'),
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Vegetarian', style: TextStyle(fontSize: 14)),
                value: _veg,
                onChanged: (v) => setState(() => _veg = v),
              ),
              const SizedBox(height: 8),
              BusyButton(label: 'Save', loading: _busy, onPressed: _save),
            ]),
          ),
        ),
      );
}
