import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Punto geográfico simple (latitud, longitud).
class GeoPoint {
  final double lat;
  final double lon;
  const GeoPoint(this.lat, this.lon);

  /// Distancia en metros (fórmula de Haversine).
  double distanceTo(GeoPoint o) {
    const r = 6371000.0;
    final dLat = _rad(o.lat - lat);
    final dLon = _rad(o.lon - lon);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat)) * math.cos(_rad(o.lat)) * math.sin(dLon / 2) * math.sin(dLon / 2);
    return 2 * r * math.asin(math.sqrt(a));
  }

  static double _rad(double d) => d * math.pi / 180;

  Map<String, Object?> toJson() => {'lat': lat, 'lon': lon};
  factory GeoPoint.fromJson(Map<String, dynamic> j) =>
      GeoPoint((j['lat'] as num).toDouble(), (j['lon'] as num).toDouble());
}

/// Centro aproximado de cada distrito: respaldo si la geocodificación falla.
const kDistrictCenters = {
  'Miraflores': GeoPoint(-12.1211, -77.0297),
  'San Isidro': GeoPoint(-12.0977, -77.0365),
  'Barranco': GeoPoint(-12.1497, -77.0213),
  'Santiago de Surco': GeoPoint(-12.1390, -76.9930),
  'La Molina': GeoPoint(-12.0866, -76.9365),
  'San Borja': GeoPoint(-12.1006, -76.9989),
  'Magdalena': GeoPoint(-12.0907, -77.0716),
  'Jesús María': GeoPoint(-12.0773, -77.0480),
};
const kLimaCenter = GeoPoint(-12.0464, -77.0428);

/// Clima actual (Open-Meteo).
class Weather {
  final double temperature;
  final double feelsLike;
  final int humidity;
  final double wind;
  final int code;
  final bool isDay;
  const Weather({
    required this.temperature,
    required this.feelsLike,
    required this.humidity,
    required this.wind,
    required this.code,
    required this.isDay,
  });

  factory Weather.fromJson(Map<String, dynamic> j) {
    final c = j['current'] as Map<String, dynamic>;
    return Weather(
      temperature: (c['temperature_2m'] as num).toDouble(),
      feelsLike: ((c['apparent_temperature'] ?? c['temperature_2m']) as num).toDouble(),
      humidity: (c['relative_humidity_2m'] as num? ?? 0).round(),
      wind: (c['wind_speed_10m'] as num? ?? 0).toDouble(),
      code: (c['weather_code'] as num? ?? 0).toInt(),
      isDay: (c['is_day'] as num? ?? 1) == 1,
    );
  }

  /// Descripción en español según el código WMO.
  String get label => switch (code) {
        0 => 'Despejado',
        1 || 2 => 'Parcialmente nublado',
        3 => 'Nublado',
        45 || 48 => 'Neblina',
        51 || 53 || 55 || 56 || 57 => 'Garúa',
        61 || 63 || 65 || 66 || 67 => 'Lluvia',
        71 || 73 || 75 || 77 => 'Nieve',
        80 || 81 || 82 => 'Chubascos',
        95 || 96 || 99 => 'Tormenta',
        _ => 'Variable',
      };

  IconData get icon => switch (code) {
        0 => isDay ? Icons.wb_sunny_rounded : Icons.nightlight_round,
        1 || 2 => isDay ? Icons.wb_cloudy_rounded : Icons.nights_stay_rounded,
        3 => Icons.cloud_rounded,
        45 || 48 => Icons.foggy,
        51 || 53 || 55 || 56 || 57 => Icons.grain_rounded,
        61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => Icons.water_drop_rounded,
        71 || 73 || 75 || 77 => Icons.ac_unit_rounded,
        95 || 96 || 99 => Icons.thunderstorm_rounded,
        _ => Icons.cloud_queue_rounded,
      };
}

