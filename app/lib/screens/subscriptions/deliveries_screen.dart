import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../models/delivery.dart';
import '../../models/subscription.dart';
import '../../services/subscription_service.dart';
import '../../widgets/ui.dart';

/// Delivery scheduling (customer/admin) and tracking (status updates by admin).
class DeliveriesScreen extends StatefulWidget {
  const DeliveriesScreen({super.key, required this.subscription});
  final Subscription subscription;

  @override
  State<DeliveriesScreen> createState() => _DeliveriesScreenState();
}

class _DeliveriesScreenState extends State<DeliveriesScreen> {
  late Future<List<Delivery>> _future;

  Subscription get _sub => widget.subscription;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() => _future = SubscriptionService.deliveries(_sub.id));

  Future<void> _schedule() async {
    final created = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ScheduleSheet(subscription: _sub),
    );
    if (created != null && mounted) {
      toast(context, '$created deliver${created == 1 ? 'y' : 'ies'} scheduled');
      _load();
    }
  }

  Future<void> _updateStatus(Delivery d) async {
    final status = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('${fmtDateShort(d.deliveryDate)} · ${label(d.mealSlot)}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          for (final s in deliveryStatuses)
            ListTile(
              title: Text(label(s)),
              trailing: s == d.status ? const Icon(Icons.check, color: AppColors.accent) : null,
              onTap: () => Navigator.pop(ctx, s),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (status == null || status == d.status) return;
    try {
      await SubscriptionService.updateDelivery(_sub.id, d.id, status);
      if (mounted) toast(context, 'Marked as ${label(status).toLowerCase()}');
      _load();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = session.isAdmin;
    return Scaffold(
      appBar: AppBar(title: const Text('Deliveries')),
      floatingActionButton: _sub.status == 'active'
          ? FloatingActionButton.extended(
              onPressed: _schedule,
              icon: const Icon(Icons.event_available_outlined),
              label: const Text('Schedule'),
            )
          : null,
      body: AsyncBuilder<List<Delivery>>(
        future: _future,
        onRetry: _load,
        builder: (context, items) {
          if (items.isEmpty) {
            return EmptyState(
              icon: Icons.delivery_dining_outlined,
              title: 'No deliveries yet',
              message: _sub.status == 'active'
                  ? 'Schedule meals between ${fmtDate(_sub.startDate)} and ${fmtDate(_sub.endDate)}.'
                  : 'Deliveries can be scheduled once the subscription is active.',
            );
          }
          final counts = <String, int>{};
          for (final d in items) {
            counts[d.status] = (counts[d.status] ?? 0) + 1;
          }
          final today = dateOnly(DateTime.now());
          final upcoming = items.where((d) => !d.deliveryDate.isBefore(today)).toList();
          final past = items.where((d) => d.deliveryDate.isBefore(today)).toList().reversed.toList();

          Widget tile(Delivery d) => _DeliveryTile(d, onTap: admin ? () => _updateStatus(d) : null);

          return RefreshIndicator(
            onRefresh: () async {
              _load();
              await _future.catchError((_) => <Delivery>[]);
            },
            child: Constrained(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
                Text(_sub.planName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Panel(
                  child: Wrap(spacing: 28, runSpacing: 16, children: [
                    Stat('Total', '${items.length}'),
                    Stat('Delivered', '${counts['delivered'] ?? 0}'),
                    Stat('Scheduled', '${(counts['scheduled'] ?? 0) + (counts['out_for_delivery'] ?? 0)}'),
                    Stat('Skipped', '${(counts['skipped'] ?? 0) + (counts['missed'] ?? 0)}'),
                  ]),
                ),
                if (admin)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('Tap a delivery to update its status.',
                        style: TextStyle(color: AppColors.muted, fontSize: 13)),
                  ),
                if (upcoming.isNotEmpty) ...[
                  const SectionLabel('Upcoming'),
                  _Group(children: [for (final d in upcoming) tile(d)]),
                ],
                if (past.isNotEmpty) ...[
                  const SectionLabel('Past'),
                  _Group(children: [for (final d in past) tile(d)]),
                ],
              ]),
            ),
          );
        },
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(indent: 16, endIndent: 16),
            children[i],
          ],
        ]),
      );
}

