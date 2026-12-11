import 'package:material_ui/material_ui.dart';

import '../../models/fleet_models.dart';
import '../../services/database_service.dart';
import '../../theme/app_theme.dart';
import '../auth/change_password_screen.dart';
import '../login_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key, this.currentUser});
  final FleetUser? currentUser;
  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int tab = 0;

  Future<void> changePassword() async {
    var admin = widget.currentUser;
    admin ??= await DatabaseService.instance.findUserByEmail(
      DatabaseService.adminEmail,
    );
    if (!mounted || admin == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChangePasswordScreen(user: admin!)),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Điều phối đội xe'),
      actions: [
        IconButton(
          tooltip: 'Đổi mật khẩu',
          onPressed: changePassword,
          icon: const Icon(Icons.key),
        ),
        IconButton(
          tooltip: 'Đăng xuất',
          onPressed: () => Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const LoginScreen()),
          ),
          icon: const Icon(Icons.logout),
        ),
      ],
    ),
    body: IndexedStack(
      index: tab,
      children: const [_TripsTab(), _DriversTab(), _ReportsTab()],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: tab,
      onDestinationSelected: (value) => setState(() => tab = value),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.route), label: 'Chuyến đi'),
        NavigationDestination(icon: Icon(Icons.groups), label: 'Tài xế'),
        NavigationDestination(icon: Icon(Icons.analytics), label: 'Báo cáo'),
      ],
    ),
  );
}

class _TripsTab extends StatefulWidget {
  const _TripsTab();
  @override
  State<_TripsTab> createState() => _TripsTabState();
}

