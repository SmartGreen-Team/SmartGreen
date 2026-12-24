import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/greenhouse_models.dart';
import 'auth_service.dart';

class GreenhouseInfo {
  final String id;
  final String ownerId;
  final String name;
  final String mode; // 'manual' | 'auto'
  final bool awayMode;

  const GreenhouseInfo({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.mode,
    required this.awayMode,
  });

  factory GreenhouseInfo.fromMap(String id, Map<String, dynamic> map) {
    return GreenhouseInfo(
      id: id,
      ownerId: (map['ownerId'] as String?) ?? '',
      name: (map['name'] as String?) ?? 'My Greenhouse',
      mode: (map['mode'] as String?) ?? 'auto',
      awayMode: (map['awayMode'] as bool?) ?? false,
    );
  }
}

/// Data Layer for SmartGreen (Weeks 3–6)
/// Handles: M1 Owner Isolation, M2 Live Readings, M3 Device Control,
/// M4 Automatic Rules Engine, M5 Real-Time Alerts, M6 History, M7 Settings,
/// and Week 6 Resource Savings & Crop Profiles.
class GreenhouseService {
  static final GreenhouseService _instance = GreenhouseService._internal();
  factory GreenhouseService() => _instance;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _activeGreenhouseId;
  String? _activeUserId;
  GreenhouseInfo? _currentInfo;
  bool _isLoadingGreenhouse = false;

  // Deduplication tracking so alerts/rules don't spam repeatedly for same value
  final Map<String, double> _lastAlertedValues = {};

  // In-memory state cache (used for Optimistic UI + M8 Offline cache)
  late SensorReadings _currentReadings;
  late List<DeviceItem> _currentDevices;
  late List<AlertNotice> _currentAlerts;
  late List<HistoryEntry> _currentHistory;
  late GreenhouseSettings _currentSettings;
  late List<GreenhouseEvent> _currentEvents;

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  // Broadcast controllers
  final StreamController<GreenhouseInfo?> _infoController =
      StreamController<GreenhouseInfo?>.broadcast();
  final StreamController<SensorReadings> _readingsController =
      StreamController<SensorReadings>.broadcast();
  final StreamController<List<DeviceItem>> _devicesController =
      StreamController<List<DeviceItem>>.broadcast();
  final StreamController<List<AlertNotice>> _alertsController =
      StreamController<List<AlertNotice>>.broadcast();
  final StreamController<List<HistoryEntry>> _historyController =
      StreamController<List<HistoryEntry>>.broadcast();
  final StreamController<GreenhouseSettings> _settingsController =
      StreamController<GreenhouseSettings>.broadcast();
  final StreamController<List<GreenhouseEvent>> _eventsController =
      StreamController<List<GreenhouseEvent>>.broadcast();

  // M4 & M5 Live Notification Streams (heard globally on every screen!)
  final StreamController<AlertNotice> _liveAlertBannerController =
      StreamController<AlertNotice>.broadcast();
  final StreamController<String> _automationNoticeController =
      StreamController<String>.broadcast();

  GreenhouseService._internal() {
    _initializeDefaults();
  }

  String? get activeGreenhouseId => _activeGreenhouseId;
  GreenhouseInfo? get currentInfo => _currentInfo;
  GreenhouseSettings get currentSettings => _currentSettings;
  SensorReadings get currentReadings => _currentReadings;
  bool get isLoadingGreenhouse => _isLoadingGreenhouse;

