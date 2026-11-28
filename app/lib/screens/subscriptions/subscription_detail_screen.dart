import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../models/subscription.dart';
import '../../services/subscription_service.dart';
import '../../widgets/ui.dart';
import 'deliveries_screen.dart';

/// Subscription details plus confirm / cancel / pause / resume / renew actions.
class SubscriptionDetailScreen extends StatefulWidget {
  const SubscriptionDetailScreen({super.key, required this.subscriptionId});
  final int subscriptionId;

  @override
  State<SubscriptionDetailScreen> createState() => _SubscriptionDetailScreenState();
}

class _SubscriptionDetailScreenState extends State<SubscriptionDetailScreen> {
  late Future<Subscription> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() => _future = SubscriptionService.get(widget.subscriptionId));

  Future<void> _run(Future<Subscription> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      final sub = await action();
      if (!mounted) return;
      toast(context, done);
      setState(() => _future = Future.value(sub));
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm(Subscription s) async {
    if (await confirmDialog(context,
        title: 'Confirm subscription?',
        message: 'Deliveries can be scheduled from ${fmtDate(s.startDate)}. Total ${money(s.totalAmount)}.',
        confirm: 'Confirm')) {
      await _run(() => SubscriptionService.confirm(s.id), 'Subscription confirmed');
    }
  }

  Future<void> _pause(Subscription s) async {
    if (await confirmDialog(context,
        title: 'Pause deliveries?',
        message: 'Upcoming deliveries are skipped. When you resume, your end date moves forward by the days paused.',
        confirm: 'Pause')) {
      await _run(() => SubscriptionService.pause(s.id), 'Subscription paused');
    }
  }

  Future<void> _resume(Subscription s) =>
      _run(() => SubscriptionService.resume(s.id), 'Welcome back — subscription resumed');

  Future<void> _cancel(Subscription s) async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Cancel subscription?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Scheduled deliveries will be cancelled. This can\'t be undone.',
              style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 16),
          TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason (optional)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep it')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel subscription'),
          ),
        ],
      ),
    );
    final text = reason.text.trim();
    if (ok == true) await _run(() => SubscriptionService.cancel(s.id, reason: text), 'Subscription cancelled');
  }

  Future<void> _renew(Subscription s) async {
    if (!await confirmDialog(context,
        title: 'Renew subscription?',
        message: 'A new ${s.totalDays}-day period of ${s.planName} will be created for you to confirm.',
        confirm: 'Renew')) {
      return;
    }
    setState(() => _busy = true);
    try {
      final renewed = await SubscriptionService.renew(s.id);
      if (!mounted) return;
      toast(context, 'Renewal created');
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => SubscriptionDetailScreen(subscriptionId: renewed.id)));
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openDeliveries(Subscription s) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => DeliveriesScreen(subscription: s)));
    if (mounted) _load();
  }

  List<Widget> _actions(Subscription s) {
    VoidCallback? guard(VoidCallback f) => _busy ? null : f;
    final cancel = OutlinedButton(
      onPressed: guard(() => _cancel(s)),
      style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
      child: const Text('Cancel'),
    );
    final renew = OutlinedButton(onPressed: guard(() => _renew(s)), child: const Text('Renew'));
    return switch (s.status) {
      'pending' => [
          BusyButton(label: 'Confirm subscription', loading: _busy, onPressed: () => _confirm(s)),
          cancel,
        ],
      'active' => [
          FilledButton(onPressed: guard(() => _openDeliveries(s)), child: const Text('Deliveries')),
          OutlinedButton(onPressed: guard(() => _pause(s)), child: const Text('Pause')),
          renew,
          cancel,
        ],
      'paused' => [
          BusyButton(label: 'Resume', loading: _busy, onPressed: () => _resume(s)),
          OutlinedButton(onPressed: guard(() => _openDeliveries(s)), child: const Text('Deliveries')),
          cancel,
        ],
      _ => [
          FilledButton(onPressed: guard(() => _renew(s)), child: const Text('Renew')),
          OutlinedButton(onPressed: guard(() => _openDeliveries(s)), child: const Text('Delivery history')),
        ],
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Subscription')),
        body: AsyncBuilder<Subscription>(
          future: _future,
          onRetry: _load,
          builder: (context, s) {
            final daysLeft = s.endDate.difference(dateOnly(DateTime.now())).inDays + 1;
            return RefreshIndicator(
              onRefresh: () async {
                _load();
                await _future.catchError((_) => s);
              },
              child: Constrained(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
                  Row(children: [
                    Expanded(
                      child: Text(s.planName, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
                    ),
                    Pill.status(s.status),
                  ]),
                  const SizedBox(height: 4),
                  Text('#${s.id} · ${label(s.mealType)} · ${s.mealsPerDay} meal${s.mealsPerDay > 1 ? 's' : ''}/day',
                      style: const TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 20),
                  Panel(
                    child: Wrap(spacing: 28, runSpacing: 16, children: [
                      Stat('Starts', fmtDate(s.startDate)),
                      Stat('Ends', fmtDate(s.endDate)),
                      Stat('Total', money(s.totalAmount)),
                      if (s.status == 'active' && daysLeft > 0) Stat('Days left', '$daysLeft'),
                    ]),
                  ),
                  if (s.status == 'paused' && s.pausedOn != null) ...[
                    const SizedBox(height: 12),
                    _Notice('Paused since ${fmtDate(s.pausedOn!)}. Resume to extend your end date.'),
                  ],
                  if (s.status == 'pending') ...[
                    const SizedBox(height: 12),
                    const _Notice('Confirm this subscription to activate it and start scheduling deliveries.'),
                  ],
                  const SizedBox(height: 20),
                  Wrap(spacing: 10, runSpacing: 10, children: _actions(s)),
                  const SectionLabel('Delivery'),
                  Panel(
                    child: Column(children: [
                      InfoRow('Address', s.deliveryAddress),
                      if ((s.deliveryInstructions ?? '').isNotEmpty) InfoRow('Instructions', s.deliveryInstructions!),
                      if (session.isAdmin) InfoRow('Customer', '${s.customerName}\n${s.customerEmail}'),
                    ]),
                  ),
                  if (s.cancelReason != null || s.renewedFromId != null) ...[
                    const SectionLabel('History'),
                    Panel(
                      child: Column(children: [
                        if (s.renewedFromId != null) InfoRow('Renewed from', '#${s.renewedFromId}'),
                        if (s.cancelReason != null) InfoRow('Cancel reason', s.cancelReason!),
                      ]),
                    ),
                  ],
                ]),
              ),
            );
          },
        ),
      );
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline, size: 18, color: AppColors.accent),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ]),
      );
}
