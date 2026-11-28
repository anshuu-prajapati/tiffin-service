import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../models/menu_item.dart';
import '../../models/plan.dart';
import '../../services/tiffin_service.dart';
import '../../widgets/ui.dart';
import '../subscriptions/subscription_create_screen.dart';
import 'menu_screen.dart';
import 'plan_form_screen.dart';

class PlanDetailScreen extends StatefulWidget {
  const PlanDetailScreen({super.key, required this.planId});
  final int planId;

  @override
  State<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

class _PlanDetailScreenState extends State<PlanDetailScreen> {
  late Future<(TiffinPlan, List<MenuItem>)> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = Future.wait([TiffinService.plan(widget.planId), TiffinService.menu(widget.planId)])
            .then((r) => (r[0] as TiffinPlan, r[1] as List<MenuItem>));
      });

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  Future<void> _toggleActive(TiffinPlan plan) async {
    if (plan.isActive &&
        !await confirmDialog(context,
            title: 'Deactivate plan?',
            message: 'Customers will no longer see or subscribe to "${plan.name}". Existing subscriptions are kept.',
            confirm: 'Deactivate',
            destructive: true)) {
      return;
    }
    setState(() => _busy = true);
    try {
      plan.isActive ? await TiffinService.deactivatePlan(plan.id) : await TiffinService.activatePlan(plan.id);
      if (mounted) toast(context, plan.isActive ? 'Plan deactivated' : 'Plan activated');
      _load();
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = session.isAdmin;
    return Scaffold(
      appBar: AppBar(title: const Text('Plan')),
      body: AsyncBuilder<(TiffinPlan, List<MenuItem>)>(
        future: _future,
        onRetry: _load,
        builder: (context, data) {
          final (plan, menu) = data;
          return Constrained(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
              Row(children: [
                Expanded(
                  child: Text(plan.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
                ),
                if (!plan.isActive) const Pill('Inactive'),
              ]),
              if ((plan.description ?? '').isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(plan.description!, style: const TextStyle(color: AppColors.muted, height: 1.5)),
              ],
              const SizedBox(height: 20),
              Panel(
                child: Wrap(spacing: 28, runSpacing: 16, children: [
                  Stat('Per day', money(plan.pricePerDay)),
                  Stat('Duration', '${plan.durationDays} days'),
                  Stat('Meals / day', '${plan.mealsPerDay}'),
                  Stat('Type', label(plan.mealType)),
                  Stat('Total', money(plan.totalPrice)),
                ]),
              ),
              const SizedBox(height: 20),
              if (admin)
                Wrap(spacing: 10, runSpacing: 10, children: [
                  OutlinedButton.icon(
                    onPressed: () => _open(PlanFormScreen(plan: plan)),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _open(MenuScreen(plan: plan)),
                    icon: const Icon(Icons.menu_book_outlined, size: 18),
                    label: const Text('Manage menu'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _toggleActive(plan),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: plan.isActive ? AppColors.danger : AppColors.ink),
                    icon: Icon(plan.isActive ? Icons.block : Icons.check_circle_outline, size: 18),
                    label: Text(plan.isActive ? 'Deactivate' : 'Activate'),
                  ),
                ])
              else
                FilledButton(
                  onPressed: plan.isActive ? () => _open(SubscriptionCreateScreen(plan: plan)) : null,
                  child: const Text('Subscribe to this plan'),
                ),
              const SectionLabel('Weekly menu'),
              if (menu.isEmpty)
                const Panel(
                  child: Text('The menu for this plan hasn\'t been published yet.',
                      style: TextStyle(color: AppColors.muted)),
                )
              else
                WeeklyMenu(items: menu),
            ]),
          );
        },
      ),
    );
  }
}

/// Menu grouped by weekday. Optional [onTap]/[onDelete] enable editing.
class WeeklyMenu extends StatelessWidget {
  const WeeklyMenu({super.key, required this.items, this.onTap, this.onDelete});
  final List<MenuItem> items;
  final void Function(MenuItem)? onTap;
  final void Function(MenuItem)? onDelete;

  @override
  Widget build(BuildContext context) {
    final days = <int, List<MenuItem>>{};
    for (final i in items) {
      days.putIfAbsent(i.dayOfWeek, () => []).add(i);
    }
    final sorted = days.keys.toList()..sort();
    return Column(children: [
      for (final d in sorted) ...[
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Text(weekdays[d], style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            for (final item in days[d]!..sort((a, b) => mealSlots.indexOf(a.mealSlot) - mealSlots.indexOf(b.mealSlot)))
              ListTile(
                dense: true,
                onTap: onTap == null ? null : () => onTap!(item),
                leading: VegDot(veg: item.isVeg),
                minLeadingWidth: 14,
                title: Text(item.name, style: const TextStyle(fontSize: 14)),
                subtitle: Text(
                  [label(item.mealSlot), if ((item.description ?? '').isNotEmpty) item.description!].join(' · '),
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                trailing: onDelete == null
                    ? null
                    : IconButton(
                        tooltip: 'Delete',
                        icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.muted),
                        onPressed: () => onDelete!(item),
                      ),
              ),
          ]),
        ),
        const SizedBox(height: 10),
      ],
    ]);
  }
}
