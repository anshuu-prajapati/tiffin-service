import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/plan.dart';
import '../../services/subscription_service.dart';
import '../../services/tiffin_service.dart';
import '../../widgets/ui.dart';
import 'subscription_detail_screen.dart';

/// Create a subscription. If [plan] is null the user picks one from active plans.
class SubscriptionCreateScreen extends StatefulWidget {
  const SubscriptionCreateScreen({super.key, this.plan});
  final TiffinPlan? plan;

  @override
  State<SubscriptionCreateScreen> createState() => _SubscriptionCreateScreenState();
}

class _SubscriptionCreateScreenState extends State<SubscriptionCreateScreen> {
  final _form = GlobalKey<FormState>();
  final _address = TextEditingController();
  final _instructions = TextEditingController();
  late Future<List<TiffinPlan>> _plans;
  TiffinPlan? _plan;
  DateTime _start = dateOnly(DateTime.now()).add(const Duration(days: 1));
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _plan = widget.plan;
    _loadPlans();
  }

  void _loadPlans() => setState(() {
        _plans = widget.plan != null ? Future.value([widget.plan!]) : TiffinService.plans();
      });

  @override
  void dispose() {
    _address.dispose();
    _instructions.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = dateOnly(DateTime.now());
    final d = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: today,
      lastDate: today.add(const Duration(days: 90)),
    );
    if (d != null) setState(() => _start = d);
  }

  Future<void> _submit() async {
    if (_plan == null) {
      toast(context, 'Choose a plan');
      return;
    }
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final sub = await SubscriptionService.create(
        planId: _plan!.id,
        startDate: _start,
        address: _address.text.trim(),
        instructions: _instructions.text.trim(),
      );
      if (!mounted) return;
      toast(context, 'Subscription created — confirm it to start deliveries');
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => SubscriptionDetailScreen(subscriptionId: sub.id)));
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('New subscription')),
        body: AsyncBuilder<List<TiffinPlan>>(
          future: _plans,
          onRetry: _loadPlans,
          builder: (context, plans) {
            if (plans.isEmpty) {
              return const EmptyState(
                  icon: Icons.restaurant_menu_outlined, title: 'No plans available', message: 'Check back soon.');
            }
            final plan = _plan;
            return Constrained(
              maxWidth: 560,
              child: Form(
                key: _form,
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  DropdownButtonFormField<int>(
                    initialValue: plan?.id,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Plan'),
                    items: [
                      for (final p in plans)
                        DropdownMenuItem(value: p.id, child: Text('${p.name} · ${money(p.pricePerDay)}/day')),
                    ],
                    onChanged: widget.plan != null
                        ? null
                        : (id) => setState(() => _plan = plans.firstWhere((p) => p.id == id)),
                  ),
                  fieldGap,
                  InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Start date',
                        suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                      ),
                      child: Text(fmtDate(_start)),
                    ),
                  ),
                  fieldGap,
                  TextFormField(
                    controller: _address,
                    minLines: 2,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Delivery address'),
                    validator: (v) => (v ?? '').trim().length < 5 ? 'Enter the full delivery address' : null,
                  ),
                  fieldGap,
                  TextFormField(
                    controller: _instructions,
                    decoration: const InputDecoration(labelText: 'Instructions (optional)', hintText: 'Gate code, floor…'),
                  ),
                  if (plan != null) ...[
                    const SectionLabel('Summary'),
                    Panel(
                      child: Column(children: [
                        InfoRow('Plan', plan.name),
                        InfoRow('Period',
                            '${fmtDate(_start)} – ${fmtDate(_start.add(Duration(days: plan.durationDays - 1)))}'),
                        InfoRow('Meals', '${plan.mealsPerDay} per day · ${label(plan.mealType)}'),
                        const Divider(height: 20),
                        Row(children: [
                          const Text('Total', style: TextStyle(color: AppColors.muted)),
                          const Spacer(),
                          Text(money(plan.totalPrice),
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                        ]),
                      ]),
                    ),
                  ],
                  const SizedBox(height: 24),
                  BusyButton(label: 'Create subscription', loading: _busy, onPressed: _submit),
                ]),
              ),
            );
          },
        ),
      );
}
