import 'package:material_ui/material_ui.dart';

import '../models/sensor_settings.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
  });

  final SensorSettings settings;
  final ValueChanged<SensorSettings> onSettingsChanged;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'CÀI ĐẶT ĐỘ NHẠY CẢM BIẾN',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Điều chỉnh ngưỡng kích hoạt cảnh báo để phù hợp với điều kiện vận hành hoặc test thực tế trên thiết bị.',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            _ThresholdSliderCard(
              title: 'Ngưỡng Phanh gấp / Tăng tốc đột ngột',
              description: 'Kích hoạt khi độ lớn gia tốc tuyến tính vượt ngưỡng này (mặc định: 6.5 m/s²).',
              value: settings.harshBrakeThreshold,
              unit: 'm/s²',
              min: 3.0,
              max: 15.0,
              divisions: 24,
              accentColor: AppTheme.warningAmber,
              icon: Icons.speed_rounded,
              onChanged: (value) {
                final clamped = value >= settings.crashThreshold
                    ? settings.crashThreshold - 0.5
                    : value;
                onSettingsChanged(
                  settings.copyWith(harshBrakeThreshold: clamped),
                );
              },
            ),
            const SizedBox(height: 12),
            _ThresholdSliderCard(
              title: 'Ngưỡng Cua gắt / Đánh lái gấp',
              description: 'Kích hoạt khi tốc độ góc con quay hồi chuyển vượt ngưỡng này (mặc định: 3.0 rad/s).',
              value: settings.sharpTurnThreshold,
              unit: 'rad/s',
              min: 1.0,
              max: 8.0,
              divisions: 28,
              accentColor: AppTheme.cyan,
              icon: Icons.turn_sharp_right_rounded,
              onChanged: (value) {
                onSettingsChanged(settings.copyWith(sharpTurnThreshold: value));
              },
            ),
            const SizedBox(height: 12),
            _ThresholdSliderCard(
              title: 'Ngưỡng Va chạm mạnh (SOS)',
              description: 'Mở màn hình SOS đếm ngược 10 giây khi gia tốc vượt ngưỡng này (mặc định: 22.0 m/s²).',
              value: settings.crashThreshold,
              unit: 'm/s²',
              min: 12.0,
              max: 40.0,
              divisions: 56,
              accentColor: AppTheme.dangerRed,
              icon: Icons.sos_rounded,
              onChanged: (value) {
                final adjustedBrake = settings.harshBrakeThreshold >= value
                    ? (value - 0.5).clamp(3.0, 15.0)
                    : settings.harshBrakeThreshold;
                onSettingsChanged(
                  settings.copyWith(
                    crashThreshold: value,
                    harshBrakeThreshold: adjustedBrake,
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: () {
                onSettingsChanged(SensorSettings.defaults);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Đã khôi phục các ngưỡng cảm biến mặc định.'),
                  ),
                );
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.cyan,
                side: const BorderSide(color: AppTheme.cyan),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text(
                'Khôi phục mặc định',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThresholdSliderCard extends StatelessWidget {
  const _ThresholdSliderCard({
    required this.title,
    required this.description,
    required this.value,
    required this.unit,
    required this.min,
    required this.max,
    required this.divisions,
    required this.accentColor,
    required this.icon,
    required this.onChanged,
  });

  final String title;
  final String description;
  final double value;
  final String unit;
  final double min;
  final double max;
  final int divisions;
  final Color accentColor;
  final IconData icon;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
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
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accentColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accentColor.withValues(alpha: 0.5)),
                ),
                child: Text(
                  '${value.toStringAsFixed(1)} $unit',
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: accentColor,
              thumbColor: accentColor,
              overlayColor: accentColor.withValues(alpha: 0.2),
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              label: '${value.toStringAsFixed(1)} $unit',
              onChanged: onChanged,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${min.toStringAsFixed(1)} $unit',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11,
                ),
              ),
              Text(
                '${max.toStringAsFixed(1)} $unit',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
