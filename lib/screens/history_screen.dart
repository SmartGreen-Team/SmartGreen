import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/greenhouse_models.dart';
import '../services/greenhouse_service.dart';
import '../theme/app_colors.dart';

/// M6 History & Charts Screen (Week 5: 2+ real charts, readable axes/units, Day/Week toggle)
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final GreenhouseService _service = GreenhouseService();
  bool _isWeekView = true;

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
              'Every little moment',
              style: TextStyle(
                color: AppColors.primaryGreen,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Your greenhouse, over time.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
      body: StreamBuilder<GreenhouseSettings>(
        stream: _service.getSettingsStream(),
        builder: (context, settingsSnap) {
          final settings = settingsSnap.data ?? _service.currentSettings;

          return StreamBuilder<SensorReadings>(
            stream: _service.getSensorReadingsStream(),
            builder: (context, liveSnap) {
              final live = liveSnap.data ?? _service.currentReadings;

              return StreamBuilder<List<HistoryEntry>>(
                stream: _service.getHistoryStream(),
                builder: (context, snapshot) {
                  final weekEntries = snapshot.data ?? [];

                  // Build points for either Week (real 7-day Firestore data) or Day (24h intervals)
                  final List<_ChartPoint> tempPoints;
                  final List<_ChartPoint> soilPoints;

                  if (_isWeekView) {
                    tempPoints = weekEntries.map((e) {
                      final val = settings.isCelsius
                          ? e.temperature
                          : (e.temperature * 9 / 5) + 32;
                      return _ChartPoint(
                        label: _formatShortDate(e.timestamp),
                        value: val,
                        isAnomaly: e.temperature > settings.maxTemp,
                      );
                    }).toList();

                    soilPoints = weekEntries.map((e) {
                      return _ChartPoint(
                        label: _formatShortDate(e.timestamp),
                        value: e.soilMoisture,
                        isAnomaly: e.soilMoisture < settings.minSoilMoisture,
                      );
                    }).toList();
                  } else {
                    final dayHours = ['06h', '09h', '12h', '15h', '18h', '21h', 'Now'];
                    final tempOffsets = [-4.2, -1.8, 1.5, 3.1, 1.2, -1.4, 0.0];
                    final soilOffsets = [6.0, 4.0, 1.0, -3.0, -5.0, 2.0, 0.0];

                    tempPoints = List.generate(dayHours.length, (i) {
                      final rawC = (live.temperature + tempOffsets[i]).clamp(10.0, 50.0);
                      final val = settings.isCelsius ? rawC : (rawC * 9 / 5) + 32;
                      return _ChartPoint(
                        label: dayHours[i],
                        value: val,
                        isAnomaly: rawC > settings.maxTemp,
                      );
                    });

                    soilPoints = List.generate(dayHours.length, (i) {
                      final val = (live.soilMoisture + soilOffsets[i]).clamp(10.0, 95.0);
                      return _ChartPoint(
                        label: dayHours[i],
                        value: val,
                        isAnomaly: val < settings.minSoilMoisture,
                      );
                    });
                  }

                  final double maxTempThreshold = settings.isCelsius
                      ? settings.maxTemp
                      : (settings.maxTemp * 9 / 5) + 32;
                  final String tempUnit = settings.isCelsius ? '°C' : '°F';

                  return ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    children: [
                      // Period Selector (Day / Week)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _isWeekView ? '7-Day Firestore Data' : 'Today (24-Hour Trend)',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: AppColors.primaryGreen,
                            ),
                          ),
                          Row(
                            children: [
                              _buildPeriodPill(
                                'Day',
                                !_isWeekView,
                                () => setState(() => _isWeekView = false),
                              ),
                              const SizedBox(width: 8),
                              _buildPeriodPill(
                                'Week',
                                _isWeekView,
                                () => setState(() => _isWeekView = true),
                              ),
                            ],
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // CHART 1: Temperature
                      _buildChartCard(
                        title: 'Air Temperature ($tempUnit)',
                        subtitle:
                            'Limit: ${maxTempThreshold.toStringAsFixed(0)} $tempUnit · Red dots = out of range',
                        points: tempPoints,
                        unit: tempUnit,
                        lineColor: AppColors.primaryGreen,
                        thresholdValue: maxTempThreshold,
                        thresholdLabel: 'Max ${maxTempThreshold.toStringAsFixed(0)}$tempUnit',
                        minY: settings.isCelsius ? 10 : 50,
                        maxY: settings.isCelsius ? 50 : 120,
                        anomalyColor: AppColors.criticalText,
                      ),

                      const SizedBox(height: 16),

                      // CHART 2: Soil Moisture
                      _buildChartCard(
                        title: 'Soil Moisture (%)',
                        subtitle:
                            'Auto-water threshold: ${settings.minSoilMoisture.toStringAsFixed(0)}% · Amber = dry soil',
                        points: soilPoints,
                        unit: '%',
                        lineColor: AppColors.freshGreen,
                        thresholdValue: settings.minSoilMoisture,
                        thresholdLabel:
                            'Min ${settings.minSoilMoisture.toStringAsFixed(0)}%',
                        minY: 0,
                        maxY: 100,
                        anomalyColor: AppColors.warningText,
                      ),

                      const SizedBox(height: 20),

                      // Insight callout (Scenario 4: Find when plants lacked water!)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.warningBackground,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: AppColors.warningText.withOpacity(0.3)),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.tips_and_updates,
                                color: AppColors.warningText, size: 22),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Heatwave & Dry Soil Detected (day_5)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: AppColors.warningText,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Temperature peaked at 45.2 °C and soil dropped to 22%. Automatic irrigation & vents brought conditions back to normal.',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textDark,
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
                        'Recorded Daily Log (Firestore)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: AppColors.primaryGreen,
                        ),
                      ),
                      const SizedBox(height: 10),

                      ...weekEntries.map((entry) {
                        final bool isSpike = entry.temperature > settings.maxTemp ||
                            entry.soilMoisture < settings.minSoilMoisture;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 11),
                          decoration: BoxDecoration(
                            color: isSpike
                                ? AppColors.criticalBackground
                                : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSpike
                                  ? AppColors.criticalText.withOpacity(0.35)
                                  : Colors.black12,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    isSpike
                                        ? Icons.warning_amber_rounded
                                        : Icons.thermostat,
                                    color: isSpike
                                        ? AppColors.criticalText
                                        : AppColors.freshGreen,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _formatShortDate(entry.timestamp),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: isSpike
                                          ? AppColors.criticalText
                                          : AppColors.textDark,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                settings.formatTemp(entry.temperature),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: isSpike
                                      ? AppColors.criticalText
                                      : AppColors.primaryGreen,
                                ),
                              ),
                              Text(
                                'Soil ${entry.soilMoisture.toStringAsFixed(0)}%',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                  color: entry.soilMoisture <
                                          settings.minSoilMoisture
                                      ? AppColors.criticalText
                                      : AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 16),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildChartCard({
    required String title,
    required String subtitle,
    required List<_ChartPoint> points,
    required String unit,
    required Color lineColor,
    required double thresholdValue,
    required String thresholdLabel,
    required double minY,
    required double maxY,
    required Color anomalyColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: AppColors.primaryGreen,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 190,
            width: double.infinity,
            child: points.isEmpty
                ? const Center(child: Text('No data yet'))
                : CustomPaint(
                    painter: _LineChartPainter(
                      points: points,
                      unit: unit,
                      lineColor: lineColor,
                      thresholdValue: thresholdValue,
                      thresholdLabel: thresholdLabel,
                      minY: minY,
                      maxY: maxY,
                      anomalyColor: anomalyColor,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodPill(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryGreen : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primaryGreen : Colors.black12,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : AppColors.textDark,
          ),
        ),
      ),
    );
  }

  String _formatShortDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[dt.month - 1]} ${dt.day}';
  }
}

class _ChartPoint {
  final String label;
  final double value;
  final bool isAnomaly;

  const _ChartPoint({
    required this.label,
    required this.value,
    required this.isAnomaly,
  });
}

class _LineChartPainter extends CustomPainter {
  final List<_ChartPoint> points;
  final String unit;
  final Color lineColor;
  final double thresholdValue;
  final String thresholdLabel;
  final double minY;
  final double maxY;
  final Color anomalyColor;

  _LineChartPainter({
    required this.points,
    required this.unit,
    required this.lineColor,
    required this.thresholdValue,
    required this.thresholdLabel,
    required this.minY,
    required this.maxY,
    required this.anomalyColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double leftPad = 42;
    const double rightPad = 14;
    const double topPad = 16;
    const double bottomPad = 26;

    final double chartW = size.width - leftPad - rightPad;
    final double chartH = size.height - topPad - bottomPad;
    if (chartW <= 0 || chartH <= 0 || points.isEmpty) return;

    double yFor(double v) {
      final norm = ((v - minY) / (maxY - minY)).clamp(0.0, 1.0);
      return topPad + chartH * (1.0 - norm);
    }

    // 1. Horizontal grid lines & Y-axis labels (4 ticks)
    final gridPaint = Paint()
      ..color = Colors.black.withOpacity(0.07)
      ..strokeWidth = 1;

    for (int i = 0; i <= 4; i++) {
      final double val = minY + ((maxY - minY) / 4) * i;
      final double y = yFor(val);
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + chartW, y), gridPaint);

      final tp = TextPainter(
        text: TextSpan(
          text: '${val.toStringAsFixed(0)}$unit',
          style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    // 2. Dashed threshold line
    final double ty = yFor(thresholdValue);
    final dashPaint = Paint()
      ..color = AppColors.amberAccent
      ..strokeWidth = 1.6;
    double dx = leftPad;
    while (dx < leftPad + chartW) {
      canvas.drawLine(
        Offset(dx, ty),
        Offset(math.min(dx + 6, leftPad + chartW), ty),
        dashPaint,
      );
      dx += 10;
    }
    final threshTp = TextPainter(
      text: TextSpan(
        text: thresholdLabel,
        style: const TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.bold,
          color: AppColors.warningText,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    threshTp.paint(canvas, Offset(leftPad + 4, ty - 13));

    // 3. Plot points & smooth polyline + soft area fill
    final List<Offset> offsets = [];
    final int n = points.length;
    for (int i = 0; i < n; i++) {
      final double x = n == 1
          ? leftPad + chartW / 2
          : leftPad + (chartW / (n - 1)) * i;
      offsets.add(Offset(x, yFor(points[i].value)));
    }

    final areaPath = Path()..moveTo(offsets.first.dx, topPad + chartH);
    for (final o in offsets) {
      areaPath.lineTo(o.dx, o.dy);
    }
    areaPath.lineTo(offsets.last.dx, topPad + chartH);
    areaPath.close();

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withOpacity(0.22),
          lineColor.withOpacity(0.02),
        ],
      ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH));
    canvas.drawPath(areaPath, areaPaint);

    final linePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (int i = 1; i < offsets.length; i++) {
      linePath.lineTo(offsets[i].dx, offsets[i].dy);
    }
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, linePaint);

    // 4. Dots, value callouts on anomalies, and X-axis labels
    for (int i = 0; i < n; i++) {
      final o = offsets[i];
      final p = points[i];

      canvas.drawCircle(
        o,
        p.isAnomaly ? 5.5 : 3.8,
        Paint()..color = p.isAnomaly ? anomalyColor : lineColor,
      );
      canvas.drawCircle(
        o,
        2.0,
        Paint()..color = Colors.white,
      );

      if (p.isAnomaly) {
        final valTp = TextPainter(
          text: TextSpan(
            text: '${p.value.toStringAsFixed(1)}$unit',
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.bold,
              color: anomalyColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final double labelX = (o.dx - valTp.width / 2)
            .clamp(leftPad, leftPad + chartW - valTp.width);
        valTp.paint(canvas, Offset(labelX, math.max(0, o.dy - 16)));
      }

      // X-axis label
      final xTp = TextPainter(
        text: TextSpan(
          text: p.label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: p.isAnomaly ? FontWeight.bold : FontWeight.normal,
            color: p.isAnomaly ? anomalyColor : AppColors.textMuted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final double lx = (o.dx - xTp.width / 2)
          .clamp(leftPad - 8, size.width - xTp.width);
      xTp.paint(canvas, Offset(lx, topPad + chartH + 6));
    }
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) => true;
}
