class SensorReadings {
  final double temperature;
  final double airHumidity;
  final double soilMoisture;
  final double lightKlx;
  final double waterLevelLiters;
  final DateTime updatedAt;

  SensorReadings({
    required this.temperature,
    required this.airHumidity,
    required this.soilMoisture,
    required this.lightKlx,
    required this.waterLevelLiters,
    required this.updatedAt,
  });

  factory SensorReadings.fromMap(Map<String, dynamic> map) {
    return SensorReadings(
      temperature: (map['temperature'] as num?)?.toDouble() ?? 24.6,
      airHumidity: (map['airHumidity'] as num?)?.toDouble() ?? 68.0,
      soilMoisture: (map['soilMoisture'] as num?)?.toDouble() ?? 64.0,
      lightKlx: (map['light'] as num?)?.toDouble() ?? 12.4,
      waterLevelLiters: (map['waterLevel'] as num?)?.toDouble() ?? 984.0,
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'temperature': temperature,
      'airHumidity': airHumidity,
      'soilMoisture': soilMoisture,
      'light': lightKlx,
      'waterLevel': waterLevelLiters,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }
}

class DeviceItem {
  final String id;
  final String name;
  final bool state;
  final DateTime updatedAt;

  DeviceItem({
    required this.id,
    required this.name,
    required this.state,
    required this.updatedAt,
  });

  factory DeviceItem.fromMap(String id, Map<String, dynamic> map) {
    final rawState = map['state'];
    final bool isStateOn = rawState is bool
        ? rawState
        : (rawState?.toString().toLowerCase() == 'on');

    return DeviceItem(
      id: id,
      name: map['name'] ?? id,
      state: isStateOn,
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class HistoryEntry {
  final DateTime timestamp;
  final double temperature;
  final double soilMoisture;
  final double airHumidity;

  HistoryEntry({
    required this.timestamp,
    required this.temperature,
    required this.soilMoisture,
    required this.airHumidity,
  });

  factory HistoryEntry.fromMap(Map<String, dynamic> map) {
    return HistoryEntry(
      timestamp: map['timestamp'] != null
          ? DateTime.tryParse(map['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
      temperature: (map['temperature'] as num?)?.toDouble() ?? 24.0,
      soilMoisture: (map['soilMoisture'] as num?)?.toDouble() ?? 60.0,
      airHumidity: (map['airHumidity'] as num?)?.toDouble() ?? 65.0,
    );
  }
}

class AlertNotice {
  final String id;
  final String type; // 'critical', 'warning', 'info'
  final String title;
  final String message;
  final double value;
  final DateTime createdAt;

  AlertNotice({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.value,
    required this.createdAt,
  });

  factory AlertNotice.fromMap(String id, Map<String, dynamic> map) {
    return AlertNotice(
      id: id,
      type: map['type'] ?? 'info',
      title: map['title'] ?? 'Greenhouse alert',
      message: map['message'] ?? '',
      value: (map['value'] as num?)?.toDouble() ?? 0.0,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

/// M7 Settings model (synced with `settings/main` and used live by M4 automation!)
class GreenhouseSettings {
  final double maxTemp;
  final double minSoilMoisture;
  final double maxHumidity;
  final double minLight;
  final String wateringSchedule; // 'auto', 'morning', 'evening', 'both'
  final bool isCelsius;
  final bool isLiters;

  const GreenhouseSettings({
    this.maxTemp = 30.0,
    this.minSoilMoisture = 35.0,
    this.maxHumidity = 80.0,
    this.minLight = 5.0,
    this.wateringSchedule = 'auto',
    this.isCelsius = true,
    this.isLiters = true,
  });

  factory GreenhouseSettings.fromMap(Map<String, dynamic> map) {
    final unitStr = (map['units'] ?? 'celsius').toString().toLowerCase();
    final volStr = (map['volumeUnits'] ?? 'liters').toString().toLowerCase();
    return GreenhouseSettings(
      maxTemp: ((map['maxTemp'] as num?)?.toDouble() ?? 30.0).clamp(5.0, 50.0),
      minSoilMoisture:
          ((map['minSoilMoisture'] as num?)?.toDouble() ?? 35.0).clamp(0.0, 100.0),
      maxHumidity:
          ((map['maxHumidity'] as num?)?.toDouble() ?? 80.0).clamp(20.0, 100.0),
      minLight: ((map['minLight'] as num?)?.toDouble() ?? 5.0).clamp(0.0, 100.0),
      wateringSchedule: (map['wateringSchedule'] as String?) ?? 'auto',
      isCelsius: !unitStr.startsWith('f'),
      isLiters: !volStr.startsWith('g'),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'maxTemp': maxTemp,
      'minSoilMoisture': minSoilMoisture,
      'maxHumidity': maxHumidity,
      'minLight': minLight,
      'wateringSchedule': wateringSchedule,
      'units': isCelsius ? 'celsius' : 'fahrenheit',
      'volumeUnits': isLiters ? 'liters' : 'gallons',
      'updatedAt': DateTime.now().toIso8601String(),
    };
  }

  String formatTemp(double tempC) {
    if (isCelsius) return '${tempC.toStringAsFixed(1)} °C';
    final f = (tempC * 9 / 5) + 32;
    return '${f.toStringAsFixed(1)} °F';
  }

  String formatVolume(double liters) {
    if (isLiters) return '${liters.toStringAsFixed(0)} L';
    final gal = liters * 0.264172;
    return '${gal.toStringAsFixed(1)} gal';
  }
}

/// Activity event log model (used by Week 6 Resource Savings analytics!)
class GreenhouseEvent {
  final String id;
  final String device;
  final String action;
  final String userId;
  final double litersUsed;
  final DateTime createdAt;

  const GreenhouseEvent({
    required this.id,
    required this.device,
    required this.action,
    required this.userId,
    required this.litersUsed,
    required this.createdAt,
  });

  factory GreenhouseEvent.fromMap(String id, Map<String, dynamic> map) {
    return GreenhouseEvent(
      id: id,
      device: (map['device'] as String?) ?? 'system',
      action: (map['action'] as String?) ?? 'update',
      userId: (map['userId'] as String?) ?? 'system',
      litersUsed: (map['litersUsed'] as num?)?.toDouble() ?? 0.0,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
