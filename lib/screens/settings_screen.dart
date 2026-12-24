import 'package:flutter/material.dart';
import '../models/greenhouse_models.dart';
import '../services/auth_service.dart';
import '../services/connectivity_service.dart';
import '../services/greenhouse_service.dart';
import '../theme/app_colors.dart';
import 'no_connection_screen.dart';

/// M7 Settings & Thresholds Screen (Week 5: strict validation rejecting -50%, schedule, units, instant M4 sync)
class SettingsScreen extends StatefulWidget {
  final AppUser? user;
  final VoidCallback? onLogout;

  const SettingsScreen({super.key, this.user, this.onLogout});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final GreenhouseService _service = GreenhouseService();
  final ConnectivityService _connectivity = ConnectivityService();

  late TextEditingController _maxTempCtrl;
  late TextEditingController _minSoilCtrl;
  late TextEditingController _maxHumidityCtrl;
  late TextEditingController _minLightCtrl;

  late String _wateringSchedule;
  late bool _isCelsius;
  late bool _isLiters;

  String? _validationError;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final s = _service.currentSettings;
    _maxTempCtrl = TextEditingController(text: s.maxTemp.toStringAsFixed(0));
    _minSoilCtrl =
        TextEditingController(text: s.minSoilMoisture.toStringAsFixed(0));
    _maxHumidityCtrl =
        TextEditingController(text: s.maxHumidity.toStringAsFixed(0));
    _minLightCtrl = TextEditingController(text: s.minLight.toStringAsFixed(0));
    _wateringSchedule = s.wateringSchedule;
    _isCelsius = s.isCelsius;
    _isLiters = s.isLiters;
  }

  @override
  void dispose() {
    _maxTempCtrl.dispose();
    _minSoilCtrl.dispose();
    _maxHumidityCtrl.dispose();
    _minLightCtrl.dispose();
    super.dispose();
  }

  Future<void> _validateAndSave() async {
    final messenger = ScaffoldMessenger.of(context);
    final double? maxTemp = double.tryParse(_maxTempCtrl.text.trim());
    final double? minSoil = double.tryParse(_minSoilCtrl.text.trim());
    final double? maxHum = double.tryParse(_maxHumidityCtrl.text.trim());
    final double? minLight = double.tryParse(_minLightCtrl.text.trim());

    // Strict stress-test validation (rejects -50%, 150%, non-numbers, etc.)
    if (maxTemp == null || maxTemp < 5 || maxTemp > 50) {
      setState(() {
        _validationError =
            'That would freeze or cook the tomatoes! Max temperature must be between 5 °C and 50 °C. Your previous settings are safe.';
      });
      return;
    }
    if (minSoil == null || minSoil < 0 || minSoil > 100) {
      setState(() {
        _validationError =
            'Invalid soil moisture threshold ($minSoil%). Use a value between 0% and 100%. Your previous settings are safe.';
      });
      return;
    }
    if (maxHum == null || maxHum < 20 || maxHum > 100) {
      setState(() {
        _validationError =
            'Invalid humidity limit. Use a value between 20% and 100%. Your previous settings are safe.';
      });
      return;
    }
    if (minLight == null || minLight < 0 || minLight > 100) {
      setState(() {
        _validationError =
            'Invalid light threshold. Use a value between 0 and 100 klx. Your previous settings are safe.';
      });
      return;
    }

    setState(() {
      _validationError = null;
      _isSaving = true;
    });

    final updated = GreenhouseSettings(
      maxTemp: maxTemp,
      minSoilMoisture: minSoil,
      maxHumidity: maxHum,
      minLight: minLight,
      wateringSchedule: _wateringSchedule,
      isCelsius: _isCelsius,
      isLiters: _isLiters,
    );

    await _service.saveSettings(updated);
    if (!mounted) return;
    setState(() => _isSaving = false);

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '✅ Preferences saved & applied to Automation! Max ${maxTemp.toInt()}°C · Min Soil ${minSoil.toInt()}%',
        ),
        backgroundColor: AppColors.freshGreen,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isOfflineSim = _connectivity.isManualOfflineSimulated;

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: AppColors.creamBackground,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Just the way you grow',
              style: TextStyle(
                color: AppColors.primaryGreen,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Your thresholds guide automatic care.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        children: [
          // Profile card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.black12),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.primaryGreen,
                  radius: 24,
                  child: Text(
                    widget.user?.initials ?? 'AM',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.user?.name ?? 'Alex Morgan',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    Text(
                      '${widget.user?.email ?? "alex.morgan@dacha.kz"} · ${widget.user?.location ?? "Atyrau"}',
                      style: const TextStyle(
                          color: AppColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Friendly Figma Invalid Threshold Error Card (matches Week 2 Slide 9!)
          if (_validationError != null) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.criticalBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.criticalText, width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.ac_unit_rounded,
                          color: AppColors.criticalText, size: 22),
                      SizedBox(width: 8),
                      Text(
                        'That would freeze the tomatoes!',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: AppColors.criticalText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _validationError!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textDark,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        final s = _service.currentSettings;
                        setState(() {
                          _maxTempCtrl.text = s.maxTemp.toStringAsFixed(0);
                          _minSoilCtrl.text =
                              s.minSoilMoisture.toStringAsFixed(0);
                          _maxHumidityCtrl.text =
                              s.maxHumidity.toStringAsFixed(0);
                          _minLightCtrl.text = s.minLight.toStringAsFixed(0);
                          _validationError = null;
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.freshGreen,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text(
                        "Let's restore safe thresholds",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          const Text(
            'Automation Thresholds (M7 Settings)',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.primaryGreen,
            ),
          ),
          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.black12),
            ),
            child: Column(
              children: [
                _buildThresholdRow(
                  label: 'High temperature (5–50)',
                  unit: '°C',
                  controller: _maxTempCtrl,
                ),
                const Divider(height: 20),
                _buildThresholdRow(
                  label: 'Low soil moisture (0–100)',
                  unit: '%',
                  controller: _minSoilCtrl,
                ),
                const Divider(height: 20),
                _buildThresholdRow(
                  label: 'High humidity (20–100)',
                  unit: '%',
                  controller: _maxHumidityCtrl,
                ),
                const Divider(height: 20),
                _buildThresholdRow(
                  label: 'Low light (0–100)',
                  unit: 'klx',
                  controller: _minLightCtrl,
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          const Text(
            'Watering Schedule & Units',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.primaryGreen,
            ),
          ),
          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.black12),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Watering Schedule',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    DropdownButton<String>(
                      value: _wateringSchedule,
                      underline: const SizedBox(),
                      items: const [
                        DropdownMenuItem(value: 'auto', child: Text('Smart Auto')),
                        DropdownMenuItem(
                            value: 'morning', child: Text('Morning 07:00')),
                        DropdownMenuItem(
                            value: 'evening', child: Text('Evening 18:00')),
                        DropdownMenuItem(
                            value: 'both', child: Text('07:00 & 18:00')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _wateringSchedule = v);
                      },
                    ),
                  ],
                ),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Temperature Units',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    Row(
                      children: [
                        Text(_isCelsius ? 'Celsius (°C)' : 'Fahrenheit (°F)',
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 12)),
                        const SizedBox(width: 6),
                        Switch(
                          value: _isCelsius,
                          activeColor: AppColors.freshGreen,
                          onChanged: (val) => setState(() => _isCelsius = val),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Water Volume Units',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    Row(
                      children: [
                        Text(_isLiters ? 'Liters (L)' : 'Gallons (gal)',
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 12)),
                        const SizedBox(width: 6),
                        Switch(
                          value: _isLiters,
                          activeColor: AppColors.freshGreen,
                          onChanged: (val) => setState(() => _isLiters = val),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          ElevatedButton.icon(
            onPressed: _isSaving ? null : _validateAndSave,
            icon: _isSaving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.check, color: Colors.white),
            label: Text(
              _isSaving ? 'Saving...' : 'Save Preferences',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.freshGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),

          const SizedBox(height: 14),

          // M8 Failure handling simulation switch (handy when staying on Zoom!)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.warningText.withOpacity(0.4)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Simulate Offline Mode (M8)',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13)),
                      Text('Test no-internet banner without leaving Zoom',
                          style: TextStyle(
                              color: AppColors.textMuted, fontSize: 11)),
                    ],
                  ),
                ),
                Switch(
                  value: isOfflineSim,
                  activeColor: AppColors.warningText,
                  onChanged: (val) {
                    setState(() => _connectivity.setSimulatedOffline(val));
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          OutlinedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NoConnectionScreen()),
              );
            },
            icon: const Icon(Icons.wifi_off_outlined,
                color: AppColors.warningText),
            label: const Text(
              'Open Offline Screen (M8)',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: AppColors.warningText),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.warningText),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),

          if (widget.onLogout != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: widget.onLogout,
              icon: const Icon(Icons.logout, color: AppColors.criticalText),
              label: const Text(
                'Sign Out (M1 Login)',
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: AppColors.criticalText),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.criticalText),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],

          const SizedBox(height: 16),
          const Center(
            child: Text(
              'Connected to Firestore · smartgreen-b9cbe (settings/main)',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThresholdRow({
    required String label,
    required String unit,
    required TextEditingController controller,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
        SizedBox(
          width: 78,
          child: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(
                signed: true, decimal: true),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.primaryGreen,
              fontSize: 14,
            ),
            decoration: InputDecoration(
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              filled: true,
              fillColor: AppColors.creamBackground,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 26,
          child: Text(
            unit,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.textMuted,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}
