// lib/ui/screens/device_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/device.dart';
import '../../models/file_item.dart';
import '../../providers/transfers_provider.dart';
import '../../services/file_service.dart';
import '../theme.dart';
import '../widgets/transfer_card.dart';
import 'package:open_filex/open_filex.dart';

class DeviceScreen extends ConsumerStatefulWidget {
  final Device device;
  const DeviceScreen({super.key, required this.device});

  @override
  ConsumerState<DeviceScreen> createState() => _DeviceScreenState();
}

class _DeviceScreenState extends ConsumerState<DeviceScreen> {
  Future<void> _sendFile() async {
    final files = await FileService.pickFiles(multiple: false);
    if (files.isEmpty) return;

    final file = files.first;
    // Resolve actual file size
    final size = FileService.getFileSize(file.path);
    final fileWithSize = file.copyWith(size: size);

    await ref.read(transfersProvider.notifier).sendFile(
          file: fileWithSize,
          peerId: widget.device.id,
          peerName: widget.device.name,
        );
  }

  Future<void> _sendMultiple() async {
    final files = await FileService.pickFiles(multiple: true);
    if (files.isEmpty) return;

    for (final file in files) {
      final size = FileService.getFileSize(file.path);
      final fileWithSize = file.copyWith(size: size);
      await ref.read(transfersProvider.notifier).sendFile(
            file: fileWithSize,
            peerId: widget.device.id,
            peerName: widget.device.name,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final allTransfers = ref.watch(transfersProvider);
    final peerTransfers = allTransfers
        .where((t) => t.peerId == widget.device.id)
        .toList();
    final active = peerTransfers.where((t) => !t.isDone).toList();
    final history = peerTransfers.where((t) => t.isDone).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.device.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert_rounded),
            onPressed: () {},
          ),
        ],
      ),
      body: Column(
        children: [
          // Device info header
          Container(
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: AppTheme.accent.withOpacity(0.3), width: 1),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.accent.withOpacity(0.06),
                  blurRadius: 24,
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppTheme.accentDim,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.devices_rounded,
                      color: AppTheme.accent, size: 26),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.device.name,
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: AppTheme.success,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text('Connected',
                              style: TextStyle(
                                  color: AppTheme.success, fontSize: 13)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(duration: 300.ms).slideY(begin: -0.05),

          // Send buttons
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: _SendButton(
                    label: 'Send file',
                    icon: Icons.upload_file_rounded,
                    onTap: _sendFile,
                    primary: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SendButton(
                    label: 'Send multiple',
                    icon: Icons.folder_copy_rounded,
                    onTap: _sendMultiple,
                    primary: false,
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(delay: 100.ms, duration: 300.ms),

          const SizedBox(height: 24),

          // Transfers section
          Expanded(
            child: DefaultTabController(
              length: 2,
              child: Column(
                children: [
                  TabBar(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    tabs: [
                      Tab(text: 'Active (${active.length})'),
                      Tab(text: 'History (${history.length})'),
                    ],
                    labelColor: AppTheme.accent,
                    unselectedLabelColor: AppTheme.textSecondary,
                    indicatorColor: AppTheme.accent,
                    dividerColor: AppTheme.border,
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _TransferList(
                          transfers: active,
                          emptyMessage: 'No active transfers',
                          emptyIcon: Icons.sync_rounded,
                        ),
                        _TransferList(
                          transfers: history,
                          emptyMessage: 'No transfers yet',
                          emptyIcon: Icons.history_rounded,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;

  const _SendButton({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: primary ? AppTheme.accent : AppTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: primary ? AppTheme.accent : AppTheme.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 18,
                color: primary ? AppTheme.bg : AppTheme.textSecondary),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: primary ? AppTheme.bg : AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransferList extends StatelessWidget {
  final List transfers;
  final String emptyMessage;
  final IconData emptyIcon;

  const _TransferList({
    required this.transfers,
    required this.emptyMessage,
    required this.emptyIcon,
  });

  @override
  Widget build(BuildContext context) {
    if (transfers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(emptyIcon,
                size: 40,
                color: AppTheme.textSecondary.withOpacity(0.3)),
            const SizedBox(height: 12),
            Text(emptyMessage,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium!
                    .copyWith(color: AppTheme.textSecondary)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: transfers.length,
      itemBuilder: (_, i) => TransferCard(
        transfer: transfers[i],
        onOpen: transfers[i].savedPath != null
            ? () => OpenFilex.open(transfers[i].savedPath!)
            : null,
      ).animate().fadeIn(
            delay: Duration(milliseconds: i * 60),
            duration: 250.ms,
          ),
    );
  }
}
