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
import '../../screens/sos_countdown_screen.dart';
import '../../theme/app_theme.dart';

class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({super.key, required this.currentUser});
  final FleetUser currentUser;
  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  int tab = 0;
  void logout() =>
      Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(tab == 0 ? 'Lịch trình được giao' : 'Lịch sử chuyến đi'),
      actions: [
        if (tab == 0)
          TextButton(
            onPressed: () async {
              final ts = await DatabaseService.instance.trips(
                driverId: widget.currentUser.id,
              );
              final pending = ts.where((t) => t.status == 'SCHEDULED').toList();
              if (pending.isNotEmpty) {
                await DatabaseService.instance.simulateReady(pending.first.id);
                setState(() {});
              }
            },
            child: const Text('Giả lập đến giờ'),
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
  Position? position;
  StreamSubscription<Position>? gps;
  late final MotionSensorService sensor;
  final alert = AlertService();
  bool finished = false;
  LatLng get current => position == null
      ? LatLng(widget.trip.originLat, widget.trip.originLng)
      : LatLng(position!.latitude, position!.longitude);
  LatLng get dest => LatLng(widget.trip.destLat, widget.trip.destLng);
  @override
  void initState() {
    super.initState();
    sensor = MotionSensorService(
      alertService: alert,
      initialSettings: SensorSettings(
        harshBrakeThreshold: widget.config.harshBrakeThreshold,
        sharpTurnThreshold: widget.config.sharpTurnThreshold,
        crashThreshold: widget.config.crashThreshold,
      ),
      onCrashDetected: openSos,
    );
    sensor.startTrip();
    initGps();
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
          if (mounted) setState(() => position = p);
        });
  }

  Future<void> openSos() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SosCountdownScreen(
          alertService: alert,
          driver: DriverProfile(
            name: widget.user.name,
            licensePlate: widget.user.licensePlate,
          ),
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
      score: record.safetyScore,
    );
    await gps?.cancel();
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    gps?.cancel();
    sensor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.trip.tripCode)),
    body: Column(
      children: [
        Expanded(
          flex: 5,
          child: Stack(
            children: [
              FlutterMap(
                options: MapOptions(initialCenter: current, initialZoom: 13),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName:
                        'com.drivertracker.driver_trip_tracker',
                  ),
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: [current, dest],
                        strokeWidth: 4,
                        color: AppTheme.cyan,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: current,
                        width: 42,
                        height: 42,
                        child: const Icon(
                          Icons.local_shipping,
                          color: AppTheme.cyan,
                          size: 36,
                        ),
                      ),
                      Marker(
                        point: dest,
                        width: 40,
                        height: 40,
                        child: const Icon(
                          Icons.location_on,
                          color: AppTheme.dangerRed,
                          size: 36,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Positioned(
                top: 12,
                left: 12,
                right: 12,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      '${widget.trip.destName} · ${(Geolocator.distanceBetween(current.latitude, current.longitude, dest.latitude, dest.longitude) / 1000).toStringAsFixed(1)} km · ${position == null ? 0 : (position!.speed * 3.6).toStringAsFixed(0)} km/h',
                    ),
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
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    if (sensor.lastEventMessage != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        color: AppTheme.dangerRed,
                        child: Text(
                          sensor.lastEventMessage!,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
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
                          'Phanh / Cua',
                          '${sensor.harshBrakeCount} / ${sensor.sharpTurnCount}',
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
                '${t.originName} → ${t.destName}\nPhanh ${t.harshBrakeCount} · Cua ${t.sharpTurnCount}',
              ),
              isThreeLine: true,
              trailing: Text('${t.safetyScore}/100'),
            ),
          ),
        )
        .toList(),
  );
}
