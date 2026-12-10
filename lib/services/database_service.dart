import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/fleet_models.dart';
import '../models/trip_record.dart';

class DatabaseService {
  DatabaseService._();
  static final instance = DatabaseService._();
  Database? _db;
  Future<Database> get database async => _db ??= await _open();
  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'fleet_motion.db');
    return openDatabase(
      path,
      version: 3,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE users(id INTEGER PRIMARY KEY AUTOINCREMENT,email TEXT UNIQUE,password TEXT,name TEXT,role TEXT,license_plate TEXT,phone TEXT)',
        );
        await db.execute(
          'CREATE TABLE sensor_configs(driver_id INTEGER PRIMARY KEY,harsh_brake_threshold REAL,sharp_turn_threshold REAL,crash_threshold REAL,enable_voice_alert INTEGER,enable_sos_auto INTEGER)',
        );
        await db.execute(
          'CREATE TABLE scheduled_trips(id INTEGER PRIMARY KEY AUTOINCREMENT,trip_code TEXT,driver_id INTEGER,origin_name TEXT,origin_lat REAL,origin_lng REAL,dest_name TEXT,dest_lat REAL,dest_lng REAL,scheduled_start_time TEXT,actual_start_time TEXT,end_time TEXT,status TEXT,harsh_brake_count INTEGER DEFAULT 0,sharp_turn_count INTEGER DEFAULT 0,crash_count INTEGER DEFAULT 0,safety_score INTEGER DEFAULT 100)',
        );
        await db.insert('users', {
          'email': 'admin@fleet.vn',
          'password': '123456',
          'name': 'Quản trị viên Điều phối',
          'role': 'ADMIN',
          'license_plate': '',
        });
        final drivers = [
          {
            'name': 'Lê Phước Hoàng Lân',
            'email': 'lan08126@gmail.com',
            'phone': '0932092294',
          },
          {
            'name': 'Đỗ Huy An',
            'email': 'dohuyan.dmcl@gmail.com',
            'phone': '0368567902',
          },
          {
            'name': 'Lý Minh Khang',
            'email': 'lyminhkhang45@gmail.com',
            'phone': '0823401025',
          },
        ];
        final ids = <int>[];
        for (final driver in drivers) {
          final id = await db.insert('users', {
            'email': driver['email'],
            'password': '123456',
            'name': driver['name'],
            'role': 'DRIVER',
            'license_plate': '',
            'phone': driver['phone'],
          });
          ids.add(id);
          await db.insert('sensor_configs', {
            'driver_id': id,
            'harsh_brake_threshold': 6.5,
            'sharp_turn_threshold': 3.0,
            'crash_threshold': 22.0,
            'enable_voice_alert': 1,
            'enable_sos_auto': 1,
          });
        }
        final d1 = ids.first;
        final now = DateTime.now();
        await db.insert('scheduled_trips', {
          'trip_code': 'TRP-2026-001',
          'driver_id': d1,
          'origin_name': 'Kho Thủ Đức',
          'origin_lat': 10.8505,
          'origin_lng': 106.7719,
          'dest_name': 'Cảng Cát Lái',
          'dest_lat': 10.7667,
          'dest_lng': 106.7889,
          'scheduled_start_time': now
              .subtract(const Duration(minutes: 5))
              .toIso8601String(),
          'status': 'SCHEDULED',
        });
        await db.insert('scheduled_trips', {
          'trip_code': 'TRP-2026-002',
          'driver_id': d1,
          'origin_name': 'Bến xe Miền Đông Mới',
          'origin_lat': 10.8794,
          'origin_lng': 106.8142,
          'dest_name': 'Sân bay Tân Sơn Nhất',
          'dest_lat': 10.8185,
          'dest_lng': 106.6588,
          'scheduled_start_time': now
              .add(const Duration(hours: 2))
              .toIso8601String(),
          'status': 'SCHEDULED',
        });
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE users ADD COLUMN phone TEXT');
          final oldDrivers = await db.query(
            'users',
            columns: ['id'],
            where: 'role = ?',
            whereArgs: ['DRIVER'],
          );
          for (final row in oldDrivers) {
            final id = row['id'];
            await db.delete(
              'scheduled_trips',
              where: 'driver_id = ?',
              whereArgs: [id],
            );
            await db.delete(
              'sensor_configs',
              where: 'driver_id = ?',
              whereArgs: [id],
            );
            await db.delete('users', where: 'id = ?', whereArgs: [id]);
          }
          final drivers = [
            {
              'name': 'Lê Phước Hoàng Lân',
              'email': 'lan08126@gmail.com',
              'phone': '0932092294',
            },
            {
              'name': 'Đỗ Huy An',
              'email': 'dohuyan.dmcl@gmail.com',
              'phone': '0368567902',
            },
            {
              'name': 'Lý Minh Khang',
              'email': 'lyminhkhang45@gmail.com',
              'phone': '0823401025',
            },
          ];
          for (final driver in drivers) {
            final id = await db.insert('users', {
              'email': driver['email'],
              'password': '123456',
              'name': driver['name'],
              'role': 'DRIVER',
              'license_plate': '',
              'phone': driver['phone'],
            });
            await db.insert('sensor_configs', {
              'driver_id': id,
              'harsh_brake_threshold': 6.5,
              'sharp_turn_threshold': 3.0,
              'crash_threshold': 22.0,
              'enable_voice_alert': 1,
              'enable_sos_auto': 1,
            });
          }
        }
        if (oldVersion < 3) {
          await db.execute(
            'ALTER TABLE scheduled_trips ADD COLUMN crash_count INTEGER DEFAULT 0',
          );
        }
      },
    );
  }

  Future<FleetUser?> login(String email, String password) async {
    final r = await (await database).query(
      'users',
      where: 'email=? AND password=?',
      whereArgs: [email.trim(), password],
      limit: 1,
    );
    return r.isEmpty ? null : FleetUser.fromMap(r.first);
  }

  Future<List<FleetUser>> drivers() async {
    final r = await (await database).query(
      'users',
      where: 'role=?',
      whereArgs: ['DRIVER'],
    );
    return r.map(FleetUser.fromMap).toList();
  }

  Future<List<ScheduledTrip>> trips({int? driverId}) async {
    final db = await database;
    final r = await db.rawQuery(
      'SELECT t.*,u.name driver_name,u.email driver_email FROM scheduled_trips t JOIN users u ON u.id=t.driver_id ${driverId == null ? '' : 'WHERE t.driver_id=?'} ORDER BY t.scheduled_start_time',
      driverId == null ? [] : [driverId],
    );
    return r.map(ScheduledTrip.fromMap).toList();
  }

  Future<SensorConfig> config(int id) async {
    final db = await database;
    final r = await db.query(
      'sensor_configs',
      where: 'driver_id=?',
      whereArgs: [id],
      limit: 1,
    );
    return r.isEmpty
        ? SensorConfig(driverId: id)
        : SensorConfig.fromMap(r.first);
  }

  Future<void> saveConfig(SensorConfig c) async => (await database).insert(
    'sensor_configs',
    c.toMap(),
    conflictAlgorithm: ConflictAlgorithm.replace,
  );
  Future<List<TripRecord>> getAllTrips() async => [];
  Future<int> deleteTrip(int id) async => 0;

  Future<int> createTrip(Map<String, Object?> values) async =>
      (await database).insert('scheduled_trips', values);
  Future<void> setTripStart(int id) async => (await database).update(
    'scheduled_trips',
    {
      'status': 'IN_PROGRESS',
      'actual_start_time': DateTime.now().toIso8601String(),
    },
    where: 'id=?',
    whereArgs: [id],
  );
  Future<void> finishTrip(
    int id, {
    required int brakes,
    required int turns,
    required int crashes,
    required int score,
  }) async => (await database).update(
    'scheduled_trips',
    {
      'status': 'COMPLETED',
      'end_time': DateTime.now().toIso8601String(),
      'harsh_brake_count': brakes,
      'sharp_turn_count': turns,
      'crash_count': crashes,
      'safety_score': score,
    },
    where: 'id=?',
    whereArgs: [id],
  );
}
