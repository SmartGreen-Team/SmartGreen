import 'package:flutter/material.dart';
import '../models/greenhouse_models.dart';
import '../services/greenhouse_service.dart';
import '../theme/app_colors.dart';

/// Plant Detail Screen + Agro-Intelligence Crop Preset applier (Week 6 track!)
class PlantDetailScreen extends StatefulWidget {
  final String title;
  final String subtitle;
  final int healthScore;
  final int harvestInDays;
  final String moisture;
  final String temp;
  final String status;
  final Color statusColor;

  const PlantDetailScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.healthScore,
    required this.harvestInDays,
    required this.moisture,
    required this.temp,
    required this.status,
    required this.statusColor,
  });

  @override
  State<PlantDetailScreen> createState() => _PlantDetailScreenState();
}

class _PlantDetailScreenState extends State<PlantDetailScreen> {
  final GreenhouseService _service = GreenhouseService();
  bool _isWatering = false;
  bool _isApplyingPreset = false;

  double get _presetMaxTemp {
    final t = widget.title.toLowerCase();
    if (t.contains('basil')) return 27.0;
    if (t.contains('roma')) return 29.0;
    return 30.0;
  }

  double get _presetMinSoil {
    final t = widget.title.toLowerCase();
    if (t.contains('basil')) return 45.0;
    if (t.contains('roma')) return 40.0;
    return 35.0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: AppColors.creamBackground,
        elevation: 0,
        title: Text(
          widget.title,
          style: const TextStyle(
            color: AppColors.primaryGreen,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.primaryGreen,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.eco, color: AppColors.sunnyYellow, size: 34),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.subtitle,
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Status: ${widget.status}',
                          style: TextStyle(
                            color: widget.statusColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          const Text(
            'Bed Telemetry & Crop Profile',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.primaryGreen,
            ),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _buildDetailTile('Health Score', '${widget.healthScore}%',
                    Icons.favorite, Colors.redAccent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildDetailTile('Harvest In',
                    '${widget.harvestInDays} days', Icons.calendar_today, AppColors.amberAccent),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildDetailTile('Soil Moisture', widget.moisture,
                    Icons.water_drop, Colors.blue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildDetailTile(
                    'Bed Temp', widget.temp, Icons.thermostat, Colors.orange),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Agro-intelligence Crop Preset card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.black12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.auto_awesome,
                        color: AppColors.freshGreen, size: 18),
                    SizedBox(width: 8),
                    Text(
                      'Agro-Intelligence Crop Preset',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '• Max Temperature Limit: ${_presetMaxTemp.toInt()} °C\n'
                  '• Auto-Water Trigger: Soil < ${_presetMinSoil.toInt()}%\n'
                  '• Applying this preset updates settings/main & M4 automation immediately.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textDark,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _isApplyingPreset
                        ? null
                        : () async {
                            final messenger = ScaffoldMessenger.of(context);
                            setState(() => _isApplyingPreset = true);
                            final cur = _service.currentSettings;
                            await _service.saveSettings(
                              GreenhouseSettings(
                                maxTemp: _presetMaxTemp,
                                minSoilMoisture: _presetMinSoil,
                                maxHumidity: cur.maxHumidity,
                                minLight: cur.minLight,
                                wateringSchedule: cur.wateringSchedule,
                                isCelsius: cur.isCelsius,
                                isLiters: cur.isLiters,
                              ),
                            );
                            if (!mounted) return;
                            setState(() => _isApplyingPreset = false);
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  '🌿 Applied ${widget.title} preset: Max ${_presetMaxTemp.toInt()}°C, Min Soil ${_presetMinSoil.toInt()}%',
                                ),
                                backgroundColor: AppColors.primaryGreen,
                              ),
                            );
                          },
                    icon: const Icon(Icons.tune, color: AppColors.primaryGreen),
                    label: Text(
                      _isApplyingPreset
                          ? 'Applying Preset...'
                          : 'Apply ${widget.title} Preset to Automation',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryGreen,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.primaryGreen),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          ElevatedButton.icon(
            onPressed: _isWatering
                ? null
                : () async {
                    final messenger = ScaffoldMessenger.of(context);
                    setState(() => _isWatering = true);
                    await _service.triggerQuickWatering(liters: 5);
                    if (!mounted) return;
                    setState(() => _isWatering = false);
                    messenger.showSnackBar(
                      SnackBar(
                        content:
                            Text('💧 Watered ${widget.title} (5L dispersed)'),
                        backgroundColor: AppColors.freshGreen,
                      ),
                    );
                  },
            icon: const Icon(Icons.water_drop, color: Colors.white),
            label: Text(
              _isWatering ? 'Watering Bed...' : 'Water This Bed Now (5L)',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.freshGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailTile(
      String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(label,
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.primaryGreen,
            ),
          ),
        ],
      ),
    );
  }
}
