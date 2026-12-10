import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../models/driver_profile.dart';
import '../services/motion_sensor_service.dart';
import '../theme/app_theme.dart';

class HomeDashboardScreen extends StatelessWidget {
  const HomeDashboardScreen({
    super.key,
    required this.sensorService,
    required this.driver,
    required this.onUpdateDriver,
    required this.onToggleTrip,
    required this.onSimulateCrash,
  });

  final MotionSensorService sensorService;
  final DriverProfile driver;
  final ValueChanged<DriverProfile> onUpdateDriver;
  final VoidCallback onToggleTrip;
  final VoidCallback onSimulateCrash;

  Future<void> _showEditDriverDialog(BuildContext context) async {
    final nameController = TextEditingController(text: driver.name);
    final plateController = TextEditingController(text: driver.licensePlate);
    final formKey = GlobalKey<FormState>();

    final updated = await showDialog<DriverProfile>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppTheme.cardBorder),
          ),
          title: const Row(
            children: [
              Icon(Icons.badge_outlined, color: AppTheme.cyan),
              SizedBox(width: 10),
              Text(
                'Thông tin Tài xế',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  style: const TextStyle(color: AppTheme.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Họ và tên tài xế',
                    prefixIcon: Icon(
                      Icons.person_outline,
                      color: AppTheme.cyan,
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Vui lòng nhập họ tên tài xế';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: plateController,
                  textCapitalization: TextCapitalization.characters,
                  style: const TextStyle(color: AppTheme.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Biển số xe',
                    prefixIcon: Icon(
                      Icons.directions_car_outlined,
                      color: AppTheme.cyan,
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Vui lòng nhập biển số xe';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(
                'Hủy',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.cyan,
                foregroundColor: const Color(0xFF082F49),
              ),
              onPressed: () {
                if (formKey.currentState?.validate() != true) return;
                Navigator.of(dialogContext).pop(
                  DriverProfile(
                    name: nameController.text.trim(),
                    licensePlate: plateController.text.trim().toUpperCase(),
                  ),
                );
              },
              child: const Text(
                'Lưu thông tin',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );

    nameController.dispose();
    plateController.dispose();

    if (updated != null) {
      onUpdateDriver(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: sensorService,
      builder: (context, _) {
        final isTracking = sensorService.isTracking;
        final score = sensorService.safetyScore;
        final scoreColor = AppTheme.scoreColor(score);

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeaderBar(isTracking),
                const SizedBox(height: 14),
                _buildDriverCard(context, isTracking),
                const SizedBox(height: 14),
                _buildScoreAndTimerCard(score, scoreColor, isTracking),
                if (sensorService.lastEventMessage != null) ...[
                  const SizedBox(height: 12),
                  _buildEventBanner(
                    sensorService.lastEventMessage!,
                    sensorService.lastEventType,
                  ),
                ],
                const SizedBox(height: 14),
                _buildMotionChartCard(),
                const SizedBox(height: 14),
                _buildQuickStatsRow(),
                const SizedBox(height: 18),
                _buildPrimaryActionButton(isTracking),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeaderBar(bool isTracking) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'GIÁM SÁT HÀNH TRÌNH',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: isTracking
                          ? AppTheme.successGreen
                          : AppTheme.textSecondary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isTracking ? 'Đang thu thập cảm biến' : 'Hệ thống sẵn sàng',
                    style: TextStyle(
                      color: isTracking
                          ? AppTheme.successGreen
                          : AppTheme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        OutlinedButton.icon(
          onPressed: onSimulateCrash,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.dangerRed,
            side: BorderSide(color: AppTheme.dangerRed.withValues(alpha: 0.65)),
            backgroundColor: AppTheme.dangerRed.withValues(alpha: 0.12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(Icons.sos_rounded, size: 16),
          label: const Text(
            'Giả lập Va chạm (Test SOS)',
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _buildDriverCard(BuildContext context, bool isTracking) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppTheme.cyan.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.cyan.withValues(alpha: 0.35)),
            ),
            child: const Icon(
              Icons.directions_car_filled_rounded,
              color: AppTheme.cyan,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  driver.name,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.background,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppTheme.cardBorder),
                      ),
                      child: Text(
                        driver.licensePlate,
                        style: const TextStyle(
                          color: AppTheme.cyan,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Tài xế phụ trách',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: isTracking
                ? 'Dừng chuyến đi để sửa thông tin'
                : 'Sửa thông tin tài xế',
            onPressed: isTracking ? null : () => _showEditDriverDialog(context),
            icon: Icon(
              Icons.edit_outlined,
              color: isTracking ? AppTheme.cardBorder : AppTheme.cyan,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreAndTimerCard(int score, Color scoreColor, bool isTracking) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.cardBg, AppTheme.cardBg.withValues(alpha: 0.85)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 122,
            height: 122,
            child: CustomPaint(
              painter: _SafetyRingPainter(
                progress: score / 100.0,
                ringColor: scoreColor,
                trackColor: AppTheme.cardBorder,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$score',
                      style: TextStyle(
                        color: scoreColor,
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'ĐIỂM AN TOÀN',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'THỜI GIAN CHUYẾN ĐI',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sensorService.formattedDuration,
                  style: TextStyle(
                    color: isTracking ? AppTheme.cyan : AppTheme.textPrimary,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _MiniSensorValue(
                        label: 'Gia tốc',
                        value:
                            '${sensorService.currentAccMagnitude.toStringAsFixed(1)} m/s²',
                        color: AppTheme.cyan,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MiniSensorValue(
                        label: 'Góc xoay',
                        value:
                            '${sensorService.currentGyroMagnitude.toStringAsFixed(1)} r/s',
                        color: AppTheme.warningAmber,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventBanner(String message, MotionEventType? type) {
    final color = switch (type) {
      MotionEventType.crash => AppTheme.dangerRed,
      MotionEventType.harshBrake => AppTheme.dangerRed,
      MotionEventType.sharpTurn => AppTheme.warningAmber,
      null => AppTheme.cyan,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMotionChartCard() {
    final accPoints = sensorService.accHistory;
    final gyroPoints = sensorService.gyroHistory;

    var maxVal = 12.0;
    for (final v in accPoints) {
      if (v > maxVal) maxVal = v;
    }
    for (final v in gyroPoints) {
      if (v > maxVal) maxVal = v;
    }
    final chartMaxY = (maxVal * 1.15).ceilToDouble();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'BIỂU ĐỒ CẢM BIẾN REAL-TIME',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              _ChartLegendDot(color: AppTheme.cyan, label: 'Gia tốc'),
              const SizedBox(width: 10),
              _ChartLegendDot(color: AppTheme.warningAmber, label: 'Góc xoay'),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 170,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: (MotionSensorService.maxHistoryPoints - 1).toDouble(),
                minY: 0,
                maxY: chartMaxY,
                clipData: const FlClipData.all(),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: max(2.0, (chartMaxY / 4).roundToDouble()),
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: AppTheme.cardBorder.withValues(alpha: 0.55),
                    strokeWidth: 1,
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      interval: max(2.0, (chartMaxY / 4).roundToDouble()),
                      getTitlesWidget: (value, meta) => Text(
                        value.toInt().toString(),
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ),
                ),
                borderData: FlBorderData(
                  show: true,
                  border: Border.all(
                    color: AppTheme.cardBorder.withValues(alpha: 0.6),
                  ),
                ),
                lineTouchData: const LineTouchData(enabled: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: List.generate(
                      accPoints.length,
                      (index) => FlSpot(index.toDouble(), accPoints[index]),
                    ),
                    isCurved: true,
                    curveSmoothness: 0.25,
                    color: AppTheme.cyan,
                    barWidth: 2.4,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: AppTheme.cyan.withValues(alpha: 0.12),
                    ),
                  ),
                  LineChartBarData(
                    spots: List.generate(
                      gyroPoints.length,
                      (index) => FlSpot(index.toDouble(), gyroPoints[index]),
                    ),
                    isCurved: true,
                    curveSmoothness: 0.25,
                    color: AppTheme.warningAmber,
                    barWidth: 2.2,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: AppTheme.warningAmber.withValues(alpha: 0.08),
                    ),
                  ),
                ],
              ),
              duration: Duration.zero,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStatsRow() {
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            title: 'Phanh gấp',
            subtitle: '-5 điểm / lần',
            count: sensorService.harshBrakeCount,
            color: AppTheme.dangerRed,
            icon: Icons.speed_rounded,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            title: 'Cua gắt',
            subtitle: '-3 điểm / lần',
            count: sensorService.sharpTurnCount,
            color: AppTheme.warningAmber,
            icon: Icons.turn_sharp_right_rounded,
          ),
        ),
      ],
    );
  }

  Widget _buildPrimaryActionButton(bool isTracking) {
    final bgColor = isTracking ? AppTheme.dangerRed : AppTheme.successGreen;
    return SizedBox(
      height: 56,
      child: FilledButton.icon(
        onPressed: onToggleTrip,
        style: FilledButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        icon: Icon(
          isTracking ? Icons.stop_circle_outlined : Icons.play_circle_fill,
          size: 24,
        ),
        label: Text(
          isTracking ? 'KẾT THÚC & LƯU CHUYẾN ĐI' : 'BẮT ĐẦU CHUYẾN ĐI',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
        ),
      ),
    );
  }
}

class _SafetyRingPainter extends CustomPainter {
  _SafetyRingPainter({
    required this.progress,
    required this.ringColor,
    required this.trackColor,
  });

  final double progress;
  final Color ringColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (min(size.width, size.height) - 12) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    final activePaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    final sweepAngle = 2 * pi * progress.clamp(0.0, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      sweepAngle,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _SafetyRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.ringColor != ringColor;
  }
}

class _MiniSensorValue extends StatelessWidget {
  const _MiniSensorValue({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartLegendDot extends StatelessWidget {
  const _ChartLegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.subtitle,
    required this.count,
    required this.color,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final int count;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              color: color,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
