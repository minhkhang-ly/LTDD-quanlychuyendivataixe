import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/driver_profile.dart';
import '../services/alert_service.dart';
import '../services/email_service.dart';

class SosCountdownScreen extends StatefulWidget {
  const SosCountdownScreen({
    super.key,
    required this.alertService,
    required this.driver,
    this.emailService,
    this.latitude,
    this.longitude,
  });

  final AlertService alertService;
  final DriverProfile driver;
  final EmailService? emailService;
  final double? latitude;
  final double? longitude;

  @override
  State<SosCountdownScreen> createState() => _SosCountdownScreenState();
}

class _SosCountdownScreenState extends State<SosCountdownScreen>
    with SingleTickerProviderStateMixin {
  static const int _initialSeconds = 10;

  late final AnimationController _flashController;
  late final Animation<Color?> _bgAnimation;
  Timer? _countdownTimer;

  int _secondsRemaining = _initialSeconds;
  bool _sosDispatched = false;
  DateTime? _dispatchedAt;
  bool _emailSent = false;
  String? _emailStatus;

  @override
  void initState() {
    super.initState();
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);

    _bgAnimation = ColorTween(
      begin: const Color(0xFF7F1D1D),
      end: const Color(0xFFEF4444),
    ).animate(_flashController);

    unawaited(widget.alertService.alertSosCountdownTick(_secondsRemaining));

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_secondsRemaining > 1) {
        setState(() {
          _secondsRemaining -= 1;
        });
        unawaited(widget.alertService.alertSosCountdownTick(_secondsRemaining));
      } else {
        timer.cancel();
        setState(() {
          _secondsRemaining = 0;
          _sosDispatched = true;
          _dispatchedAt = DateTime.now();
          _emailStatus = 'Đang gửi email cảnh báo tới quản trị viên…';
        });
        unawaited(widget.alertService.alertSosDispatched());
        unawaited(_dispatchSosEmail());
      }
    });
  }

  /// Gui email SOS that. Neu loi mang hoac thieu `.env` thi hien thi trang thai
  /// mo phong nhe nhang, khong nem exception lam crash app.
  Future<void> _dispatchSosEmail() async {
    final service = widget.emailService ?? EmailService();
    final recipient = service.adminRecipient;
    if (!service.isConfigured || recipient.isEmpty) {
      if (mounted) {
        setState(() {
          _emailStatus =
              'Chế độ mô phỏng: chưa cấu hình Gmail trong file .env, '
              'email SOS không được gửi.';
        });
      }
      return;
    }
    try {
      final result = await service.sendSosAlertEmail(
        adminEmail: recipient,
        driverName: widget.driver.name,
        licensePlate: widget.driver.licensePlate,
        lat: widget.latitude ?? 0,
        lng: widget.longitude ?? 0,
        timestamp: _dispatchedAt ?? DateTime.now(),
      );
      if (!mounted) return;
      setState(() {
        _emailSent = result.ok;
        _emailStatus = result.ok
            ? 'Đã gửi email cảnh báo SOS tới $recipient'
            : 'Không gửi được email SOS (${result.message}). '
                  'Tín hiệu trên thiết bị vẫn được ghi nhận.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _emailStatus =
            'Không gửi được email SOS (${error.toString()}). '
            'Tín hiệu trên thiết bị vẫn được ghi nhận.';
      });
    }
  }

  void _cancelSos() {
    _countdownTimer?.cancel();
    unawaited(widget.alertService.stopAll());
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _flashController.dispose();
    unawaited(widget.alertService.stopAll());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _sosDispatched,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          unawaited(widget.alertService.stopAll());
        }
      },
      child: AnimatedBuilder(
        animation: _bgAnimation,
        builder: (context, _) {
          final bgColor = _sosDispatched
              ? const Color(0xFF450A0A)
              : (_bgAnimation.value ?? const Color(0xFF991B1B));

          return Scaffold(
            backgroundColor: bgColor,
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(
                      children: [
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.warning_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _sosDispatched
                                    ? 'TRẠNG THÁI KHẨN CẤP'
                                    : 'PHÁT HIỆN VA CHẠM MẠNH',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '${widget.driver.name} • ${widget.driver.licensePlate}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    if (_sosDispatched)
                      _buildDispatchedContent()
                    else
                      _buildCountdownContent(),
                    SizedBox(
                      height: 60,
                      child: ElevatedButton.icon(
                        onPressed: _cancelSos,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF991B1B),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          elevation: 4,
                        ),
                        icon: Icon(
                          _sosDispatched
                              ? Icons.home_rounded
                              : Icons.verified_user_rounded,
                          size: 26,
                        ),
                        label: Text(
                          _sosDispatched
                              ? 'QUAY LẠI MÀN HÌNH CHÍNH'
                              : 'TÔI AN TOÀN (HỦY CẢNH BÁO)',
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCountdownContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 190,
          height: 190,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: 0.28),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.85),
              width: 6,
            ),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$_secondsRemaining',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 72,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'GIÂY',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Hệ thống sẽ tự động gửi tín hiệu cứu hộ khẩn cấp nếu không có phản hồi.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildDispatchedContent() {
    final timeStr = _dispatchedAt != null
        ? DateFormat('HH:mm:ss - dd/MM/yyyy').format(_dispatchedAt!)
        : '';

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.emergency_share_rounded,
            color: Colors.white,
            size: 74,
          ),
          const SizedBox(height: 18),
          const Text(
            'ĐÃ GỬI TÍN HIỆU CỨU HỘ KHẨN CẤP',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Thông tin tài xế ${widget.driver.name} (${widget.driver.licensePlate}) đã được ghi nhận lúc $timeStr.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 14.5,
              height: 1.4,
            ),
          ),
          if (_emailStatus != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _emailSent
                        ? Icons.mark_email_read_rounded
                        : Icons.email_rounded,
                    color: _emailSent ? Colors.greenAccent : Colors.amber,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _emailStatus!,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 12.5,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
