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
    String path = join(await getDatabasesPath(), 'mediseena.db');
    return await openDatabase(
      path,
      version: 3,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE facilities(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        address TEXT NOT NULL,
        phone TEXT NOT NULL,
        services TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        addedBy INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE users(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE session(
        id INTEGER PRIMARY KEY,
        user_id INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE deleted_facilities (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT,
        type TEXT,
        latitude REAL,
        longitude REAL,
        deletedBy INTEGER
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Add the missing addedBy column to existing installations
      await db.execute(
        'ALTER TABLE facilities ADD COLUMN addedBy INTEGER NOT NULL DEFAULT 0'
      );
    }
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS deleted_facilities (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT,
          type TEXT,
          latitude REAL,
          longitude REAL,
          deletedBy INTEGER
        )
      ''');
    }

  }

  // ── Facilities ────────────────────────────────────────────
  Future<int> insertFacility(Facility facility, int userId) async {
    final db = await database;

    return await db.insert('facilities', {
      ...facility.toMap(),
      'addedBy': userId,
    });
  }

  Future<int> restoreFacility(Facility facility, int userId) async {
    final db = await database;

    return await db.insert('facilities', {
      'id': facility.id, // important for true undo
      'name': facility.name,
      'type': facility.type,
      'address': facility.address,
      'phone': facility.phone,
      'services': facility.services,
      'latitude': facility.latitude,
      'longitude': facility.longitude,
      'addedBy': userId,
    });
  }

  Future<List<Facility>> getFacilities() async {
    final db = await database;
    final maps = await db.query('facilities', orderBy: 'name ASC');
    return List.generate(maps.length, (i) => Facility.fromMap(maps[i]));
  }

  Future<int> deleteFacility(int id, int userId, Facility facility) async {
    final db = await database;

    // 1. Log to deleted_facilities FIRST
    await db.insert('deleted_facilities', {
      'name': facility.name,
      'type': facility.type,
      'latitude': facility.latitude,
      'longitude': facility.longitude,
      'deletedBy': userId,
    });

    // 2. Then delete from main table
    return await db.delete(
      'facilities',
      where: 'id = ?',
      whereArgs: [id],
    );
  }


  // ── Users ─────────────────────────────────────────────────
  Future<bool> registerUser(User user) async {
    final db = await database;
    try {
      await db.insert('users', user.toMap());
      return true;
    } catch (e) {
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

  Future<void> logout() async {
    final db = await database;
    await db.delete('session');
  }

  Future<List<Facility>> getAddedFacilitiesByUser(
      int userId) async {
    final db = await database;

    final result = await db.query(
      'facilities',
      where: 'addedBy = ?',
      whereArgs: [userId],
    );

    return result.map((e) => Facility.fromMap(e)).toList();
  }

  Future<List<Facility>> getDeletedFacilitiesByUser(
      int userId) async {
    final db = await database;

    final result = await db.query(
      'deleted_facilities',
      where: 'deletedBy = ?',
      whereArgs: [userId],
    );

    return result.map((e) => Facility.fromMap(e)).toList();
  }

  Future<void> clearSession() async {
    final db = await database;
    await db.delete('session');
  }
}