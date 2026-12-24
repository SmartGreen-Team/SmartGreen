import 'package:flutter/material.dart';
import '../models/greenhouse_models.dart';
import '../services/greenhouse_service.dart';
import '../theme/app_colors.dart';

/// M3 Device Control Screen (matches Week 2 Figma Slide 8)
class ControlScreen extends StatefulWidget {
  const ControlScreen({super.key});

  @override
  State<ControlScreen> createState() => _ControlScreenState();
}

class _ControlScreenState extends State<ControlScreen> {
  final GreenhouseService _service = GreenhouseService();
  final Set<String> _syncingDevices = {};
  bool _isWatering = false;

  Future<void> _onToggleDevice(String id, String title, bool newValue) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _syncingDevices.add(id));

    final bool savedToDb = await _service.toggleDevice(id, newValue);

    if (!mounted) return;
    setState(() => _syncingDevices.remove(id));

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          savedToDb
              ? '✅ $title turned ${newValue ? "ON" : "OFF"} · Saved to Firestore'
              : '$title set to ${newValue ? "ON" : "OFF"} (local cache)',
        ),
        duration: const Duration(seconds: 2),
        backgroundColor:
            newValue ? AppColors.freshGreen : AppColors.primaryGreen,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: AppColors.creamBackground,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'A little help from you',
              style: TextStyle(
                color: AppColors.primaryGreen,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Or leave the little things to SmartGreen.',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
      body: StreamBuilder<GreenhouseInfo?>(
        stream: _service.getGreenhouseInfoStream(),
        builder: (context, infoSnap) {
          final bool isAutoMode = (infoSnap.data?.mode ?? 'auto') == 'auto';

          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            children: [
              // Segmented mode switch matching Figma Slide 8 (persists to Firestore!)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          await _service.setOperatingMode('manual');
                          messenger.hideCurrentSnackBar();
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'Manual mode active · Saved to Firestore'),
                              duration: Duration(seconds: 2),
                              backgroundColor: AppColors.primaryGreen,
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          decoration: BoxDecoration(
                            color: !isAutoMode ? Colors.white : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: !isAutoMode
                                ? [
                                    const BoxShadow(
                                        color: Colors.black12, blurRadius: 4)
                                  ]
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Manual',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: !isAutoMode
                                  ? AppColors.primaryGreen
                                  : AppColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          await _service.setOperatingMode('auto');
                          messenger.hideCurrentSnackBar();
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'Automatic mode active · Saved to Firestore'),
                              duration: Duration(seconds: 2),
                              backgroundColor: AppColors.freshGreen,
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          decoration: BoxDecoration(
                            color: isAutoMode
                                ? AppColors.primaryGreen
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: isAutoMode
                                ? [
                                    const BoxShadow(
                                        color: Colors.black12, blurRadius: 4)
                                  ]
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Automatic',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isAutoMode ? Colors.white : AppColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Dark Forest Mode Hero Card matching Figma Slide 8 ("Let nature meet smart.")
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.primaryGreen,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          isAutoMode ? Icons.eco : Icons.touch_app,
                          color: AppColors.sunnyYellow,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isAutoMode
                              ? 'Let nature meet smart.'
                              : 'Manual control active.',
                          style: const TextStyle(
                            color: AppColors.sunnyYellow,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    StreamBuilder<GreenhouseSettings>(
                      stream: _service.getSettingsStream(),
                      builder: (context, sSnap) {
                        final s = sSnap.data ?? _service.currentSettings;
                        return Text(
                          isAutoMode
                              ? 'Active rules: Above ${s.formatTemp(s.maxTemp)}, vents open. Below ${s.minSoilMoisture.toInt()}% soil moisture, irrigation turns ON automatically.'
                              : 'You directly control irrigation, roof ventilation, and grow lights. Every switch syncs to Firestore immediately.',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.88),
                            fontSize: 12,
                            height: 1.4,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Virtual Devices (M3 Control)',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryGreen,
                    ),
                  ),
                  Text(
                    'Syncs < 5s to DB',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.freshGreen.withOpacity(0.9),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              StreamBuilder<List<DeviceItem>>(
                stream: _service.getDevicesStream(),
                builder: (context, snapshot) {
                  final devices = snapshot.data ?? [];

                  return Column(
                    children: [
                      _buildDeviceCard(
                        id: 'irrigation',
                        title: 'Irrigation Pump',
                        activeDesc: 'Drip lines running · 3 beds',
                        idleDesc: 'Standby · 3 beds ready',
                        icon: Icons.water_drop,
                        devices: devices,
                      ),
                      const SizedBox(height: 12),
                      _buildDeviceCard(
                        id: 'ventilation',
                        title: 'Roof Ventilation',
                        activeDesc: 'Windows open · Cooling active',
                        idleDesc: 'Window closed',
                        icon: Icons.air,
                        devices: devices,
                      ),
                      const SizedBox(height: 12),
                      _buildDeviceCard(
                        id: 'lighting',
                        title: 'Grow Lights',
                        activeDesc: 'Full spectrum LED ON',
                        idleDesc: 'Off · Plenty of daylight',
                        icon: Icons.lightbulb,
                        devices: devices,
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 20),

              // Big Fresh Green Water Now button matching Figma Slide 8
              ElevatedButton.icon(
                onPressed: _isWatering
                    ? null
                    : () async {
                        final messenger = ScaffoldMessenger.of(context);
                        setState(() => _isWatering = true);
                        await _service.triggerQuickWatering(liters: 10);
                        if (!mounted) return;
                        setState(() => _isWatering = false);
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                                '💧 Watering 10 L started · Irrigation ON & saved to Firestore'),
                            backgroundColor: AppColors.freshGreen,
                          ),
                        );
                      },
                icon: _isWatering
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.water_drop, color: Colors.white),
                label: Text(
                  _isWatering ? 'Starting Irrigation...' : 'Water now · 10 L',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.freshGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
              ),

              const SizedBox(height: 10),
              const Center(
                child: Text(
                  'Simulated devices · live Firestore sync (no physical hardware)',
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDeviceCard({
    required String id,
    required String title,
    required String activeDesc,
    required String idleDesc,
    required IconData icon,
    required List<DeviceItem> devices,
  }) {
    final device = devices.firstWhere(
      (d) => d.id == id,
      orElse: () => DeviceItem(
          id: id, name: title, state: false, updatedAt: DateTime.now()),
    );
    final bool isSyncing = _syncingDevices.contains(id);
    final String timeStr = _formatTime(device.updatedAt);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: device.state
              ? AppColors.freshGreen.withOpacity(0.5)
              : Colors.black12,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: device.state
                  ? AppColors.softGreen
                  : Colors.black.withOpacity(0.04),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: device.state ? AppColors.freshGreen : AppColors.textMuted,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: device.state
                            ? AppColors.freshGreen
                            : Colors.black.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isSyncing ? 'SAVING...' : (device.state ? 'ON' : 'OFF'),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: device.state
                              ? Colors.white
                              : AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  device.state ? activeDesc : idleDesc,
                  style:
                      const TextStyle(color: AppColors.textMuted, fontSize: 11),
                ),
                const SizedBox(height: 3),
                Text(
                  'Saved to DB · $timeStr',
                  style: TextStyle(
                    color: AppColors.freshGreen.withOpacity(0.85),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: device.state,
            activeColor: AppColors.freshGreen,
            onChanged: (val) => _onToggleDevice(id, title, val),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    final s = local.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}