class _TripsTabState extends State<_TripsTab> {
  List<ScheduledTrip> trips = [];
  List<FleetUser> drivers = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    trips = await DatabaseService.instance.trips();
    drivers = await DatabaseService.instance.drivers();
    if (mounted) setState(() {});
  }

  Future<void> assign() async {
    if (drivers.isEmpty) return;
    final spots = <String, List<double>>{
      'HUTECH Khu Công Nghệ Cao': [10.8554, 106.7841],
      'Bến Thành': [10.7725, 106.6980],
      'Cảng Cát Lái': [10.7667, 106.7889],
      'Sân bay Tân Sơn Nhất': [10.8185, 106.6588],
      'Bến xe Miền Tây': [10.7402, 106.6185],
    };
    var driverId = drivers.first.id;
    var origin = spots.keys.first;
    var destination = spots.keys.elementAt(2);
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
      initialDate: now,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
    );
    if (time == null || !mounted) return;
    final scheduled = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, update) => AlertDialog(
          title: const Text('Phân công chuyến mới'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: driverId,
                  isExpanded: true,
                  style: Theme.of(dialogContext).textTheme.bodyMedium
                      ?.copyWith(fontSize: 14),
                  decoration: const InputDecoration(
                    labelText: 'Tài xế',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                  items: drivers
                      .map(
                        (d) => DropdownMenuItem(
                          value: d.id,
                          child: Text(
                            d.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => update(() => driverId = value!),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: origin,
                  isExpanded: true,
                  style: Theme.of(dialogContext).textTheme.bodyMedium
                      ?.copyWith(fontSize: 14),
                  decoration: const InputDecoration(
                    labelText: 'Điểm xuất phát',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                  items: spots.keys
                      .map(
                        (s) => DropdownMenuItem(
                          value: s,
                          child: Text(
                            s,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => update(() => origin = value!),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: destination,
                  isExpanded: true,
                  style: Theme.of(dialogContext).textTheme.bodyMedium
                      ?.copyWith(fontSize: 14),
                  decoration: const InputDecoration(
                    labelText: 'Điểm đến',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                  items: spots.keys
                      .map(
                        (s) => DropdownMenuItem(
                          value: s,
                          child: Text(
                            s,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => update(() => destination = value!),
                ),
                const SizedBox(height: 12),
                Text(
                  'Khởi hành: ${scheduled.toLocal().toString().substring(0, 16)}',
                  style: Theme.of(dialogContext).textTheme.bodySmall
                      ?.copyWith(fontSize: 13),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Xác nhận & Gửi thông báo'),
            ),
          ],
        ),
      ),
    );
    if (accepted != true) return;
    final from = spots[origin]!;
    final to = spots[destination]!;
    final code = 'TRP-${DateTime.now().millisecondsSinceEpoch % 100000}';
    await DatabaseService.instance.createTrip({
      'trip_code': code,
      'driver_id': driverId,
      'origin_name': origin,
      'origin_lat': from[0],
      'origin_lng': from[1],
      'dest_name': destination,
      'dest_lat': to[0],
      'dest_lng': to[1],
      'scheduled_start_time': scheduled.toIso8601String(),
      'status': 'SCHEDULED',
    });
    await load();
    if (!mounted) return;
    final person = drivers.firstWhere((d) => d.id == driverId);
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Đã phát hành phân công'),
        content: Text(
          'Email thông báo tới ${person.email}\nMã chuyến: $code\nTuyến: $origin → $destination',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: load,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FilledButton.icon(
          onPressed: assign,
          icon: const Icon(Icons.add),
          label: const Text('Phân công chuyến mới'),
        ),
        const SizedBox(height: 12),
        for (final group in [
          ('Chờ khởi hành', 'SCHEDULED'),
          ('Đang chạy', 'IN_PROGRESS'),
          ('Hoàn thành', 'COMPLETED'),
        ]) ...[
          Text(group.$1, style: Theme.of(context).textTheme.titleMedium),
          ...trips
              .where((t) => t.status == group.$2)
              .map(
                (t) => Card(
                  child: ListTile(
                    title: Text(t.tripCode),
                    subtitle: Text(
                      '${t.driverName}\n${t.originName} → ${t.destName}',
                    ),
                    isThreeLine: true,
                    trailing: Text(
                      t.status == 'COMPLETED'
                          ? '${t.safetyScore}/100'
                          : t.scheduledStartTime.toLocal().toString().substring(
                              0,
                              16,
                            ),
                    ),
                  ),
                ),
              ),
          const SizedBox(height: 12),
        ],
      ],
    ),
  );
}

class _DriversTab extends StatefulWidget {
  const _DriversTab();
  @override
  State<_DriversTab> createState() => _DriversTabState();
}

class _DriversTabState extends State<_DriversTab> {
  List<FleetUser> drivers = [];
  @override
  void initState() {
    super.initState();
    DatabaseService.instance.drivers().then((v) {
      if (mounted) setState(() => drivers = v);
    });
  }

  Future<void> edit(FleetUser user) async {
    final config = await DatabaseService.instance.config(user.id);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ConfigPage(user: user, config: config),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: drivers
        .map(
          (u) => Card(
            child: ListTile(
              leading: const Icon(Icons.person_outline, color: AppTheme.cyan),
              title: Text(u.name),
              subtitle: Text('${u.email} · ${u.phone}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => edit(u),
            ),
          ),
        )
        .toList(),
  );
}

class _ConfigPage extends StatefulWidget {
  const _ConfigPage({required this.user, required this.config});
  final FleetUser user;
  final SensorConfig config;
  @override
  State<_ConfigPage> createState() => _ConfigPageState();
}

class _ConfigPageState extends State<_ConfigPage> {
  late SensorConfig config;
  @override
  void initState() {
    super.initState();
    config = widget.config;
  }

  Widget slider(
    String title,
    double value,
    double max,
    String unit,
    ValueChanged<double> change,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$title: ${value.toStringAsFixed(1)} $unit'),
      Slider(value: value, min: 1, max: max, onChanged: change),
    ],
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.user.name)),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        slider(
          'Phanh gấp',
          config.harshBrakeThreshold,
          15,
          'm/s²',
          (v) =>
              setState(() => config = config.copyWith(harshBrakeThreshold: v)),
        ),
        slider(
          'Cua gắt',
          config.sharpTurnThreshold,
          10,
          'rad/s',
          (v) =>
              setState(() => config = config.copyWith(sharpTurnThreshold: v)),
        ),
        slider(
          'Va chạm',
          config.crashThreshold,
          30,
          'm/s²',
          (v) => setState(() => config = config.copyWith(crashThreshold: v)),
        ),
        SwitchListTile(
          title: const Text('Cảnh báo giọng nói'),
          value: config.enableVoiceAlert,
          onChanged: (v) =>
              setState(() => config = config.copyWith(enableVoiceAlert: v)),
        ),
        SwitchListTile(
          title: const Text('Tự động kích hoạt SOS'),
          value: config.enableSosAuto,
          onChanged: (v) =>
              setState(() => config = config.copyWith(enableSosAuto: v)),
        ),
        FilledButton(
          onPressed: () async {
            await DatabaseService.instance.saveConfig(config);
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Lưu & Áp dụng cho tài xế'),
        ),
      ],
    ),
  );
}

class _ReportsTab extends StatefulWidget {
  const _ReportsTab();
  @override
  State<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<_ReportsTab> {
  List<ScheduledTrip> trips = [];
  List<Map<String, Object?>> events = [];
  String selectedEventType = 'all';
  String selectedDriverId = 'all';
  String selectedTripId = 'all';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final results = await Future.wait([
      DatabaseService.instance.trips(),
      DatabaseService.instance.motionEvents(),
    ]);
    if (!mounted) return;
    setState(() {
      trips = results[0] as List<ScheduledTrip>;
      events = results[1] as List<Map<String, Object?>>;
    });
  }

  Widget stat(String label, String value) => SizedBox(
    width: 105,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.textSecondary),
            ),
          ],
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final done = trips.where((t) => t.status == 'COMPLETED').toList();
    final eventDrivers = <String, String>{
      for (final event in events)
        (event['driver_id'] as int).toString(): event['driver_name'] as String,
    };
    final eventTrips = <String, String>{
      for (final event in events)
        (event['trip_id'] as int).toString(): event['trip_code'] as String,
    };
    final filteredEvents = events.where((event) {
      return (selectedEventType == 'all' ||
              event['event_type'] == selectedEventType) &&
          (selectedDriverId == 'all' ||
              event['driver_id'].toString() == selectedDriverId) &&
          (selectedTripId == 'all' ||
              event['trip_id'].toString() == selectedTripId);
    }).toList();
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              stat('Hoàn thành', '${done.length}'),
              stat(
                'Lỗi phanh',
                '${done.fold<int>(0, (n, t) => n + t.harshBrakeCount)}',
              ),
              stat(
                'Lỗi cua gắt',
                '${done.fold<int>(0, (n, t) => n + t.sharpTurnCount)}',
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Lịch sử toàn đội',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          ...done.map(
            (t) => Card(
              child: ListTile(
                title: Text('${t.tripCode} · ${t.driverName}'),
                subtitle: Text('${t.originName} → ${t.destName}'),
                trailing: Text('${t.safetyScore}/100'),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Sự kiện cảm biến',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              SizedBox(
                width: 180,
                child: DropdownButtonFormField<String>(
                  initialValue: selectedEventType,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Loại sự kiện'),
                  items: const [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text('Tất cả sự kiện'),
                    ),
                    DropdownMenuItem(
                      value: 'crash',
                      child: Text('Va chạm mạnh'),
                    ),
                    DropdownMenuItem(
                      value: 'harshBrake',
                      child: Text('Phanh gấp'),
                    ),
                    DropdownMenuItem(
                      value: 'sharpTurn',
                      child: Text('Cua gắt'),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => selectedEventType = value!),
                ),
              ),
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String>(
                  initialValue: selectedDriverId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Tài xế'),
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('Tất cả tài xế'),
                    ),
                    ...eventDrivers.entries.map(
                      (entry) => DropdownMenuItem(
                        value: entry.key,
                        child: Text(
                          entry.value,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => selectedDriverId = value!),
                ),
              ),
              SizedBox(
                width: 200,
                child: DropdownButtonFormField<String>(
                  initialValue: selectedTripId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Chuyến đi'),
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('Tất cả chuyến đi'),
                    ),
                    ...eventTrips.entries.map(
                      (entry) => DropdownMenuItem(
                        value: entry.key,
                        child: Text(
                          entry.value,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() => selectedTripId = value!),
                ),
              ),
            ],
          ),
          if (events.isEmpty)
            const ListTile(title: Text('Chưa có sự kiện được ghi nhận'))
          else if (filteredEvents.isEmpty)
            const ListTile(title: Text('Không có sự kiện phù hợp bộ lọc')),
          ...filteredEvents.map((event) {
            final time = DateTime.parse(event['timestamp'] as String)
                .toLocal()
                .toString();
            final latitude = event['latitude'] as num?;
            final longitude = event['longitude'] as num?;
            final location = latitude == null || longitude == null
                ? 'Không có vị trí GPS'
                : '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';
            final type = switch (event['event_type']) {
              'crash' => 'Va chạm mạnh',
              'harshBrake' => 'Phanh gấp',
              'sharpTurn' => 'Cua gắt',
              _ => 'Sự kiện cảm biến',
            };
            return Card(
              child: ListTile(
                leading: const Icon(Icons.warning_amber_rounded),
                title: Text('$type · ${event['trip_code']}'),
                subtitle: Text(
                  '${event['driver_name']}\n${event['message']}\n$time\n$location',
                ),
                isThreeLine: true,
              ),
            );
          }),
        ],
      ),
    );
  }
}
