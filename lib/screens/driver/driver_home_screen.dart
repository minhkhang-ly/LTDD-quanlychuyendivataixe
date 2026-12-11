import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/fleet_models.dart';
import '../../models/driver_profile.dart';
import '../../models/sensor_settings.dart';
import '../../services/database_service.dart';
import '../../services/alert_service.dart';
import '../../services/motion_sensor_service.dart';
import '../../services/routing_service.dart';
import '../../services/email_service.dart';
import '../../screens/sos_countdown_screen.dart';
import '../auth/identity_verification_dialog.dart';
import '../auth/change_password_screen.dart';
import '../login_screen.dart';
import '../../theme/app_theme.dart';

class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({super.key, required this.currentUser});
  final FleetUser currentUser;
  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  int tab = 0;
  void logout() => Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(builder: (_) => const LoginScreen()),
    (_) => false,
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(tab == 0 ? 'Lịch trình được giao' : 'Lịch sử chuyến đi'),
      actions: [
        IconButton(
          tooltip: 'Đổi mật khẩu',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChangePasswordScreen(user: widget.currentUser),
            ),
          ),
          icon: const Icon(Icons.key),
        ),
        IconButton(onPressed: logout, icon: const Icon(Icons.logout)),
      ],
    ),
    body: tab == 0
        ? _Tasks(user: widget.currentUser)
        : _History(user: widget.currentUser),
    bottomNavigationBar: NavigationBar(
      selectedIndex: tab,
      onDestinationSelected: (v) => setState(() => tab = v),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.assignment_outlined),
          label: 'Nhiệm vụ',
        ),
        NavigationDestination(icon: Icon(Icons.history), label: 'Lịch sử'),
      ],
    ),
  );
}

class _Tasks extends StatefulWidget {
  const _Tasks({required this.user});
  final FleetUser user;
  @override
  State<_Tasks> createState() => _TasksState();
}

