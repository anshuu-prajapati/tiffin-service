import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../models/plan.dart';
import '../../services/tiffin_service.dart';
import '../../widgets/ui.dart';
import 'plan_detail_screen.dart';
import 'plan_form_screen.dart';

class PlanListScreen extends StatefulWidget {
  const PlanListScreen({super.key});

  @override
  State<PlanListScreen> createState() => _PlanListScreenState();
}

class _PlanListScreenState extends State<PlanListScreen> {
  late Future<List<TiffinPlan>> _future;
  final _search = TextEditingController();
  Timer? _debounce;
  bool _showInactive = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _load() => setState(() {
        _future = TiffinService.plans(search: _search.text, includeInactive: _showInactive);
      });

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final admin = session.isAdmin;
    return Scaffold(
      appBar: AppBar(title: const Text('Tiffin plans')),
      floatingActionButton: admin
          ? FloatingActionButton.extended(
              onPressed: () => _open(const PlanFormScreen()),
              icon: const Icon(Icons.add),
              label: const Text('New plan'),
            )
          : null,
      body: Constrained(
        maxWidth: 1100,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  decoration: const InputDecoration(
                    hintText: 'Search plans',
                    prefixIcon: Icon(Icons.search, size: 20, color: AppColors.muted),
                  ),
                  onChanged: (_) {
                    _debounce?.cancel();
                    _debounce = Timer(const Duration(milliseconds: 350), _load);
                  },
                ),
              ),
              if (admin) ...[
                const SizedBox(width: 10),
                FilterChip(
                  label: const Text('Inactive'),
                  selected: _showInactive,
                  showCheckmark: false,
                  onSelected: (v) {
                    _showInactive = v;
                    _load();
                  },
                ),
              ],
            ]),
          ),
          Expanded(
            child: AsyncBuilder<List<TiffinPlan>>(
              future: _future,
              onRetry: _load,
              builder: (context, plans) {
                if (plans.isEmpty) {
                  return EmptyState(
                    icon: Icons.restaurant_menu_outlined,
                    title: _search.text.isEmpty ? 'No plans yet' : 'No matching plans',
                    message: admin ? 'Create your first tiffin plan to get started.' : 'Check back soon.',
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    _load();
                    await _future.catchError((_) => <TiffinPlan>[]);
                  },
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    children: [
                      ResponsiveGrid(children: [
                        for (final p in plans)
                          PlanCard(plan: p, onTap: () => _open(PlanDetailScreen(planId: p.id))),
                      ]),
                    ],
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class PlanCard extends StatelessWidget {
  const PlanCard({super.key, required this.plan, this.onTap});
  final TiffinPlan plan;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: plan.isActive ? 1 : 0.55,
        child: Panel(
          onTap: onTap,
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(plan.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
              if (!plan.isActive) const Pill('Inactive') else Pill(label(plan.mealType)),
            ]),
            if ((plan.description ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(plan.description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            ],
            const SizedBox(height: 16),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money(plan.pricePerDay),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.accent)),
              const Text(' / day', style: TextStyle(color: AppColors.muted, fontSize: 13)),
              const Spacer(),
              Text('${plan.durationDays} days · ${plan.mealsPerDay} meal${plan.mealsPerDay > 1 ? 's' : ''}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            ]),
          ]),
        ),
      );
}
