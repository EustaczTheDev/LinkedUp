// lib/ui/screens/home_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/permissions.dart';
import '../../models/device.dart';
import '../../providers/devices_provider.dart';
import '../theme.dart';
import '../widgets/device_card.dart';
import '../widgets/radar_pulse.dart';
import 'device_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _scanning = false;
  bool _advertising = false;
  bool _permissionsGranted = false;

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    final granted = await AppPermissions.areGranted();
    if (mounted) setState(() => _permissionsGranted = granted);
  }

  Future<void> _requestPermissions() async {
    final granted = await AppPermissions.requestAll();
    if (mounted) setState(() => _permissionsGranted = granted);
  }

  Future<void> _toggleScan() async {
    if (!_permissionsGranted) {
      await _requestPermissions();
      if (!_permissionsGranted) return;
    }

    final notifier = ref.read(devicesProvider.notifier);
    if (_scanning) {
      await notifier.stopScanning();
    } else {
      await notifier.startScanning();
    }
    setState(() => _scanning = !_scanning);
  }

  Future<void> _toggleAdvertise() async {
    if (!_permissionsGranted) {
      await _requestPermissions();
      if (!_permissionsGranted) return;
    }

    final notifier = ref.read(devicesProvider.notifier);
    if (_advertising) {
      await notifier.stopAdvertising();
    } else {
      await notifier.startAdvertising(
        onConnectionResult: (id, success) {},
        onPayloadReceived: (id, payload) {},
        onPayloadProgress: (id, update) {},
        onDisconnected: (id) {},
      );
    }
    setState(() => _advertising = !_advertising);
  }

  void _connectTo(Device device) async {
    await ref.read(devicesProvider.notifier).connectTo(device.id);
  }

  void _openDevice(Device device) {
    if (device.status != DeviceStatus.connected) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DeviceScreen(device: device)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final devices = ref.watch(devicesProvider);
    final activeMode = _scanning || _advertising;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppTheme.accent,
                borderRadius: BorderRadius.circular(7),
              ),
              child: const Icon(Icons.link_rounded,
                  color: AppTheme.bg, size: 16),
            ),
            const SizedBox(width: 10),
            const Text('LinkedUp'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded),
            onPressed: () {},
            tooltip: 'Transfer history',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Radar section
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                RadarPulse(active: activeMode, size: 180),
                const SizedBox(height: 20),
                Text(
                  activeMode
                      ? (_scanning ? 'Scanning for devices…' : 'Visible to others')
                      : 'Not active',
                  style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                        color: activeMode
                            ? AppTheme.accent
                            : AppTheme.textSecondary,
                      ),
                ),
              ],
            ),
          ),

          // Mode toggles
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: _ModeButton(
                    label: 'Scan',
                    icon: Icons.radar_rounded,
                    active: _scanning,
                    onTap: _toggleScan,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ModeButton(
                    label: 'Be visible',
                    icon: Icons.broadcast_on_personal_rounded,
                    active: _advertising,
                    onTap: _toggleAdvertise,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Device list
          Expanded(
            child: devices.isEmpty
                ? _EmptyState(scanning: _scanning)
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: devices.length,
                    itemBuilder: (_, i) => DeviceCard(
                      device: devices[i],
                      onConnect: () => _connectTo(devices[i]),
                      onTap: () => _openDevice(devices[i]),
                    ).animate().fadeIn(
                          delay: Duration(milliseconds: i * 80),
                          duration: 300.ms,
                        ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _ModeButton({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: active ? AppTheme.accentDim : AppTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? AppTheme.accent : AppTheme.border,
            width: 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: active ? AppTheme.accent : AppTheme.textSecondary,
              size: 22,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.titleMedium!.copyWith(
                    color: active ? AppTheme.accent : AppTheme.textSecondary,
                    fontSize: 13,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final bool scanning;
  const _EmptyState({required this.scanning});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            scanning ? Icons.search_rounded : Icons.devices_rounded,
            size: 48,
            color: AppTheme.textSecondary.withOpacity(0.4),
          ),
          const SizedBox(height: 16),
          Text(
            scanning ? 'Looking for devices…' : 'No devices yet',
            style: Theme.of(context).textTheme.titleMedium!.copyWith(
                  color: AppTheme.textSecondary,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            scanning
                ? 'Make sure the other device has LinkedUp open'
                : 'Tap Scan to find nearby devices',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
