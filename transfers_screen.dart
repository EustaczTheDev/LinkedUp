// lib/ui/screens/transfers_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import '../../models/transfer.dart';
import '../../providers/transfers_provider.dart';
import '../theme.dart';
import '../widgets/transfer_card.dart';

class TransfersScreen extends ConsumerWidget {
  const TransfersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transfers = ref.watch(transfersProvider);
    final active = transfers.where((t) => !t.isDone).toList();
    final history = transfers.where((t) => t.isDone).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transfers'),
        actions: [
          if (history.isNotEmpty)
            TextButton(
              onPressed: () =>
                  ref.read(transfersProvider.notifier).clearCompleted(),
              child: const Text(
                'Clear done',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              ),
            ),
        ],
      ),
      body: transfers.isEmpty
          ? _EmptyTransfers()
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (active.isNotEmpty) ...[
                  _SectionLabel('Active', count: active.length),
                  const SizedBox(height: 8),
                  ...active.map((t) => TransferCard(
                        transfer: t,
                        onCancel: () => ref
                            .read(transfersProvider.notifier)
                            .cancelTransfer(t.id),
                      ).animate().fadeIn(duration: 250.ms)),
                  const SizedBox(height: 20),
                ],
                if (history.isNotEmpty) ...[
                  _SectionLabel('Completed', count: history.length),
                  const SizedBox(height: 8),
                  ...history.asMap().entries.map(
                        (e) => TransferCard(
                          transfer: e.value,
                          onOpen: e.value.savedPath != null
                              ? () => OpenFilex.open(e.value.savedPath!)
                              : null,
                        ).animate().fadeIn(
                              delay: Duration(milliseconds: e.key * 50),
                              duration: 250.ms,
                            ),
                      ),
                ],
              ],
            ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  final int count;

  const _SectionLabel(this.label, {required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall!.copyWith(
                color: AppTheme.textSecondary,
              ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: AppTheme.surfaceUp,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
                fontSize: 11,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _EmptyTransfers extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.swap_horiz_rounded,
            size: 52,
            color: AppTheme.textSecondary.withOpacity(0.3),
          ),
          const SizedBox(height: 16),
          Text(
            'No transfers yet',
            style: Theme.of(context)
                .textTheme
                .titleMedium!
                .copyWith(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 8),
          Text(
            'Connect to a device and send your first file',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