class _DeliveryTile extends StatelessWidget {
  const _DeliveryTile(this.d, {this.onTap});
  final Delivery d;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sub = [
      label(d.mealSlot),
      if (d.deliveredAt != null) 'at ${TimeOfDay.fromDateTime(d.deliveredAt!).format(context)}',
      if ((d.notes ?? '').isNotEmpty) d.notes!,
    ].join(' · ');
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        width: 44,
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(color: AppColors.subtle, borderRadius: BorderRadius.circular(10)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${d.deliveryDate.day}', style: const TextStyle(fontWeight: FontWeight.w600, height: 1.2)),
          Text(fmtDateShort(d.deliveryDate).substring(0, 3),
              style: const TextStyle(fontSize: 10, color: AppColors.muted, height: 1.2)),
        ]),
      ),
      title: Text(fmtDateShort(d.deliveryDate), style: const TextStyle(fontSize: 14)),
      subtitle: Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
      trailing: Pill.status(d.status),
    );
  }
}

class ScheduleSheet extends StatefulWidget {
  const ScheduleSheet({super.key, required this.subscription});
  final Subscription subscription;

  @override
  State<ScheduleSheet> createState() => _ScheduleSheetState();
}

class _ScheduleSheetState extends State<ScheduleSheet> {
  final _notes = TextEditingController();
  late final DateTime _first;
  late final DateTime _last;
  late DateTime _from;
  DateTime? _until;
  String _slot = 'lunch';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final today = dateOnly(DateTime.now());
    final s = widget.subscription;
    _first = s.startDate.isAfter(today) ? s.startDate : today;
    _last = s.endDate;
    _from = _first;
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime initial, DateTime first) => showDatePicker(
        context: context,
        initialDate: initial.isBefore(first) ? first : initial,
        firstDate: first,
        lastDate: _last,
      );

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      final created = await SubscriptionService.schedule(
        widget.subscription.id,
        from: _from,
        until: _until,
        slot: _slot,
        notes: _notes.text.trim(),
      );
      if (mounted) Navigator.pop(context, created.length);
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _dateField(String text, String value, VoidCallback onTap, {VoidCallback? onClear}) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: text,
            suffixIcon: onClear == null
                ? const Icon(Icons.calendar_today_outlined, size: 18)
                : IconButton(icon: const Icon(Icons.close, size: 18), onPressed: onClear),
          ),
          child: Text(value),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_first.isAfter(_last)) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 32),
        child: Text('This subscription period has ended.'),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: Constrained(
        maxWidth: 520,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Schedule deliveries', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('Available ${fmtDate(_first)} – ${fmtDate(_last)}',
              style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [for (final s in mealSlots) ButtonSegment(value: s, label: Text(label(s)))],
            selected: {_slot},
            onSelectionChanged: (s) => setState(() => _slot = s.first),
          ),
          fieldGap,
          Row(children: [
            Expanded(
              child: _dateField('From', fmtDate(_from), () async {
                final d = await _pick(_from, _first);
                if (d != null) {
                  setState(() {
                    _from = d;
                    if (_until != null && _until!.isBefore(d)) _until = null;
                  });
                }
              }),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _dateField(
                'Until (optional)',
                _until == null ? 'Single day' : fmtDate(_until!),
                () async {
                  final d = await _pick(_until ?? _from, _from);
                  if (d != null) setState(() => _until = d);
                },
                onClear: _until == null ? null : () => setState(() => _until = null),
              ),
            ),
          ]),
          fieldGap,
          TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Notes (optional)')),
          const SizedBox(height: 20),
          BusyButton(label: 'Schedule', loading: _busy, onPressed: _submit),
        ]),
      ),
    );
  }
}
