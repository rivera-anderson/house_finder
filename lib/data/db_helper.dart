import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/property.dart';
import 'seed.dart';

/// Capa de datos: todo el CRUD de SQLite vive aquí.
///
///  C  -> insertProperty / insertComparison
///  R  -> properties (con filtros), propertyById, favorites, propertiesByIds, comparisons
///  U  -> updateProperty / toggleFavorite / renameComparison
///  D  -> deleteProperty / deleteComparison
///
/// Además guarda en la tabla `api_cache` las respuestas de las APIs públicas
/// (tipo de cambio, coordenadas, lugares cercanos) para que funcionen sin internet.
class DBHelper {
  DBHelper._();
  static final DBHelper instance = DBHelper._();

  static const _dbName = 'house_finder.db';
  static const _dbVersion = 2; // v2: tabla api_cache

  /// Se incrementa en cada escritura para que las pantallas se refresquen.
  static final changes = ValueNotifier<int>(0);
  void _notify() => changes.value++;

  Database? _db;
  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      // Si el celular ya tenía la base v1, solo se agrega la tabla nueva (no se pierden datos).
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createApiCache(db);
      },
      onCreate: (db, version) async {
        await _createApiCache(db);
        await db.execute('''
          CREATE TABLE properties (
            id          INTEGER PRIMARY KEY AUTOINCREMENT,
            title       TEXT    NOT NULL,
            district    TEXT    NOT NULL,
            address     TEXT,
            type        TEXT    NOT NULL,
            price       INTEGER NOT NULL,
            area        INTEGER NOT NULL,
            bedrooms    INTEGER NOT NULL,
            bathrooms   INTEGER NOT NULL,
            parking     INTEGER NOT NULL DEFAULT 0,
            features    TEXT,
            description TEXT,
            image_url   TEXT,
            is_favorite INTEGER NOT NULL DEFAULT 0,
            created_at  INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE comparisons (
            id           INTEGER PRIMARY KEY AUTOINCREMENT,
            name         TEXT    NOT NULL,
            property_ids TEXT    NOT NULL,
            created_at   INTEGER NOT NULL
          )
        ''');
        // Catálogo de demostración
        final batch = db.batch();
        for (final p in seedProperties()) {
          batch.insert('properties', p.toMap()..remove('id'));
        }
        await batch.commit(noResult: true);
      },
    );
  }

  static Future<void> _createApiCache(Database db) => db.execute('''
        CREATE TABLE IF NOT EXISTS api_cache (
          key        TEXT    PRIMARY KEY,
          value      TEXT    NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');

  // ───────────────────────── PROPERTIES ─────────────────────────

  /// CREATE
  Future<int> insertProperty(Property p) async {
    final d = await db;
    final id = await d.insert('properties', p.toMap()..remove('id'));
    _notify();
    return id;
  }

  /// READ con filtros por precio, ubicación y características.
  Future<List<Property>> properties(PropertyFilter f) async {
    final d = await db;
    final where = <String>[];
    final args = <Object?>[];

    final q = f.query.trim();
    if (q.isNotEmpty) {
      where.add('(title LIKE ? OR district LIKE ? OR address LIKE ? OR type LIKE ?)');
      args.addAll(['%$q%', '%$q%', '%$q%', '%$q%']);
    }
    if (f.minPrice > 0) {
      where.add('price >= ?');
      args.add(f.minPrice.round());
    }
    if (f.maxPrice < kMaxPrice) {
      where.add('price <= ?');
      args.add(f.maxPrice.round());
    }
    if (f.districts.isNotEmpty) {
      where.add('district IN (${List.filled(f.districts.length, '?').join(',')})');
      args.addAll(f.districts);
    }
    if (f.types.isNotEmpty) {
      where.add('type IN (${List.filled(f.types.length, '?').join(',')})');
      args.addAll(f.types);
    }
    if (f.minBedrooms > 0) {
      where.add('bedrooms >= ?');
      args.add(f.minBedrooms);
    }
    for (final feat in f.features) {
      where.add('features LIKE ?');
      args.add('%$feat%');
    }

    final orderBy = switch (f.sort) {
      SortBy.recent => 'created_at DESC',
      SortBy.priceAsc => 'price ASC',
      SortBy.priceDesc => 'price DESC',
      SortBy.areaDesc => 'area DESC',
    };

    final rows = await d.query(
      'properties',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: orderBy,
    );
    return rows.map(Property.fromMap).toList();
  }

  Future<int> countProperties() async {
    final d = await db;
    final r = await d.rawQuery('SELECT COUNT(*) AS c FROM properties');
    return Sqflite.firstIntValue(r) ?? 0;
  }

  Future<Property?> propertyById(int id) async {
    final d = await db;
    final rows = await d.query('properties', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Property.fromMap(rows.first);
  }

  Future<List<Property>> favorites() async {
    final d = await db;
    final rows = await d.query('properties', where: 'is_favorite = 1', orderBy: 'title ASC');
    return rows.map(Property.fromMap).toList();
  }

  /// Devuelve las propiedades en el mismo orden de [ids].
  Future<List<Property>> propertiesByIds(List<int> ids) async {
    if (ids.isEmpty) return [];
    final d = await db;
    final rows = await d.query(
      'properties',
      where: 'id IN (${List.filled(ids.length, '?').join(',')})',
      whereArgs: ids,
    );
    final map = {for (final r in rows) r['id'] as int: Property.fromMap(r)};
    return [for (final id in ids) if (map[id] != null) map[id]!];
  }

  /// UPDATE
  Future<void> updateProperty(Property p) async {
    final d = await db;
    await d.update('properties', p.toMap()..remove('id'), where: 'id = ?', whereArgs: [p.id]);
    _notify();
  }

  Future<void> toggleFavorite(Property p) async {
    final d = await db;
    await d.update(
      'properties',
      {'is_favorite': p.isFavorite ? 0 : 1},
      where: 'id = ?',
      whereArgs: [p.id],
    );
    _notify();
  }

  /// DELETE
  Future<void> deleteProperty(int id) async {
    final d = await db;
    await d.delete('properties', where: 'id = ?', whereArgs: [id]);
    _notify();
  }

  // ───────────────────────── COMPARISONS ─────────────────────────

  Future<int> insertComparison(String name, List<int> ids) async {
    final d = await db;
    final id = await d.insert(
      'comparisons',
      Comparison(name: name, propertyIds: ids, createdAt: DateTime.now()).toMap()..remove('id'),
    );
    _notify();
    return id;
  }

  Future<List<Comparison>> comparisons() async {
    final d = await db;
    final rows = await d.query('comparisons', orderBy: 'created_at DESC');
    return rows.map(Comparison.fromMap).toList();
  }

  Future<void> renameComparison(int id, String name) async {
    final d = await db;
    await d.update('comparisons', {'name': name}, where: 'id = ?', whereArgs: [id]);
    _notify();
  }

  Future<void> deleteComparison(int id) async {
    final d = await db;
    await d.delete('comparisons', where: 'id = ?', whereArgs: [id]);
    _notify();
  }

  // ───────────────────────── API CACHE ─────────────────────────
  // No llama a _notify(): guardar caché no debe recargar las pantallas.

  /// Devuelve el JSON guardado para [key] si no es más viejo que [maxAge].
  Future<String?> cacheGet(String key, {Duration? maxAge}) async {
    final d = await db;
    final rows = await d.query('api_cache', where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    final updated = DateTime.fromMillisecondsSinceEpoch(rows.first['updated_at'] as int);
    if (maxAge != null && DateTime.now().difference(updated) > maxAge) return null;
    return rows.first['value'] as String;
  }

  Future<void> cachePut(String key, String value) async {
    final d = await db;
    await d.insert(
      'api_cache',
      {'key': key, 'value': value, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