class _TasksState extends State<_Tasks> {
  Timer? timer;
  List<ScheduledTrip> trips = [];
  SensorConfig? config;
  @override
  void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  Future<void> refresh() async {
    trips = await DatabaseService.instance.trips(driverId: widget.user.id);
    config = await DatabaseService.instance.config(widget.user.id);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> start(ScheduledTrip trip) async {
    final verified = await verifyDriverIdentity(
      context: context,
      user: widget.user,
    );
    if (!verified || !mounted) return;
    await DatabaseService.instance.setTripStart(trip.id);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DriverActiveTripScreen(
          trip: trip,
          user: widget.user,
          config: config ?? SensorConfig(driverId: widget.user.id),
        ),
      ),
    );
    await refresh();
  }

  @override
  Widget build(BuildContext context) {
    final active = trips.where((t) => t.status != 'COMPLETED').toList();
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (config != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'Cấu hình đang áp dụng\nPhanh ${config!.harshBrakeThreshold} m/s² · Cua ${config!.sharpTurnThreshold} rad/s · Va chạm ${config!.crashThreshold} m/s²',
                ),
              ),
            ),
          ...active.map((t) {
            final remain = t.scheduledStartTime.difference(DateTime.now());
            final locked = remain > Duration.zero && t.status == 'SCHEDULED';
            final countdown =
                '${remain.inHours.toString().padLeft(2, '0')}:${(remain.inMinutes % 60).toString().padLeft(2, '0')}:${(remain.inSeconds % 60).toString().padLeft(2, '0')}';
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.tripCode,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text('${t.originName} → ${t.destName}'),
                    Text('Giờ quy định: ${t.scheduledStartTime.toLocal()}'),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: locked ? null : () => start(t),
                        icon: Icon(
                          locked ? Icons.lock_outline : Icons.play_arrow,
                        ),
                        label: Text(
                          locked
                              ? 'Mở khóa sau $countdown'
                              : t.status == 'IN_PROGRESS'
                              ? 'TIẾP TỤC CHUYẾN ĐI'
                              : 'XÁC NHẬN BẮT ĐẦU CHUYẾN ĐI',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class DriverActiveTripScreen extends StatefulWidget {
  const DriverActiveTripScreen({
    super.key,
    required this.trip,
    required this.user,
    required this.config,
  });
  final ScheduledTrip trip;
  final FleetUser user;
  final SensorConfig config;
  @override
  State<DriverActiveTripScreen> createState() => _DriverActiveTripScreenState();
}

class _DriverActiveTripScreenState extends State<DriverActiveTripScreen> {
  final MapController _mapController = MapController();
  Position? position;
  StreamSubscription<Position>? gps;
  late final MotionSensorService sensor;
  late final AlertService alert;
  bool finished = false;

  VehicleType selectedVehicle = VehicleType.car4;
  List<RouteOption> routes = [];
  int selectedRouteIndex = 0;
  int currentStepIndex = 0;
  bool loadingRoute = true;
  String? routeError;
  bool followGps = true;

  LatLng get current => position == null
      ? LatLng(widget.trip.originLat, widget.trip.originLng)
      : LatLng(position!.latitude, position!.longitude);
  LatLng get dest => LatLng(widget.trip.destLat, widget.trip.destLng);
  RouteOption? get activeRoute =>
      routes.isNotEmpty ? routes[selectedRouteIndex] : null;
  NavigationStep? get activeStep {
    final r = activeRoute;
    if (r == null || r.steps.isEmpty) return null;
    final idx = currentStepIndex.clamp(0, r.steps.length - 1);
    return r.steps[idx];
  }

  @override
  void initState() {
    super.initState();
    alert = AlertService(enableVoiceAlert: widget.config.enableVoiceAlert);
    sensor = MotionSensorService(
      alertService: alert,
      initialSettings: SensorSettings(
        harshBrakeThreshold: widget.config.harshBrakeThreshold,
        sharpTurnThreshold: widget.config.sharpTurnThreshold,
        crashThreshold: widget.config.crashThreshold,
      ),
      enableSosAuto: widget.config.enableSosAuto,
      onCrashDetected: openSos,
      onEventDetected: (event) => unawaited(_saveMotionEvent(event)),
    );
    sensor.startTrip();
    initGps();
    loadRoutes();
  }

  Future<void> _saveMotionEvent(MotionAlertItem event) async {
    final currentPosition = position;
    await DatabaseService.instance.saveMotionEvent(
      tripId: widget.trip.id,
      driverId: widget.user.id,
      eventType: event.type.name,
      message: event.message,
      timestamp: event.timestamp,
      latitude: currentPosition?.latitude,
      longitude: currentPosition?.longitude,
    );
  }

  Future<void> loadRoutes() async {
    if (mounted) {
      setState(() {
        loadingRoute = true;
        routeError = null;
      });
    }
    try {
      final fetched = await RoutingService.fetchRoutes(
        origin: current,
        destination: dest,
      );
      if (!mounted) return;
      setState(() {
        routes = fetched;
        selectedRouteIndex = 0;
        currentStepIndex = 0;
        loadingRoute = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loadingRoute = false;
        routeError = 'Không thể tải tuyến đường thực tế: $e';
      });
    }
  }

  void _updateCurrentStep(LatLng pos) {
    final r = activeRoute;
    if (r == null || r.steps.isEmpty) return;
    if (currentStepIndex < r.steps.length - 1) {
      final nextStep = r.steps[currentStepIndex + 1];
      final distToNext = Geolocator.distanceBetween(
        pos.latitude,
        pos.longitude,
        nextStep.location.latitude,
        nextStep.location.longitude,
      );
      if (distToNext < 35) {
        currentStepIndex += 1;
      }
    }
  }

  Future<void> initGps() async {
    if (!await Geolocator.isLocationServiceEnabled()) return;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }
    gps =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5,
          ),
        ).listen((p) {
          if (!mounted) return;
          final newPos = LatLng(p.latitude, p.longitude);
          setState(() {
            position = p;
            _updateCurrentStep(newPos);
          });
          if (followGps) {
            _mapController.move(newPos, _mapController.camera.zoom);
          }
        });
  }

  void _showStepsSheet() {
    final r = activeRoute;
    if (r == null) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.cardBg,
      builder: (_) => SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.alt_route, color: AppTheme.cyan),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chỉ dẫn chi tiết (${r.formattedDistance} · ${r.formattedDuration(selectedVehicle)})',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                itemCount: r.steps.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final step = r.steps[i];
                  final isCurrent = i == currentStepIndex;
                  return ListTile(
                    leading: Icon(
                      step.icon,
                      color: isCurrent ? AppTheme.cyan : AppTheme.textSecondary,
                    ),
                    title: Text(
                      step.instruction,
                      style: TextStyle(
                        fontWeight:
                            isCurrent ? FontWeight.bold : FontWeight.normal,
                        color: isCurrent
                            ? AppTheme.cyan
                            : AppTheme.textPrimary,
                      ),
                    ),
                    trailing: Text(
                      step.distanceMeters >= 1000
                          ? '${(step.distanceMeters / 1000).toStringAsFixed(1)} km'
                          : '${step.distanceMeters.round()} m',
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> openSos() async {
    final currentPosition = position;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SosCountdownScreen(
          alertService: alert,
          driver: DriverProfile(
            name: widget.user.name,
            licensePlate: widget.user.licensePlate,
          ),
          emailService: EmailService(),
          latitude: currentPosition?.latitude,
          longitude: currentPosition?.longitude,
        ),
      ),
    );
    sensor.onSosClosed();
  }

  Future<void> finish() async {
    if (finished) return;
    finished = true;
    final record = sensor.stopTrip(
      DriverProfile(
        name: widget.user.name,
        licensePlate: widget.user.licensePlate,
      ),
    );
    await DatabaseService.instance.finishTrip(
      widget.trip.id,
      brakes: record.harshBrakeCount,
      turns: record.sharpTurnCount,
      crashes: record.crashCount,
      score: record.safetyScore,
    );
    await alert.stopAll();
    await gps?.cancel();
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    unawaited(alert.stopAll());
    gps?.cancel();
    sensor.dispose();
    super.dispose();
  }

  Color _alertColor(MotionEventType type) {
    switch (type) {
      case MotionEventType.crash:
        return AppTheme.dangerRed;
      case MotionEventType.harshBrake:
        return Colors.deepOrange;
      case MotionEventType.sharpTurn:
        return Colors.amber.shade800;
    }
  }

  IconData _alertIcon(MotionEventType type) {
    switch (type) {
      case MotionEventType.crash:
        return Icons.car_crash_rounded;
      case MotionEventType.harshBrake:
        return Icons.warning_amber_rounded;
      case MotionEventType.sharpTurn:
        return Icons.turn_sharp_right_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = activeStep;
    final route = activeRoute;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.trip.tripCode),
        actions: [
          IconButton(
            tooltip: 'Tìm lại tuyến đường từ vị trí hiện tại',
            onPressed: loadRoutes,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Danh sách chỉ dẫn từng bước',
            onPressed: route == null ? null : _showStepsSheet,
            icon: const Icon(Icons.list_alt_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          // Vehicle type selector
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
            child: SegmentedButton<VehicleType>(
              showSelectedIcon: false,
              segments: VehicleType.values
                  .map(
                    (v) => ButtonSegment<VehicleType>(
                      value: v,
                      icon: Icon(v.icon, size: 18),
                      label: Text(v.label, style: const TextStyle(fontSize: 12)),
                    ),
                  )
                  .toList(),
              selected: {selectedVehicle},
              onSelectionChanged: (s) =>
                  setState(() => selectedVehicle = s.first),
            ),
          ),
          // Alternative routes selector
          if (routes.isNotEmpty)
            SizedBox(
              height: 40,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                scrollDirection: Axis.horizontal,
                itemCount: routes.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final r = routes[i];
                  final selected = i == selectedRouteIndex;
                  final label = i == 0 ? 'Nhanh nhất' : 'Tuyến ${i + 1}';
                  return ChoiceChip(
                    selected: selected,
                    label: Text(
                      '$label · ${r.formattedDuration(selectedVehicle)} · ${r.formattedDistance}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onSelected: (_) => setState(() {
                      selectedRouteIndex = i;
                      currentStepIndex = 0;
                    }),
                  );
                },
              ),
            ),
          Expanded(
            flex: 5,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: current,
                    initialZoom: 14,
                    onPositionChanged: (_, hasGesture) {
                      if (hasGesture && followGps) {
                        setState(() => followGps = false);
                      }
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName:
                          'com.drivertracker.driver_trip_tracker',
                    ),
                    PolylineLayer(
                      polylines: [
                        for (var i = 0; i < routes.length; i++)
                          if (i != selectedRouteIndex)
                            Polyline(
                              points: routes[i].polyline,
                              strokeWidth: 4,
                              color: Colors.grey.withValues(alpha: 0.6),
                            ),
                        if (route != null)
                          Polyline(
                            points: route.polyline,
                            strokeWidth: 5,
                            color: AppTheme.cyan,
                          ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: current,
                          width: 44,
                          height: 44,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppTheme.cardBg,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppTheme.cyan,
                                width: 2.5,
                              ),
                            ),
                            child: Icon(
                              selectedVehicle.icon,
                              color: AppTheme.cyan,
                              size: 24,
                            ),
                          ),
                        ),
                        Marker(
                          point: dest,
                          width: 40,
                          height: 40,
                          child: const Icon(
                            Icons.location_on,
                            color: AppTheme.dangerRed,
                            size: 38,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                // Turn-by-turn navigation banner (Google Maps style)
                Positioned(
                  top: 10,
                  left: 10,
                  right: 10,
                  child: GestureDetector(
                    onTap: route == null ? null : _showStepsSheet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F5132),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black45,
                            blurRadius: 8,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: loadingRoute
                          ? const Row(
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Text(
                                  'Đang tính tuyến đường thực tế...',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ],
                            )
                          : routeError != null
                          ? Row(
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  color: Colors.amber,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    routeError!,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Icon(
                                  step?.icon ?? Icons.navigation_rounded,
                                  color: Colors.white,
                                  size: 32,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        step?.instruction ??
                                            'Đi theo tuyến đường đến ${widget.trip.destName}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${route?.formattedDistance ?? ''} · ${route?.formattedDuration(selectedVehicle) ?? ''} · ${position == null ? 0 : (position!.speed * 3.6).toStringAsFixed(0)} km/h',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right,
                                  color: Colors.white70,
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
                // Recenter GPS button
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: FloatingActionButton.small(
                    heroTag: 'recenter_gps',
                    backgroundColor: AppTheme.cardBg,
                    onPressed: () {
                      setState(() => followGps = true);
                      _mapController.move(current, 15);
                    },
                    child: Icon(
                      Icons.my_location,
                      color: followGps ? AppTheme.cyan : AppTheme.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: ListenableBuilder(
              listenable: sensor,
              builder: (context, _) {
                final alerts = sensor.activeAlerts;
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      if (alerts.isNotEmpty)
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 92),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: alerts.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 6),
                            itemBuilder: (_, i) {
                              final item = alerts[i];
                              return Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: _alertColor(item.type),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _alertIcon(item.type),
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '[${item.type.label}] ${item.message}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          _metric(
                            'Gia tốc',
                            '${sensor.currentAccMagnitude.toStringAsFixed(1)} m/s²',
                          ),
                          _metric(
                            'Góc xoay',
                            '${sensor.currentGyroMagnitude.toStringAsFixed(1)} rad/s',
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          _metric('Điểm an toàn', '${sensor.safetyScore}/100'),
                          _metric(
                            'Phanh / Cua / Va chạm',
                            '${sensor.harshBrakeCount} / ${sensor.sharpTurnCount} / ${sensor.crashCount}',
                          ),
                        ],
                      ),
                      const Spacer(),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: finish,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.dangerRed,
                          ),
                          child: const Text('HOÀN THÀNH CHUYẾN ĐI'),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
  Widget _metric(String l, String v) => Expanded(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text(l, style: const TextStyle(color: AppTheme.textSecondary)),
            Text(v, style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    ),
  );
}

class _History extends StatefulWidget {
  const _History({required this.user});
  final FleetUser user;
  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  List<ScheduledTrip> items = [];
  @override
  void initState() {
    super.initState();
    DatabaseService.instance.trips(driverId: widget.user.id).then((v) {
      if (mounted) {
        setState(
          () => items = v.where((t) => t.status == 'COMPLETED').toList(),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: items
        .map(
          (t) => Card(
            child: ListTile(
              title: Text(t.tripCode),
              subtitle: Text(
                '${t.originName} → ${t.destName}\nPhanh ${t.harshBrakeCount} · Cua ${t.sharpTurnCount} · Va chạm ${t.crashCount}',
              ),
              isThreeLine: true,
              trailing: Text('${t.safetyScore}/100'),
            ),
          ),
        )
        .toList(),
  );
}