/// Calidad del aire (Open-Meteo Air Quality, índice US AQI).
class AirQuality {
  final int aqi;
  final double? pm25;
  const AirQuality(this.aqi, this.pm25);

  factory AirQuality.fromJson(Map<String, dynamic> j) {
    final c = j['current'] as Map<String, dynamic>;
    return AirQuality((c['us_aqi'] as num).round(), (c['pm2_5'] as num?)?.toDouble());
  }

  String get label => aqi <= 50
      ? 'Buena'
      : aqi <= 100
          ? 'Moderada'
          : aqi <= 150
              ? 'Regular'
              : 'Mala';

  Color get color => aqi <= 50
      ? const Color(0xFF5E6B55)
      : aqi <= 100
          ? const Color(0xFFC9962B)
          : const Color(0xFFD9502B);
}

/// Categorías de lugares cercanos que buscamos en OpenStreetMap.
enum PlaceCategory {
  park('Parques', Icons.park_rounded, Color(0xFF5E6B55)),
  school('Colegios', Icons.school_rounded, Color(0xFF3F5A8A)),
  health('Salud', Icons.local_hospital_rounded, Color(0xFFD9502B)),
  market('Súper', Icons.shopping_basket_rounded, Color(0xFFC9962B)),
  food('Comida', Icons.restaurant_rounded, Color(0xFF8A5A7A));

  final String label;
  final IconData icon;
  final Color color;
  const PlaceCategory(this.label, this.icon, this.color);

  /// Traduce las etiquetas OSM de un elemento a una categoría.
  static PlaceCategory? fromTags(Map<String, dynamic> t) {
    final amenity = t['amenity'];
    if (t['leisure'] == 'park') return park;
    if (const ['school', 'kindergarten', 'college', 'university'].contains(amenity)) return school;
    if (const ['hospital', 'clinic', 'pharmacy', 'doctors'].contains(amenity)) return health;
    if (const ['supermarket', 'convenience'].contains(t['shop'])) return market;
    if (const ['restaurant', 'cafe'].contains(amenity)) return food;
    return null;
  }
}

/// Un lugar cercano (de la API Overpass de OpenStreetMap).
class Place {
  final String name;
  final PlaceCategory category;
  final GeoPoint point;
  final double distance; // metros

  const Place(this.name, this.category, this.point, this.distance);

  /// Minutos caminando (~80 m por minuto).
  int get walkMinutes => math.max(1, (distance / 80).round());

  Map<String, Object?> toJson() =>
      {'name': name, 'cat': category.name, ...point.toJson(), 'd': distance};

  factory Place.fromJson(Map<String, dynamic> j) => Place(
        j['name'] as String,
        PlaceCategory.values.byName(j['cat'] as String),
        GeoPoint.fromJson(j),
        (j['d'] as num).toDouble(),
      );
}

/// Resumen de lugares + puntaje de "qué tan completo es el barrio".
class Surroundings {
  final List<Place> places; // ordenados por distancia
  final bool fromCache;
  const Surroundings(this.places, {this.fromCache = false});

  List<Place> of(PlaceCategory c) => places.where((p) => p.category == c).toList();
  int count(PlaceCategory c) => places.where((p) => p.category == c).length;

  /// Puntaje 0–100: suma por categoría con un tope (para no premiar 200 restaurantes).
  int get score {
    const caps = {
      PlaceCategory.park: (3, 25),
      PlaceCategory.school: (3, 15),
      PlaceCategory.health: (4, 20),
      PlaceCategory.market: (3, 20),
      PlaceCategory.food: (12, 20),
    };
    var total = 0.0;
    caps.forEach((cat, v) => total += math.min(count(cat), v.$1) / v.$1 * v.$2);
    return total.round();
  }

  String get scoreLabel => score >= 80
      ? 'Todo a la mano'
      : score >= 60
          ? 'Muy completo'
          : score >= 40
              ? 'Bien servido'
              : 'Tranquilo y residencial';
}
