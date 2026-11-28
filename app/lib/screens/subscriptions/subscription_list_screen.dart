import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../models/subscription.dart';
import '../../services/subscription_service.dart';
import '../../widgets/ui.dart';
import 'subscription_create_screen.dart';
import 'subscription_detail_screen.dart';

class SubscriptionListScreen extends StatefulWidget {
  const SubscriptionListScreen({super.key});

  @override
  State<SubscriptionListScreen> createState() => _SubscriptionListScreenState();
}

class _SubscriptionListScreenState extends State<SubscriptionListScreen> {
  static const _filters = [null, 'pending', 'active', 'paused', 'expired', 'cancelled'];
  late Future<List<Subscription>> _future;
  String? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() => _future = SubscriptionService.list(status: _status));

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(session.isAdmin ? 'All subscriptions' : 'My subscriptions'),
          actions: [IconButton(tooltip: 'Refresh', onPressed: _load, icon: const Icon(Icons.refresh))],
        ),
        floatingActionButton: session.isAdmin
            ? null
            : FloatingActionButton.extended(
                onPressed: () => _open(const SubscriptionCreateScreen()),
                icon: const Icon(Icons.add),
                label: const Text('Subscribe'),
              ),
        body: Constrained(
          child: Column(children: [
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final f in _filters)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f == null ? 'All' : label(f)),
                        selected: _status == f,
                        showCheckmark: false,
                        onSelected: (_) {
                          _status = f;
                          _load();
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: AsyncBuilder<List<Subscription>>(
                future: _future,
                onRetry: _load,
                builder: (context, subs) {
                  if (subs.isEmpty) {
                    return EmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'No subscriptions',
                      message: session.isAdmin
                          ? 'Customer subscriptions will appear here.'
                          : 'Pick a plan to start your daily tiffin.',
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () async {
                      _load();
                      await _future.catchError((_) => <Subscription>[]);
                    },
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      itemCount: subs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => SubscriptionTile(
                        sub: subs[i],
                        showCustomer: session.isAdmin,
                        onTap: () => _open(SubscriptionDetailScreen(subscriptionId: subs[i].id)),
                      ),
                    ),
                  );
                },
              ),
            ),
          ]),
        ),
      );
}

class SubscriptionTile extends StatelessWidget {
  const SubscriptionTile({super.key, required this.sub, this.onTap, this.showCustomer = false});
  final Subscription sub;
  final VoidCallback? onTap;
  final bool showCustomer;

  @override
  Widget build(BuildContext context) => Panel(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(sub.planName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
            Pill.status(sub.status),
          ]),
          if (showCustomer) ...[
            const SizedBox(height: 2),
            Text(sub.customerName, style: const TextStyle(fontSize: 13)),
          ],
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.calendar_today_outlined, size: 14, color: AppColors.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text('${fmtDate(sub.startDate)} – ${fmtDate(sub.endDate)}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            ),
            Text(money(sub.totalAmount), style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ]),
      );
}
