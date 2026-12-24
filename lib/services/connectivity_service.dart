import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// M8 Failure Handling — Cross-platform real-time connectivity monitor.
/// Periodically checks reachability to Cloud Firestore and notifies UI immediately
/// when internet is lost or automatically restored.
class ConnectivityService {
  static final ConnectivityService _instance = ConnectivityService._internal();
  factory ConnectivityService() => _instance;

  static const String _probeUrl =
      'https://firestore.googleapis.com/v1/projects/smartgreen-b9cbe/databases/(default)/documents/greenhouses/smartgreen_1';

  bool _isOnline = true;
  bool _manualOfflineSimulation = false;
  Timer? _timer;

  final StreamController<bool> _onlineController =
      StreamController<bool>.broadcast();

  ConnectivityService._internal() {
    startMonitoring();
  }

  bool get isOnline => _manualOfflineSimulation ? false : _isOnline;
  bool get isManualOfflineSimulated => _manualOfflineSimulation;

  Stream<bool> get onStatusChanged async* {
    yield isOnline;
    yield* _onlineController.stream;
  }

  void startMonitoring() {
    _timer?.cancel();
    checkNow();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      checkNow();
    });
  }

  /// Allows testing offline/recovery flow even if the machine stays on Zoom
  void setSimulatedOffline(bool offline) {
    _manualOfflineSimulation = offline;
    _onlineController.add(isOnline);
  }

  /// Active reachability probe — detects real Wi-Fi/internet loss & automatic recovery
  Future<bool> checkNow() async {
    if (_manualOfflineSimulation) {
      _onlineController.add(false);
      return false;
    }

    try {
      final response = await http
          .get(Uri.parse(_probeUrl))
          .timeout(const Duration(seconds: 3));
      final bool reachable = response.statusCode >= 200 && response.statusCode < 500;
      if (_isOnline != reachable) {
        _isOnline = reachable;
        _onlineController.add(_isOnline);
      }
      return _isOnline;
    } catch (e) {
      debugPrint('Connectivity probe detected offline state: $e');
      if (_isOnline != false) {
        _isOnline = false;
        _onlineController.add(false);
      }
      return false;
    }
  }
}
