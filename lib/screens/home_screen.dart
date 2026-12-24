import 'package:flutter/material.dart';
import '../models/greenhouse_models.dart';
import '../services/auth_service.dart';
import '../services/connectivity_service.dart';
import '../services/greenhouse_service.dart';
import '../theme/app_colors.dart';

/// M2 Live Dashboard Screen (synced with M7 units/thresholds & M8 online/offline badge)
class HomeScreen extends StatefulWidget {
  final AppUser user;
  final VoidCallback onOpenAlerts;
  final VoidCallback onOpenControl;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenInsights;
  final VoidCallback onOpenSettings;

  const HomeScreen({
    super.key,
    required this.user,
    required this.onOpenAlerts,
    required this.onOpenControl,
    required this.onOpenHistory,
    required this.onOpenInsights,
    required this.onOpenSettings,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GreenhouseService _service = GreenhouseService();
  final ConnectivityService _connectivity = ConnectivityService();
  bool _isWateringLoading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: AppColors.creamBackground,
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.freshGreen,
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(Icons.eco, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 8),
            const Text(
              'SmartGreen',
              style: TextStyle(
                color: AppColors.primaryGreen,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 6),
            StreamBuilder<bool>(
              stream: _connectivity.onStatusChanged,
              initialData: _connectivity.isOnline,
              builder: (_, onlineSnap) {
                final online = onlineSnap.data ?? true;
                return Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: online ? AppColors.limeAccent : AppColors.criticalText,
                    shape: BoxShape.circle,
                  ),
                );
              },
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined,
                color: AppColors.primaryGreen),
            onPressed: widget.onOpenSettings,
          ),
          IconButton(
            tooltip: 'Alerts',
            icon: Stack(
              children: [
                const Icon(Icons.notifications_outlined,
                    color: AppColors.primaryGreen, size: 26),
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      color: AppColors.criticalText,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
            onPressed: widget.onOpenAlerts,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: StreamBuilder<GreenhouseSettings>(
        stream: _service.getSettingsStream(),
        builder: (context, settingsSnap) {
          final settings = settingsSnap.data ?? _service.currentSettings;

          return StreamBuilder<GreenhouseInfo?>(
            stream: _service.getGreenhouseInfoStream(),
            builder: (context, infoSnap) {
              final info = infoSnap.data;
              final bool awayMode = info?.awayMode ?? false;
              final String greenhouseName =
                  info?.name ?? 'Atyrau Dacha Greenhouse';

              return StreamBuilder<bool>(
                stream: _connectivity.onStatusChanged,
                initialData: _connectivity.isOnline,
                builder: (context, onlineSnap) {
                  final bool isOnline = onlineSnap.data ?? true;

                  return StreamBuilder<SensorReadings>(
                    stream: _service.getSensorReadingsStream(),
                    builder: (context, snapshot) {
                      final readings =
                          snapshot.data ?? _service.currentReadings;

                      final bool isOverheating =
                          readings.temperature > settings.maxTemp;
                      final bool isSoilDry =
                          readings.soilMoisture < settings.minSoilMoisture;
                      final bool isCritical = isOverheating;
                      final bool hasWarning = !isCritical && isSoilDry;

                      final double waterPercent =
                          ((readings.waterLevelLiters / 1200.0) * 100)
                              .clamp(0, 100);

                      return RefreshIndicator(
                        color: AppColors.freshGreen,
                        onRefresh: () async {
                          await _connectivity.checkNow();
                          setState(() {});
                        },
                        child: ListView(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 8),
                          children: [
                            // Location & Last Update row
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.circle,
                                      size: 7,
                                      color: isOnline
                                          ? AppColors.freshGreen
                                          : AppColors.warningText,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'MY DACHA / ${widget.user.location.toUpperCase()}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.6,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  'Updated ${_formatTimeWithSeconds(readings.updatedAt)}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),

                            // Greeting
                            Text(
                              'Good morning, ${widget.user.firstName}',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                            Text(
                              '$greenhouseName · Mode: ${(info?.mode ?? "auto").toUpperCase()}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),

                            const SizedBox(height: 14),

                            // Hero Status Card
                            InkWell(
                              onTap: isCritical || hasWarning
                                  ? widget.onOpenAlerts
                                  : widget.onOpenControl,
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: isCritical
                                      ? AppColors.criticalBackground
                                      : (hasWarning
                                          ? AppColors.warningBackground
                                          : AppColors.softGreen),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: isCritical
                                        ? AppColors.criticalText
                                            .withOpacity(0.35)
                                        : (hasWarning
                                            ? AppColors.warningText
                                                .withOpacity(0.35)
                                            : AppColors.freshGreen
                                                .withOpacity(0.25)),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.circle,
                                                size: 8,
                                                color: isCritical
                                                    ? AppColors.criticalText
                                                    : (hasWarning
                                                        ? AppColors.warningText
                                                        : AppColors.freshGreen),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                isCritical
                                                    ? 'CRITICAL · OVERHEATING'
                                                    : (hasWarning
                                                        ? 'NEEDS ATTENTION · DRY SOIL'
                                                        : 'ALL SYSTEMS HAPPY'),
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                  letterSpacing: 0.7,
                                                  color: isCritical
                                                      ? AppColors.criticalText
                                                      : (hasWarning
                                                          ? AppColors.warningText
                                                          : AppColors
                                                              .primaryGreen),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            isCritical
                                                ? 'A little too warm — open vents now!'
                                                : (hasWarning
                                                    ? 'Soil below ${settings.minSoilMoisture.toInt()}% — watering needed.'
                                                    : 'Everything is growing well.'),
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: isCritical
                                                  ? AppColors.criticalText
                                                  : AppColors.primaryGreen,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: isCritical
                                            ? AppColors.criticalText
                                            : (hasWarning
                                                ? AppColors.warningText
                                                : AppColors.primaryGreen),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Icon(
                                        isCritical
                                            ? Icons.warning_amber_rounded
                                            : (hasWarning
                                                ? Icons.water_drop
                                                : Icons.eco),
                                        color: AppColors.sunnyYellow,
                                        size: 28,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 18),

                            // Section header: LIVE vs OFFLINE (CACHED)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Your greenhouse, right now',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primaryGreen,
                                  ),
                                ),
                                Row(
                                  children: [
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        color: isOnline
                                            ? AppColors.freshGreen
                                            : AppColors.warningText,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      isOnline ? 'LIVE' : 'OFFLINE (CACHED)',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: isOnline
                                            ? AppColors.freshGreen
                                            : AppColors.warningText,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // 2x2 Live Sensor Grid
                            GridView.count(
                              crossAxisCount: 2,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: 1.32,
                              children: [
                                _buildTemperatureDarkCard(
                                  formattedTemp:
                                      settings.formatTemp(readings.temperature),
                                  isAlert: isOverheating,
                                  onTap: widget.onOpenHistory,
                                ),
                                _buildLightMetricCard(
                                  title: 'Humidity',
                                  value:
                                      '${readings.airHumidity.toStringAsFixed(0)} %',
                                  icon: Icons.water_drop_outlined,
                                  iconColor: Colors.blue,
                                  status: readings.airHumidity >
                                          settings.maxHumidity
                                      ? 'High'
                                      : 'Optimal',
                                  isAlert: readings.airHumidity >
                                      settings.maxHumidity,
                                  onTap: widget.onOpenHistory,
                                ),
                                _buildLightMetricCard(
                                  title: 'Soil moisture',
                                  value:
                                      '${readings.soilMoisture.toStringAsFixed(0)} %',
                                  icon: Icons.grass,
                                  iconColor: AppColors.freshGreen,
                                  status: isSoilDry ? 'Dry' : 'Good',
                                  isAlert: isSoilDry,
                                  onTap: widget.onOpenControl,
                                ),
                                _buildLightMetricCard(
                                  title: 'Light level',
                                  value:
                                      '${readings.lightKlx.toStringAsFixed(1)} klx',
                                  icon: Icons.wb_sunny_outlined,
                                  iconColor: AppColors.amberAccent,
                                  status: readings.lightKlx < settings.minLight
                                      ? 'Low'
                                      : 'Daylight',
                                  isAlert: readings.lightKlx < settings.minLight,
                                  onTap: widget.onOpenHistory,
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),

                            // Away mode toggle
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: Colors.black12),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: AppColors.softGreen,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Icon(
                                          awayMode
                                              ? Icons.flight_takeoff
                                              : Icons.home_outlined,
                                          color: AppColors.primaryGreen,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Away mode',
                                            style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14),
                                          ),
                                          Text(
                                            awayMode
                                                ? 'Automatic rules protecting crops'
                                                : 'Standard daily schedule',
                                            style: const TextStyle(
                                                color: AppColors.textMuted,
                                                fontSize: 11),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  Switch(
                                    value: awayMode,
                                    activeColor: AppColors.freshGreen,
                                    onChanged: (val) async {
                                      final messenger =
                                          ScaffoldMessenger.of(context);
                                      await _service.setAwayMode(val);
                                      messenger.hideCurrentSnackBar();
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            val
                                                ? '✈️ Away mode ON · Automatic rules active'
                                                : '🏠 Away mode OFF · Standard schedule',
                                          ),
                                          duration: const Duration(seconds: 2),
                                          backgroundColor:
                                              AppColors.primaryGreen,
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 12),

                            // Water tank card (respects L / gal unit!)
                            InkWell(
                              onTap: widget.onOpenInsights,
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: Colors.black12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Row(
                                          children: [
                                            Icon(Icons.water_drop_outlined,
                                                color: Colors.blue, size: 20),
                                            SizedBox(width: 8),
                                            Text(
                                              'Water tank',
                                              style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14),
                                            ),
                                          ],
                                        ),
                                        Row(
                                          children: [
                                            Text(
                                              '${waterPercent.toStringAsFixed(0)}%',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: AppColors.primaryGreen,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            const Icon(Icons.chevron_right,
                                                size: 18,
                                                color: AppColors.textMuted),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: waterPercent / 100.0,
                                        minHeight: 8,
                                        backgroundColor:
                                            Colors.blue.withOpacity(0.12),
                                        valueColor:
                                            const AlwaysStoppedAnimation<Color>(
                                                Colors.blue),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${settings.formatVolume(readings.waterLevelLiters)} of ${settings.formatVolume(1200)} capacity · Tap for Resource Savings',
                                      style: const TextStyle(
                                          color: AppColors.textMuted,
                                          fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 14),

                            ElevatedButton.icon(
                              onPressed: _isWateringLoading
                                  ? null
                                  : () async {
                                      final messenger =
                                          ScaffoldMessenger.of(context);
                                      setState(() => _isWateringLoading = true);
                                      await _service.triggerQuickWatering(
                                          liters: 10);
                                      if (!mounted) return;
                                      setState(
                                          () => _isWateringLoading = false);
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                              '💧 Quick watering started! ${settings.formatVolume(10)} dispersed & synced.'),
                                          backgroundColor: AppColors.freshGreen,
                                          duration: const Duration(seconds: 2),
                                        ),
                                      );
                                    },
                              icon: _isWateringLoading
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.water_drop,
                                      color: Colors.white),
                              label: Text(
                                _isWateringLoading
                                    ? 'Watering Beds...'
                                    : 'Water now · ${settings.formatVolume(10)}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.freshGreen,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                                elevation: 0,
                              ),
                            ),

                            const SizedBox(height: 12),
                          ],
                        ),
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildTemperatureDarkCard({
    required String formattedTemp,
    required bool isAlert,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isAlert ? AppColors.criticalText : AppColors.primaryGreen,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
                color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Temperature',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withOpacity(0.85),
                  ),
                ),
                Icon(
                  Icons.thermostat,
                  color: isAlert ? Colors.white : AppColors.sunnyYellow,
                  size: 20,
                ),
              ],
            ),
            Text(
              formattedTemp,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: isAlert ? Colors.white : AppColors.sunnyYellow,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    isAlert ? 'High!' : 'Normal',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                Icon(Icons.arrow_forward,
                    size: 13, color: Colors.white.withOpacity(0.75)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLightMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color iconColor,
    required String status,
    required bool isAlert,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isAlert ? AppColors.warningBackground : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isAlert
                ? AppColors.warningText.withOpacity(0.4)
                : Colors.black12,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isAlert ? AppColors.warningText : AppColors.textMuted,
                  ),
                ),
                Icon(icon, color: iconColor, size: 20),
              ],
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: isAlert ? AppColors.warningText : AppColors.primaryGreen,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: isAlert
                        ? AppColors.warningText.withOpacity(0.15)
                        : AppColors.softGreen,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isAlert
                          ? AppColors.warningText
                          : AppColors.freshGreen,
                    ),
                  ),
                ),
                const Icon(Icons.arrow_forward,
                    size: 13, color: AppColors.textMuted),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatTimeWithSeconds(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    final s = local.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}
