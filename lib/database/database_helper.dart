import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/facility.dart';
import '../models/user.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'medical_locator.db');
    return await openDatabase(
      path,
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // Facilities table
    await db.execute('''
      CREATE TABLE facilities(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        address TEXT NOT NULL,
        phone TEXT NOT NULL,
        services TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL
      )
    ''');

    // Cache metadata table
    await db.execute('''
      CREATE TABLE cache_meta(
        id INTEGER PRIMARY KEY,
        last_fetched INTEGER NOT NULL,
        fetch_lat REAL NOT NULL,
        fetch_lon REAL NOT NULL
      )
    ''');

    // Users table
    await db.execute('''
      CREATE TABLE users(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password TEXT NOT NULL
      )
    ''');

    // Session table — stores currently logged in user id
    await db.execute('''
      CREATE TABLE session(
        id INTEGER PRIMARY KEY,
        user_id INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS users(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          email TEXT NOT NULL UNIQUE,
          password TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS session(
          id INTEGER PRIMARY KEY,
          user_id INTEGER NOT NULL
        )
      ''');
    }
  }

  // ── Cache ─────────────────────────────────────────────────
  Future<bool> isCacheFresh(double lat, double lon) async {
    final db = await database;
    final meta = await db.query('cache_meta', limit: 1);
    if (meta.isEmpty) return false;

    final lastFetched = meta.first['last_fetched'] as int;
    final fetchLat = meta.first['fetch_lat'] as double;
    final fetchLon = meta.first['fetch_lon'] as double;

    final ageMs = DateTime.now().millisecondsSinceEpoch - lastFetched;
    final isRecent = ageMs < const Duration(hours: 1).inMilliseconds;
    final latDiff = (fetchLat - lat).abs();
    final lonDiff = (fetchLon - lon).abs();
    final isNearby = latDiff < 0.02 && lonDiff < 0.02;

    return isRecent && isNearby;
  }

  Future<void> cacheFacilities(
      List<Facility> facilities, double lat, double lon) async {
    final db = await database;
    await db.delete('facilities');
    await db.delete('cache_meta');
    for (final facility in facilities) {
      await db.insert('facilities', facility.toMap());
    }
    if (facilities.isNotEmpty) {
      await db.insert('cache_meta', {
        'id': 1,
        'last_fetched': DateTime.now().millisecondsSinceEpoch,
        'fetch_lat': lat,
        'fetch_lon': lon,
      });
    }
  }

  // ── Facilities ────────────────────────────────────────────
  Future<List<Facility>> getFacilities() async {
    final db = await database;
    final maps = await db.query('facilities');
    return List.generate(maps.length, (i) => Facility.fromMap(maps[i]));
  }

  Future<List<Facility>> searchFacilities(String keyword) async {
    final db = await database;
    final maps = await db.query(
      'facilities',
      where: 'name LIKE ? OR type LIKE ? OR services LIKE ? OR address LIKE ?',
      whereArgs: [
        '%$keyword%',
        '%$keyword%',
        '%$keyword%',
        '%$keyword%',
      ],
    );
    return List.generate(maps.length, (i) => Facility.fromMap(maps[i]));
  }

  Future<bool> isEmpty() async {
    final db = await database;
    final result =
        await db.rawQuery('SELECT COUNT(*) as count FROM facilities');
    return (result.first['count'] as int) == 0;
  }

  // ── Users ─────────────────────────────────────────────────
  Future<bool> registerUser(User user) async {
    final db = await database;
    try {
      await db.insert('users', user.toMap());
      return true;
    } catch (e) {
      // email UNIQUE constraint failed = already registered
      return false;
    }
  }

  Future<User?> loginUser(String email, String password) async {
    final db = await database;
    final maps = await db.query(
      'users',
      where: 'email = ? AND password = ?',
      whereArgs: [email.trim().toLowerCase(), password],
    );
    if (maps.isEmpty) return null;
    return User.fromMap(maps.first);
  }

  Future<User?> getUserById(int id) async {
    final db = await database;
    final maps = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isEmpty) return null;
    return User.fromMap(maps.first);
  }

  // ── Session ───────────────────────────────────────────────
  Future<void> saveSession(int userId) async {
    final db = await database;
    await db.delete('session');
    await db.insert('session', {'id': 1, 'user_id': userId});
  }

  Future<User?> getSessionUser() async {
    final db = await database;
    final session = await db.query('session', limit: 1);
    if (session.isEmpty) return null;
    final userId = session.first['user_id'] as int;
    return getUserById(userId);
  }

  Future<void> clearSession() async {
    final db = await database;
    await db.delete('session');
  }
}