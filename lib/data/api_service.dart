import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/format.dart';
import '../models/neighborhood.dart';
import '../models/property.dart';
import 'db_helper.dart';

/// Consumo de APIs públicas (gratis, sin API key):
///
///  • ExchangeRate-API  → tipo de cambio USD → PEN           open.er-api.com
///  • Open-Meteo        → clima actual y calidad del aire    api.open-meteo.com
///  • Nominatim (OSM)   → dirección → coordenadas            nominatim.openstreetmap.org
///  • Overpass (OSM)    → parques, colegios, salud… cerca     overpass-api.de
///
/// Las respuestas que cambian poco se guardan en SQLite (tabla `api_cache`),
/// así la app sigue mostrando datos aunque no haya internet.
class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  final _client = http.Client();
  final _db = DBHelper.instance;
  final _geoMemo = <String, GeoPoint>{};

  /// Nominatim pide identificar la app. En web el navegador no deja cambiar el User-Agent.
  Map<String, String> get _headers =>
      kIsWeb ? const {} : const {'User-Agent': 'HouseFinder/1.0 (proyecto academico Tecsup)'};

  Future<dynamic> _getJson(Uri uri, {Duration timeout = const Duration(seconds: 12)}) async {
    final res = await _client.get(uri, headers: _headers).timeout(timeout);
    if (res.statusCode != 200) throw ApiException('HTTP ${res.statusCode} en ${uri.host}');
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  // ───────────────────────── TIPO DE CAMBIO ─────────────────────────

  /// Carga el tipo de cambio: primero lo guardado en SQLite (instantáneo) y luego la API.
  Future<void> loadExchangeRate() async {
    const key = 'fx:USD:PEN';
    final cached = await _db.cacheGet(key);
    if (cached != null) _applyRate(jsonDecode(cached) as Map<String, dynamic>);
    try {
      final j = await _getJson(Uri.parse('https://open.er-api.com/v6/latest/USD')) as Map<String, dynamic>;
      if (j['result'] != 'success') throw ApiException('Respuesta inválida');
      final data = {
        'rate': (j['rates']['PEN'] as num).toDouble(),
        'updated': (j['time_last_update_unix'] as num? ?? 0).toInt(),
      };
      _applyRate(data);
      await _db.cachePut(key, jsonEncode(data));
    } catch (e) {
      debugPrint('Tipo de cambio sin conexión: $e');
    }
  }

  void _applyRate(Map<String, dynamic> d) {
    final unix = (d['updated'] as num? ?? 0).toInt();
    Money.rateUpdated = unix == 0 ? null : DateTime.fromMillisecondsSinceEpoch(unix * 1000);
    Money.penRate.value = (d['rate'] as num).toDouble();
  }

  // ───────────────────────── CLIMA ─────────────────────────

  Future<Weather> weather(GeoPoint p) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '${p.lat}',
      'longitude': '${p.lon}',
      'current': 'temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,is_day',
      'timezone': 'America/Lima',
    });
    return Weather.fromJson(await _getJson(uri) as Map<String, dynamic>);
  }

  Future<AirQuality?> airQuality(GeoPoint p) async {
    try {
      final uri = Uri.https('air-quality-api.open-meteo.com', '/v1/air-quality', {
        'latitude': '${p.lat}',
        'longitude': '${p.lon}',
        'current': 'us_aqi,pm2_5',
        'timezone': 'America/Lima',
      });
      return AirQuality.fromJson(await _getJson(uri) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Calidad del aire no disponible: $e');
      return null; // es un dato extra: si falla, simplemente no se muestra
    }
  }

  // ───────────────────────── GEOCODIFICACIÓN ─────────────────────────

  /// Convierte la dirección de la propiedad en coordenadas.
  /// Si Nominatim no la encuentra (o queda lejos del distrito), usa el centro del distrito.
  Future<GeoPoint> locate(Property p) async {
    final key = 'geo:${p.address}|${p.district}'.toLowerCase();
    final memo = _geoMemo[key];
    if (memo != null) return memo;

    final fallback = kDistrictCenters[p.district] ?? kLimaCenter;
    final cached = await _db.cacheGet(key);
    if (cached != null) return _geoMemo[key] = GeoPoint.fromJson(jsonDecode(cached) as Map<String, dynamic>);

    var point = fallback;
    if (p.address.trim().isNotEmpty) {
      try {
        final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
          'q': '${p.address}, ${p.district}, Lima, Perú',
          'format': 'jsonv2',
          'limit': '1',
          'countrycodes': 'pe',
        });
        final list = await _getJson(uri) as List<dynamic>;
        if (list.isNotEmpty) {
          final hit = list.first as Map<String, dynamic>;
          final found = GeoPoint(double.parse(hit['lat'].toString()), double.parse(hit['lon'].toString()));
          // Validación: si cae a más de 5 km del distrito, probablemente es otra calle homónima.
          if (found.distanceTo(fallback) < 5000) point = found;
        }
        await _db.cachePut(key, jsonEncode(point.toJson()));
      } catch (e) {
        debugPrint('Geocodificación falló, uso el centro del distrito: $e');
      }
    }
    return _geoMemo[key] = point;
  }

  // ───────────────────────── LUGARES CERCANOS ─────────────────────────

  /// Radio de búsqueda de lugares cercanos (metros).
  static const radius = 600;

  /// Varios servidores públicos de Overpass: se consultan a la vez y gana el primero que responda.
  static const _overpassServers = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
  ];

  /// Lugares cercanos. Se cachean 7 días en SQLite.
  /// 1° Overpass (varios servidores en paralelo) → 2° Nominatim (plan B) → 3° caché vieja.
  Future<Surroundings> surroundings(GeoPoint c) async {
    final key = 'places:${c.lat.toStringAsFixed(4)},${c.lon.toStringAsFixed(4)}:$radius';
    final fresh = await _db.cacheGet(key, maxAge: const Duration(days: 7));
    if (fresh != null) return Surroundings(_decodePlaces(fresh));

    List<Place> places = const [];
    try {
      places = await _overpassRace(c);
    } catch (e) {
      debugPrint('Overpass falló: $e');
    }
    if (places.isEmpty) {
      try {
        places = await _nominatimNearby(c);
      } catch (e) {
        debugPrint('Nominatim (plan B) falló: $e');
      }
    }
    if (places.isNotEmpty) {
      await _db.cachePut(key, jsonEncode([for (final p in places) p.toJson()]));
      return Surroundings(places);
    }
    // Sin internet: usa lo último guardado aunque tenga más de 7 días.
    final stale = await _db.cacheGet(key);
    if (stale != null) return Surroundings(_decodePlaces(stale), fromCache: true);
    throw ApiException('No se pudo consultar OpenStreetMap');
  }

  Future<List<Place>> _overpassRace(GeoPoint c) {
    final a = 'around:$radius,${c.lat},${c.lon}';
    // Consulta liviana: áreas (nwr) solo donde hace falta; el resto como puntos (node).
    final query = '[out:json][timeout:15];('
        'nwr($a)["leisure"="park"];'
        'nwr($a)["amenity"~"^(school|kindergarten|college|university|hospital|clinic)\$"];'
        'node($a)["amenity"~"^(pharmacy|doctors|restaurant|cafe)\$"];'
        'nwr($a)["shop"="supermarket"];'
        'node($a)["shop"="convenience"];'
        ');out tags center 400;';

    final done = Completer<List<Place>>();
    var failures = 0;
    for (final server in _overpassServers) {
      final uri = Uri.parse(server).replace(queryParameters: {'data': query});
      _client.get(uri, headers: _headers).timeout(const Duration(seconds: 18)).then((res) {
        if (res.statusCode != 200) throw ApiException('HTTP ${res.statusCode}');
        final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final places = _parseOverpass(j, c);
        if (places.isEmpty) throw ApiException('respuesta vacía');
        if (!done.isCompleted) done.complete(places);
      }).catchError((Object e) {
        debugPrint('Overpass $server: $e');
        failures++;
        if (failures == _overpassServers.length && !done.isCompleted) {
          done.completeError(ApiException('Ningún servidor Overpass respondió'));
        }
      });
    }
    return done.future;
  }

  /// Plan B: busca cada tipo de lugar con Nominatim dentro de un cuadrado alrededor de la casa.
  /// Respeta la política de Nominatim (máx. 1 petición por segundo).
  Future<List<Place>> _nominatimNearby(GeoPoint c) async {
    final dLat = radius / 111320;
    final dLon = radius / (111320 * math.cos(c.lat * math.pi / 180));
    final viewbox = '${c.lon - dLon},${c.lat + dLat},${c.lon + dLon},${c.lat - dLat}';
    const terms = ['park', 'school', 'pharmacy', 'hospital', 'supermarket', 'restaurant', 'cafe'];

    final out = <Place>[];
    final seen = <String>{};
    for (final t in terms) {
      try {
        final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
          'q': t,
          'format': 'jsonv2',
          'viewbox': viewbox,
          'bounded': '1',
          'limit': '15',
        });
        final list = await _getJson(uri, timeout: const Duration(seconds: 8)) as List<dynamic>;
        for (final raw in list) {
          final m = raw as Map<String, dynamic>;
          final cat = PlaceCategory.fromTags({m['category'].toString(): m['type']});
          if (cat == null) continue;
          final pt = GeoPoint(double.parse(m['lat'].toString()), double.parse(m['lon'].toString()));
          final name = (m['name'] as String?)?.trim();
          final label = (name == null || name.isEmpty) ? _unnamed(cat) : name;
          if (!seen.add('${cat.name}|$label')) continue;
          out.add(Place(label, cat, pt, c.distanceTo(pt)));
        }
      } catch (e) {
        debugPrint('Nominatim "$t": $e');
      }
      await Future<void>.delayed(const Duration(milliseconds: 1100));
    }
    out.sort((a, b) => a.distance.compareTo(b.distance));
    return out;
  }

  List<Place> _parseOverpass(Map<String, dynamic> j, GeoPoint origin) {
    final out = <Place>[];
    final seen = <String>{};
    for (final raw in (j['elements'] as List<dynamic>? ?? const [])) {
      final e = raw as Map<String, dynamic>;
      final tags = (e['tags'] as Map?)?.cast<String, dynamic>() ?? const {};
      final cat = PlaceCategory.fromTags(tags);
      if (cat == null) continue;
      final center = e['type'] == 'node' ? e : e['center'] as Map<String, dynamic>?;
      if (center == null || center['lat'] == null) continue;
      final pt = GeoPoint((center['lat'] as num).toDouble(), (center['lon'] as num).toDouble());
      final name = (tags['name'] as String?)?.trim();
      final label = (name == null || name.isEmpty) ? _unnamed(cat) : name;
      // Evita duplicados (p. ej. un parque mapeado como punto y como área)
      if (!seen.add('${cat.name}|$label|${pt.lat.toStringAsFixed(3)}')) continue;
      out.add(Place(label, cat, pt, origin.distanceTo(pt)));
    }
    out.sort((a, b) => a.distance.compareTo(b.distance));
    return out;
  }

  static String _unnamed(PlaceCategory c) => switch (c) {
        PlaceCategory.park => 'Parque sin nombre',
        PlaceCategory.school => 'Centro educativo',
        PlaceCategory.health => 'Centro de salud',
        PlaceCategory.market => 'Tienda / minimarket',
        PlaceCategory.food => 'Restaurante o café',
      };

  List<Place> _decodePlaces(String s) => [
        for (final m in jsonDecode(s) as List<dynamic>) Place.fromJson(m as Map<String, dynamic>),
      ];
}

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}