  void _initializeDefaults() {
    _currentSettings = const GreenhouseSettings();
    _currentReadings = SensorReadings(
      temperature: 24.6,
      airHumidity: 68.0,
      soilMoisture: 64.0,
      lightKlx: 12.4,
      waterLevelLiters: 984.0,
      updatedAt: DateTime.now(),
    );

    _currentDevices = [
      DeviceItem(
        id: 'irrigation',
        name: 'Irrigation Pump',
        state: false,
        updatedAt: DateTime.now(),
      ),
      DeviceItem(
        id: 'ventilation',
        name: 'Roof Ventilation',
        state: false,
        updatedAt: DateTime.now(),
      ),
      DeviceItem(
        id: 'lighting',
        name: 'Grow Lighting',
        state: true,
        updatedAt: DateTime.now(),
      ),
    ];

    _currentAlerts = [
      AlertNotice(
        id: 'alert_1',
        type: 'critical',
        title: 'High Temperature Warning',
        message: 'Temperature reached 37.0°C (above max threshold 30°C)',
        value: 37.0,
        createdAt: DateTime.now().subtract(const Duration(minutes: 18)),
      ),
      AlertNotice(
        id: 'alert_2',
        type: 'warning',
        title: 'Low Soil Moisture',
        message: 'Soil moisture dropped to 28% in Bed 2',
        value: 28.0,
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
    ];

    final now = DateTime.now();
    _currentHistory = List.generate(7, (index) {
      final day = now.subtract(Duration(days: 6 - index));
      final temp = (index == 4) ? 45.2 : (23.5 + (index * 1.2) % 4.0);
      final moisture = (index == 4) ? 22.0 : (60.0 + (index * 2.0) % 8.0);
      return HistoryEntry(
        timestamp: day,
        temperature: temp,
        soilMoisture: moisture,
        airHumidity: 66.0,
      );
    });

    _currentEvents = [
      GreenhouseEvent(
        id: 'ev_1',
        device: 'irrigation',
        action: 'auto_on',
        userId: 'automation',
        litersUsed: 10.0,
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
    ];
  }

  /// M1 Isolation: loads ONLY the greenhouse where `ownerId == user.uid`
  Future<bool> bindUser(AppUser user) async {
    await clearUser();
    _activeUserId = user.uid;
    _isLoadingGreenhouse = true;
    _lastAlertedValues.clear();

    try {
      final query = await _firestore
          .collection('greenhouses')
          .where('ownerId', isEqualTo: user.uid)
          .limit(1)
          .get();

      if (query.docs.isEmpty) {
        _activeGreenhouseId = null;
        _currentInfo = null;
        _isLoadingGreenhouse = false;
        _infoController.add(null);
        return false;
      }

      final doc = query.docs.first;
      _activeGreenhouseId = doc.id;
      _currentInfo = GreenhouseInfo.fromMap(doc.id, doc.data());
      _isLoadingGreenhouse = false;
      _infoController.add(_currentInfo);

      _subscribeToGreenhouse(doc.id);
      return true;
    } catch (e) {
      debugPrint('Error finding user greenhouse: $e');
      _isLoadingGreenhouse = false;
      if (user.uid == 'alex_morgan') {
        _activeGreenhouseId = 'smartgreen_1';
        _currentInfo = const GreenhouseInfo(
          id: 'smartgreen_1',
          ownerId: 'alex_morgan',
          name: 'Atyrau Dacha Greenhouse',
          mode: 'auto',
          awayMode: false,
        );
        _infoController.add(_currentInfo);
        _subscribeToGreenhouse('smartgreen_1');
        return true;
      }
      _activeGreenhouseId = null;
      _currentInfo = null;
      _infoController.add(null);
      return false;
    }
  }

  Future<void> clearUser() async {
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
    _activeGreenhouseId = null;
    _activeUserId = null;
    _currentInfo = null;
    _lastAlertedValues.clear();
    _infoController.add(null);
  }

  void _subscribeToGreenhouse(String greenhouseId) {
    try {
      // 0. Greenhouse metadata (mode, awayMode, name)
      _subscriptions.add(
        _firestore
            .collection('greenhouses')
            .doc(greenhouseId)
            .snapshots()
            .listen(
          (doc) {
            if (doc.exists && doc.data() != null) {
              _currentInfo = GreenhouseInfo.fromMap(doc.id, doc.data()!);
              _infoController.add(_currentInfo);
              _evaluateAutomationRules();
            }
          },
          onError: (err) => debugPrint('Greenhouse meta stream note: $err'),
        ),
      );

      // 1. Live Sensor Readings (M2) -> triggers M4 Automation & M5 Alerts!
      _subscriptions.add(
        _firestore
            .collection('greenhouses')
            .doc(greenhouseId)
            .collection('readings')
            .doc('current')
            .snapshots()
            .listen(
          (doc) {
            if (doc.exists && doc.data() != null) {
              _currentReadings = SensorReadings.fromMap(doc.data()!);
              _readingsController.add(_currentReadings);
              _evaluateAutomationRules();
              _evaluateLiveAlerts();
            }
          },
          onError: (err) => debugPrint('Sensor stream fallback active: $err'),
        ),
      );

      // 2. Controllable Devices (M3)
      _subscriptions.add(
        _firestore
            .collection('greenhouses')
            .doc(greenhouseId)
            .collection('devices')
            .snapshots()
            .listen(
          (snapshot) {
            if (snapshot.docs.isNotEmpty) {
              final firestoreDevices = snapshot.docs
                  .map((doc) => DeviceItem.fromMap(doc.id, doc.data()))
                  .toList();

              for (final d in firestoreDevices) {
                final idx = _currentDevices.indexWhere((item) => item.id == d.id);
                if (idx != -1) {
                  _currentDevices[idx] = d;
                } else {
                  _currentDevices.add(d);
                }
              }
              _devicesController.add(List.from(_currentDevices));
            }
          },
          onError: (err) => debugPrint('Devices stream fallback active: $err'),
        ),
      );

      // 3. Alerts (M5)
      _subscriptions.add(
        _firestore
            .collection('greenhouses')
            .doc(greenhouseId)
            .collection('alerts')
            .snapshots()
            .listen(
          (snapshot) {
            if (snapshot.docs.isNotEmpty) {
              final loaded = snapshot.docs
                  .map((doc) => AlertNotice.fromMap(doc.id, doc.data()))
                  .toList();
              loaded.sort((a, b) => b.createdAt.compareTo(a.createdAt));
              _currentAlerts = loaded;
              _alertsController.add(List.from(_currentAlerts));
            }
          },
          onError: (err) => debugPrint('Alerts stream fallback active: $err'),
        ),
      );

      // 4. 7-Day History (M6)
      _subscriptions.add(
        _firestore
            .collection('greenhouses')
            .doc(greenhouseId)
            .collection('history')
            .orderBy('timestamp', descending: false)
            .snapshots()
            .listen(
          (snapshot) {
            if (snapshot.docs.isNotEmpty) {
              _currentHistory = snapshot.docs
                  .map((doc) => HistoryEntry.fromMap(doc.data()))
                  .toList();
              _historyController.add(List.from(_currentHistory));
            }
          },
          onError: (err) => debugPrint('History stream fallback active: $err'),
        ),
      );

      // 5. Settings (M7) -> immediately updates M4 Automation thresholds!
      _subscriptions.add(
        _firestore
            .collection('greenhouses')
            .doc(greenhouseId)
            .collection('settings')
            .doc('main')
            .snapshots()
            .listen(
          (doc) {
            if (doc.exists && doc.data() != null) {
              _currentSettings = GreenhouseSettings.fromMap(doc.data()!);
              _settingsController.add(_currentSettings);
              _evaluateAutomationRules();
              _evaluateLiveAlerts();
            }
          },
          onError: (err) => debugPrint('Settings stream note: $err'),
        ),
      );

      // 6. Events Log (Week 6 Resource Savings live calculation)
      _subscriptions.add(
        _firestore
            .collection('greenhouses')
            .doc(greenhouseId)
            .collection('events')
            .snapshots()
            .listen(
          (snapshot) {
            if (snapshot.docs.isNotEmpty) {
              final evs = snapshot.docs
                  .map((doc) => GreenhouseEvent.fromMap(doc.id, doc.data()))
                  .toList();
              evs.sort((a, b) => b.createdAt.compareTo(a.createdAt));
              _currentEvents = evs;
              _eventsController.add(List.from(_currentEvents));
            }
          },
          onError: (err) => debugPrint('Events stream note: $err'),
        ),
      );
    } catch (e) {
      debugPrint('GreenhouseService subscription notice: $e');
    }
  }

  /// M4 AUTOMATIC RULES ENGINE
  /// Evaluates live sensor values against current M7 settings whenever mode == 'auto'.
  Future<void> _evaluateAutomationRules() async {
    if (_activeGreenhouseId == null) return;
    if ((_currentInfo?.mode ?? 'auto') != 'auto') return;

    final readings = _currentReadings;
    final settings = _currentSettings;

    bool deviceState(String id) {
      final idx = _currentDevices.indexWhere((d) => d.id == id);
      return idx != -1 ? _currentDevices[idx].state : false;
    }

    // Rule 1: Soil Moisture < minSoilMoisture -> Irrigation ON (hysteresis +10% -> OFF)
    final bool irrigationOn = deviceState('irrigation');
    if (readings.soilMoisture < settings.minSoilMoisture && !irrigationOn) {
      await toggleDevice('irrigation', true, source: 'auto_rule');
      _automationNoticeController.add(
        '🤖 Auto Rule: Soil ${readings.soilMoisture.toStringAsFixed(0)}% < ${settings.minSoilMoisture.toStringAsFixed(0)}% → Irrigation turned ON',
      );
    } else if (readings.soilMoisture >= settings.minSoilMoisture + 10 && irrigationOn) {
      await toggleDevice('irrigation', false, source: 'auto_rule');
      _automationNoticeController.add(
        '🤖 Auto Rule: Soil healthy (${readings.soilMoisture.toStringAsFixed(0)}%) → Irrigation turned OFF',
      );
    }

    // Rule 2: Temperature > maxTemp -> Roof Ventilation ON (hysteresis -3°C -> OFF)
    final bool ventsOn = deviceState('ventilation');
    if (readings.temperature > settings.maxTemp && !ventsOn) {
      await toggleDevice('ventilation', true, source: 'auto_rule');
      _automationNoticeController.add(
        '🤖 Auto Rule: Temp ${settings.formatTemp(readings.temperature)} > ${settings.formatTemp(settings.maxTemp)} → Roof Vents OPENED',
      );
    } else if (readings.temperature <= settings.maxTemp - 3 && ventsOn) {
      await toggleDevice('ventilation', false, source: 'auto_rule');
      _automationNoticeController.add(
        '🤖 Auto Rule: Temp normal (${settings.formatTemp(readings.temperature)}) → Roof Vents CLOSED',
      );
    }

    // Rule 3: Light < minLight -> Grow Lighting ON
    final bool lightsOn = deviceState('lighting');
    if (readings.lightKlx < settings.minLight && !lightsOn) {
      await toggleDevice('lighting', true, source: 'auto_rule');
      _automationNoticeController.add(
        '🤖 Auto Rule: Light ${readings.lightKlx.toStringAsFixed(1)} klx < ${settings.minLight.toStringAsFixed(1)} klx → Grow Lights ON',
      );
    } else if (readings.lightKlx >= settings.minLight + 3 && lightsOn) {
      await toggleDevice('lighting', false, source: 'auto_rule');
    }
  }

  /// M5 LIVE ALERT ENGINE
  /// Detects EVERY out-of-range parameter, saves to Firestore `alerts/`, and emits global alert banner.
  Future<void> _evaluateLiveAlerts() async {
    if (_activeGreenhouseId == null) return;
    final r = _currentReadings;
    final s = _currentSettings;

    // 1. High Temperature Alert (e.g. 45°C defense step!)
    if (r.temperature > s.maxTemp) {
      if (_lastAlertedValues['temp'] != r.temperature) {
        _lastAlertedValues['temp'] = r.temperature;
        await _raiseAlert(
          id: 'live_temp_high',
          type: 'critical',
          title: 'Overheating: ${s.formatTemp(r.temperature)}!',
          message:
              'Air temperature reached ${s.formatTemp(r.temperature)} (above limit ${s.formatTemp(s.maxTemp)}). Open roof vents immediately.',
          value: r.temperature,
        );
      }
    } else {
      _lastAlertedValues.remove('temp');
    }

    // 2. Low Soil Moisture Alert (e.g. 20% defense step!)
    if (r.soilMoisture < s.minSoilMoisture) {
      if (_lastAlertedValues['soil'] != r.soilMoisture) {
        _lastAlertedValues['soil'] = r.soilMoisture;
        await _raiseAlert(
          id: 'live_soil_low',
          type: 'warning',
          title: 'Dry Soil: ${r.soilMoisture.toStringAsFixed(0)}%',
          message:
              'Soil moisture fell to ${r.soilMoisture.toStringAsFixed(0)}% (below minimum ${s.minSoilMoisture.toStringAsFixed(0)}%). Irrigation needed.',
          value: r.soilMoisture,
        );
      }
    } else {
      _lastAlertedValues.remove('soil');
    }

    // 3. High Air Humidity Alert
    if (r.airHumidity > s.maxHumidity) {
      if (_lastAlertedValues['humidity'] != r.airHumidity) {
        _lastAlertedValues['humidity'] = r.airHumidity;
        await _raiseAlert(
          id: 'live_humidity_high',
          type: 'warning',
          title: 'High Humidity: ${r.airHumidity.toStringAsFixed(0)}%',
          message:
              'Air humidity reached ${r.airHumidity.toStringAsFixed(0)}% (above limit ${s.maxHumidity.toStringAsFixed(0)}%). Ventilation recommended.',
          value: r.airHumidity,
        );
      }
    } else {
      _lastAlertedValues.remove('humidity');
    }

    // 4. Low Light Alert
    if (r.lightKlx < s.minLight) {
      if (_lastAlertedValues['light'] != r.lightKlx) {
        _lastAlertedValues['light'] = r.lightKlx;
        await _raiseAlert(
          id: 'live_light_low',
          type: 'info',
          title: 'Low Light: ${r.lightKlx.toStringAsFixed(1)} klx',
          message:
              'Light dropped to ${r.lightKlx.toStringAsFixed(1)} klx (below ${s.minLight.toStringAsFixed(1)} klx). Grow lights recommended.',
          value: r.lightKlx,
        );
      }
    } else {
      _lastAlertedValues.remove('light');
    }
  }

  Future<void> _raiseAlert({
    required String id,
    required String type,
    required String title,
    required String message,
    required double value,
  }) async {
    final now = DateTime.now();
    final alert = AlertNotice(
      id: id,
      type: type,
      title: title,
      message: message,
      value: value,
      createdAt: now,
    );

    // Update local list immediately & broadcast global in-app alert banner
    _currentAlerts.removeWhere((a) => a.id == id);
    _currentAlerts.insert(0, alert);
    _alertsController.add(List.from(_currentAlerts));
    _liveAlertBannerController.add(alert);

    final ghId = _activeGreenhouseId;
    if (ghId == null) return;
    try {
      await _firestore
          .collection('greenhouses')
          .doc(ghId)
          .collection('alerts')
          .doc(id)
          .set({
        'type': type,
        'title': title,
        'message': message,
        'value': value,
        'createdAt': now.toIso8601String(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  // Streams
  Stream<GreenhouseInfo?> getGreenhouseInfoStream() async* {
    yield _currentInfo;
    yield* _infoController.stream;
  }

  Stream<SensorReadings> getSensorReadingsStream() async* {
    yield _currentReadings;
    yield* _readingsController.stream;
  }

  Stream<List<DeviceItem>> getDevicesStream() async* {
    yield List.from(_currentDevices);
    yield* _devicesController.stream;
  }

  Stream<List<HistoryEntry>> getHistoryStream() async* {
    yield List.from(_currentHistory);
    yield* _historyController.stream;
  }

  Stream<List<AlertNotice>> getAlertsStream() async* {
    yield List.from(_currentAlerts);
    yield* _alertsController.stream;
  }

  Stream<GreenhouseSettings> getSettingsStream() async* {
    yield _currentSettings;
    yield* _settingsController.stream;
  }

  Stream<List<GreenhouseEvent>> getEventsStream() async* {
    yield List.from(_currentEvents);
    yield* _eventsController.stream;
  }

  Stream<AlertNotice> getLiveAlertBannerStream() =>
      _liveAlertBannerController.stream;

  Stream<String> getAutomationNoticeStream() =>
      _automationNoticeController.stream;

  /// Updates Away Mode in Firestore
  Future<bool> setAwayMode(bool enabled) async {
    final ghId = _activeGreenhouseId;
    if (_currentInfo != null) {
      _currentInfo = GreenhouseInfo(
        id: _currentInfo!.id,
        ownerId: _currentInfo!.ownerId,
        name: _currentInfo!.name,
        mode: enabled ? 'auto' : _currentInfo!.mode,
        awayMode: enabled,
      );
      _infoController.add(_currentInfo);
      if (enabled) _evaluateAutomationRules();
    }
    if (ghId == null) return false;
    try {
      await _firestore.collection('greenhouses').doc(ghId).set({
        'awayMode': enabled,
        if (enabled) 'mode': 'auto',
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('Away mode sync note: $e');
      return false;
    }
  }

  /// Updates Operating Mode ('manual' | 'auto') in Firestore & evaluates rules if auto
  Future<bool> setOperatingMode(String mode) async {
    final ghId = _activeGreenhouseId;
    if (_currentInfo != null) {
      _currentInfo = GreenhouseInfo(
        id: _currentInfo!.id,
        ownerId: _currentInfo!.ownerId,
        name: _currentInfo!.name,
        mode: mode,
        awayMode: _currentInfo!.awayMode,
      );
      _infoController.add(_currentInfo);
    }
    if (mode == 'auto') {
      await _evaluateAutomationRules();
    }
    if (ghId == null) return false;
    try {
      await _firestore.collection('greenhouses').doc(ghId).set({
        'mode': mode,
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('Mode sync note: $e');
      return false;
    }
  }

  /// M3 Control: toggles device state, persists to Firestore & logs event
  Future<bool> toggleDevice(
    String deviceId,
    bool newState, {
    String source = 'user',
  }) async {
    final ghId = _activeGreenhouseId;
    final now = DateTime.now();

    final index = _currentDevices.indexWhere((d) => d.id == deviceId);
    if (index != -1) {
      final existing = _currentDevices[index];
      _currentDevices[index] = DeviceItem(
        id: existing.id,
        name: existing.name,
        state: newState,
        updatedAt: now,
      );
      _devicesController.add(List.from(_currentDevices));
    }

    if (ghId == null) return false;

    try {
      await _firestore
          .collection('greenhouses')
          .doc(ghId)
          .collection('devices')
          .doc(deviceId)
          .set({
        'state': newState ? 'on' : 'off',
        'updatedAt': now.toIso8601String(),
      }, SetOptions(merge: true));

      await _firestore
          .collection('greenhouses')
          .doc(ghId)
          .collection('events')
          .add({
        'device': deviceId,
        'action': source == 'auto_rule'
            ? (newState ? 'auto_on' : 'auto_off')
            : (newState ? 'on' : 'off'),
        'userId': source == 'auto_rule' ? 'automation' : (_activeUserId ?? 'user'),
        'createdAt': now.toIso8601String(),
        'litersUsed': (deviceId == 'irrigation' && newState) ? 6.0 : 0.0,
      });

      return true;
    } catch (e) {
      debugPrint('Firestore device toggle sync note: $e');
      return false;
    }
  }

  /// Quick manual watering burst
  Future<bool> triggerQuickWatering({double liters = 10.0}) async {
    final ghId = _activeGreenhouseId;
    final now = DateTime.now();
    await toggleDevice('irrigation', true);

    _currentReadings = SensorReadings(
      temperature: _currentReadings.temperature,
      airHumidity: (_currentReadings.airHumidity + 2).clamp(0, 100),
      soilMoisture: (_currentReadings.soilMoisture + 6).clamp(0, 100),
      lightKlx: _currentReadings.lightKlx,
      waterLevelLiters: (_currentReadings.waterLevelLiters - liters).clamp(0, 5000),
      updatedAt: now,
    );
    _readingsController.add(_currentReadings);

    if (ghId == null) return false;
    try {
      await _firestore
          .collection('greenhouses')
          .doc(ghId)
          .collection('readings')
          .doc('current')
          .set(_currentReadings.toMap(), SetOptions(merge: true));

      await _firestore
          .collection('greenhouses')
          .doc(ghId)
          .collection('events')
          .add({
        'device': 'irrigation',
        'action': 'quick_water',
        'userId': _activeUserId ?? 'unknown',
        'createdAt': now.toIso8601String(),
        'litersUsed': liters,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// M7 Settings: saves validated settings to `settings/main` and IMMEDIATELY re-evaluates M4 rules!
  Future<bool> saveSettings(GreenhouseSettings newSettings) async {
    _currentSettings = newSettings;
    _settingsController.add(_currentSettings);

    // Immediately apply new thresholds to automation & alerts (Defense Step 4!)
    await _evaluateAutomationRules();
    await _evaluateLiveAlerts();

    final ghId = _activeGreenhouseId;
    if (ghId == null) return false;
    try {
      await _firestore
          .collection('greenhouses')
          .doc(ghId)
          .collection('settings')
          .doc('main')
          .set(newSettings.toMap(), SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('Settings save note: $e');
      return false;
    }
  }
}
