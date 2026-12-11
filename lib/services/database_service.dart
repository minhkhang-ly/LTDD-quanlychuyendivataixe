import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/fleet_models.dart';
import 'password_hasher.dart';

class DatabaseService {
  DatabaseService._();
  static const int schemaVersion = 5;
  static const String defaultPassword = '123456';
  static const String adminEmail = 'admin@fleet.vn';

  static final instance = DatabaseService._();
  Database? _db;

  /// Bam mat khau theo salt suy ra tu email.
  static String hashPassword(String password, String email) =>
      PasswordHasher.hash(password, saltSeed: email);

  Future<Database> get database async => _db ??= await _open();
  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'fleet_motion.db');
    return openDatabase(
      path,
      version: schemaVersion,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE users(id INTEGER PRIMARY KEY AUTOINCREMENT,email TEXT UNIQUE,password TEXT,name TEXT,role TEXT,license_plate TEXT,phone TEXT,biometric_enabled INTEGER DEFAULT 0)',
        );
        await db.execute(
          'CREATE TABLE sensor_configs(driver_id INTEGER PRIMARY KEY,harsh_brake_threshold REAL,sharp_turn_threshold REAL,crash_threshold REAL,enable_voice_alert INTEGER,enable_sos_auto INTEGER)',
        );
        await db.execute(
          'CREATE TABLE scheduled_trips(id INTEGER PRIMARY KEY AUTOINCREMENT,trip_code TEXT,driver_id INTEGER,origin_name TEXT,origin_lat REAL,origin_lng REAL,dest_name TEXT,dest_lat REAL,dest_lng REAL,scheduled_start_time TEXT,actual_start_time TEXT,end_time TEXT,status TEXT,harsh_brake_count INTEGER DEFAULT 0,sharp_turn_count INTEGER DEFAULT 0,crash_count INTEGER DEFAULT 0,safety_score INTEGER DEFAULT 100)',
        );
        await db.execute(
          'CREATE TABLE motion_events(id INTEGER PRIMARY KEY AUTOINCREMENT,trip_id INTEGER NOT NULL,driver_id INTEGER NOT NULL,event_type TEXT NOT NULL,message TEXT NOT NULL,timestamp TEXT NOT NULL,latitude REAL,longitude REAL)',
        );
        await db.insert('users', {
          'email': adminEmail,
          'password': hashPassword(defaultPassword, adminEmail),
          'name': 'Quản trị viên Điều phối',
          'role': 'ADMIN',
          'license_plate': '',
          'biometric_enabled': 0,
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
          final email = driver['email']!;
          final id = await db.insert('users', {
            'email': email,
            'password': hashPassword(defaultPassword, email),
            'name': driver['name'],
            'role': 'DRIVER',
            'license_plate': '',
            'phone': driver['phone'],
            'biometric_enabled': 0,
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
        if (oldVersion < 4) {
          await db.execute(
            'CREATE TABLE motion_events(id INTEGER PRIMARY KEY AUTOINCREMENT,trip_id INTEGER NOT NULL,driver_id INTEGER NOT NULL,event_type TEXT NOT NULL,message TEXT NOT NULL,timestamp TEXT NOT NULL,latitude REAL,longitude REAL)',
          );
        }
        if (oldVersion < 5) {
          final columns = await db.rawQuery('PRAGMA table_info(users)');
          final hasBiometric = columns.any(
            (column) => column['name'] == 'biometric_enabled',
          );
          if (!hasBiometric) {
            await db.execute(
              'ALTER TABLE users ADD COLUMN biometric_enabled INTEGER DEFAULT 0',
            );
          }
          await _hashLegacyPasswords(db);
        }
      },
    );
  }

  /// Chuyen cac mat khau con luu plaintext (vi du `123456`) sang SHA-256.
  ///
  /// Chi xu ly ban ghi chua o dinh dang `sha256$...`, nen chay lai nhieu lan
  /// van an toan. Ban ghi da bam se duoc giu nguyen.
  Future<void> _hashLegacyPasswords(Database db) async {
    final rows = await db.query('users', columns: ['id', 'email', 'password']);
    for (final row in rows) {
      final stored = row['password'] as String?;
      if (stored == null || stored.isEmpty) continue;
      if (PasswordHasher.isHashed(stored)) continue;
      final email = (row['email'] as String?) ?? '';
      await db.update(
        'users',
        {'password': hashPassword(stored, email)},
        where: 'id=?',
        whereArgs: [row['id']],
      );
    }
  }

  /// Dang nhap bang cach so sanh hash, khong bao gio so sanh plaintext.
  Future<FleetUser?> login(String email, String password) async {
    final user = await findUserByEmail(email);
    if (user == null) return null;
    final db = await database;
    final rows = await db.query(
      'users',
      columns: ['password'],
      where: 'id=?',
      whereArgs: [user.id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final stored = rows.first['password'] as String? ?? '';
    if (!PasswordHasher.verify(password, stored)) return null;

    // Tu nang cap ban ghi plaintext con sot lai ngay khi dang nhap thanh cong.
    if (!PasswordHasher.isHashed(stored)) {
      await db.update(
        'users',
        {'password': hashPassword(password, user.email)},
        where: 'id=?',
        whereArgs: [user.id],
      );
    }
    return user;
  }

  Future<FleetUser?> findUserByEmail(String email) async {
    final r = await (await database).query(
      'users',
      where: 'LOWER(email)=?',
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );
    return r.isEmpty ? null : FleetUser.fromMap(r.first);
  }

  /// Doi mat khau: kiem tra mat khau hien tai bang hash roi luu hash moi.
  Future<bool> changePassword({
    required int userId,
    required String currentPassword,
    required String newPassword,
  }) async {
    if (newPassword.isEmpty) return false;
    final db = await database;
    final rows = await db.query(
      'users',
      columns: ['email', 'password'],
      where: 'id=?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    final email = rows.first['email'] as String? ?? '';
    final stored = rows.first['password'] as String? ?? '';
    if (!PasswordHasher.verify(currentPassword, stored)) return false;
    await db.update(
      'users',
      {'password': hashPassword(newPassword, email)},
      where: 'id=?',
      whereArgs: [userId],
    );
    return true;
  }

  /// Dat lai mat khau sau khi xac thuc OTP (khong can mat khau cu).
  Future<bool> resetPassword({
    required String email,
    required String newPassword,
  }) async {
    if (newPassword.isEmpty) return false;
    final db = await database;
    final normalized = email.trim().toLowerCase();
    final updated = await db.update(
      'users',
      {'password': hashPassword(newPassword, normalized)},
      where: 'LOWER(email)=?',
      whereArgs: [normalized],
    );
    return updated > 0;
  }

  /// Kiem tra mat khau cho fallback sinh trac hoc.
  Future<bool> verifyPassword(String email, String password) async =>
      await login(email, password) != null;

  Future<void> setBiometricEnabled(int userId, bool enabled) async =>
      (await database).update(
        'users',
        {'biometric_enabled': enabled ? 1 : 0},
        where: 'id=?',
        whereArgs: [userId],
      );

  Future<bool> isBiometricEnabled(int userId) async {
    final rows = await (await database).query(
      'users',
      columns: ['biometric_enabled'],
      where: 'id=?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    return (rows.first['biometric_enabled'] as int? ?? 0) == 1;
  }

  Future<List<FleetUser>> usersWithBiometric() async {
    final r = await (await database).query(
      'users',
      where: 'biometric_enabled=?',
      whereArgs: [1],
    );
    return r.map(FleetUser.fromMap).toList();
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
  Future<void> saveMotionEvent({
    required int tripId,
    required int driverId,
    required String eventType,
    required String message,
    required DateTime timestamp,
    double? latitude,
    double? longitude,
  }) async {
    await (await database).insert('motion_events', {
      'trip_id': tripId,
      'driver_id': driverId,
      'event_type': eventType,
      'message': message,
      'timestamp': timestamp.toUtc().toIso8601String(),
      'latitude': latitude,
      'longitude': longitude,
    });
  }

  Future<List<Map<String, Object?>>> motionEvents() async =>
      (await database).rawQuery(
        'SELECT e.*,u.name AS driver_name,t.trip_code FROM motion_events e JOIN users u ON u.id=e.driver_id JOIN scheduled_trips t ON t.id=e.trip_id ORDER BY e.timestamp DESC',
      );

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
