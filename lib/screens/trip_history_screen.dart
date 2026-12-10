import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/trip_record.dart';
import '../services/database_service.dart';
import '../theme/app_theme.dart';

class TripHistoryScreen extends StatefulWidget {
  const TripHistoryScreen({super.key, required this.refreshNotifier});

  final ValueNotifier<int> refreshNotifier;

  @override
  State<TripHistoryScreen> createState() => _TripHistoryScreenState();
}

class _TripHistoryScreenState extends State<TripHistoryScreen> {
  List<TripRecord> _trips = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    widget.refreshNotifier.addListener(_onRefreshSignal);
    _loadTrips();
  }

  @override
  void dispose() {
    widget.refreshNotifier.removeListener(_onRefreshSignal);
    super.dispose();
  }

  void _onRefreshSignal() {
    _loadTrips();
  }

  Future<void> _loadTrips() async {
    setState(() => _isLoading = true);
    final trips = await DatabaseService.instance.getAllTrips();
    if (!mounted) return;
    setState(() {
      _trips = trips;
      _isLoading = false;
    });
  }

  Future<void> _deleteTrip(TripRecord trip) async {
    if (trip.id == null) return;
    await DatabaseService.instance.deleteTrip(trip.id!);
    await _loadTrips();
  }

  @override
  Widget build(BuildContext context) {
    final avgScore = _trips.isEmpty
        ? 0
        : (_trips.map((t) => t.safetyScore).reduce((a, b) => a + b) /
                  _trips.length)
              .round();

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LỊCH SỬ CHUYẾN ĐI',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Dữ liệu lưu trữ cục bộ (SQLite)',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _loadTrips,
                  tooltip: 'Làm mới',
                  icon: const Icon(Icons.refresh_rounded, color: AppTheme.cyan),
                ),
              ],
            ),
          ),
          if (_trips.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _SummaryItem(
                        label: 'Tổng chuyến đi',
                        value: '${_trips.length}',
                        color: AppTheme.cyan,
                      ),
                    ),
                    Container(width: 1, height: 34, color: AppTheme.cardBorder),
                    Expanded(
                      child: _SummaryItem(
                        label: 'Điểm trung bình',
                        value: '$avgScore / 100',
                        color: AppTheme.scoreColor(avgScore),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 10),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppTheme.cyan),
                  )
                : _trips.isEmpty
                ? _buildEmptyState()
                : RefreshIndicator(
                    color: AppTheme.cyan,
                    backgroundColor: AppTheme.cardBg,
                    onRefresh: _loadTrips,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: _trips.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) =>
                          _buildTripCard(_trips[index]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppTheme.cardBg,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: const Icon(
                Icons.route_outlined,
                color: AppTheme.textSecondary,
                size: 34,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Chưa có chuyến đi nào được lưu',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Bắt đầu chuyến đi ở màn hình chính và nhấn Kết thúc & Lưu để xem báo cáo tại đây.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTripCard(TripRecord trip) {
    final scoreColor = AppTheme.scoreColor(trip.safetyScore);
    final dateText = DateFormat('dd/MM/yyyy • HH:mm').format(trip.startTime);
    final totalErrors = trip.harshBrakeCount + trip.sharpTurnCount;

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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.driverName,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${trip.licensePlate}  •  $dateText',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: scoreColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: scoreColor.withValues(alpha: 0.5)),
                ),
                child: Text(
                  trip.rating,
                  style: TextStyle(
                    color: scoreColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Xóa chuyến đi',
                onPressed: () => _deleteTrip(trip),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppTheme.textSecondary,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            child: Row(
              children: [
                _MetricPill(
                  icon: Icons.timer_outlined,
                  label: 'Thời gian',
                  value: trip.formattedDuration,
                  color: AppTheme.cyan,
                ),
                _MetricPill(
                  icon: Icons.warning_amber_rounded,
                  label: 'Tổng lỗi',
                  value:
                      '$totalErrors (${trip.harshBrakeCount}P / ${trip.sharpTurnCount}C)',
                  color: totalErrors == 0
                      ? AppTheme.successGreen
                      : AppTheme.warningAmber,
                ),
                _MetricPill(
                  icon: Icons.shield_outlined,
                  label: 'Điểm',
                  value: '${trip.safetyScore}/100',
                  color: scoreColor,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11.5),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 14),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
