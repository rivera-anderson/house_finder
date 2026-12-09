/// Catálogos fijos usados por filtros y formulario.
const kDistricts = [
  'Miraflores',
  'San Isidro',
  'Barranco',
  'Santiago de Surco',
  'La Molina',
  'San Borja',
  'Magdalena',
  'Jesús María',
];

const kTypes = ['Departamento', 'Casa', 'Loft', 'Penthouse', 'Dúplex'];

const kFeatures = [
  'Piscina',
  'Cochera',
  'Jardín',
  'Terraza',
  'Vista al mar',
  'Pet friendly',
  'Gimnasio',
  'Seguridad 24h',
  'Amoblado',
  'Ascensor',
];

const double kMaxPrice = 1500000;

/// Entidad principal: una propiedad del catálogo (tabla `properties`).
class Property {
  final int? id;
  final String title;
  final String district;
  final String address;
  final String type;
  final int price; // USD
  final int area; // m²
  final int bedrooms;
  final int bathrooms;
  final int parking;
  final List<String> features;
  final String description;
  final String imageUrl;
  final bool isFavorite;
  final DateTime createdAt;

  const Property({
    this.id,
    required this.title,
    required this.district,
    required this.address,
    required this.type,
    required this.price,
    required this.area,
    required this.bedrooms,
    required this.bathrooms,
    required this.parking,
    required this.features,
    required this.description,
    required this.imageUrl,
    this.isFavorite = false,
    required this.createdAt,
  });

  double get pricePerM2 => area == 0 ? 0 : price / area;

  /// Objeto -> fila SQLite.
  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'district': district,
        'address': address,
        'type': type,
        'price': price,
        'area': area,
        'bedrooms': bedrooms,
        'bathrooms': bathrooms,
        'parking': parking,
        'features': features.join('|'),
        'description': description,
        'image_url': imageUrl,
        'is_favorite': isFavorite ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  /// Fila SQLite -> objeto.
  factory Property.fromMap(Map<String, Object?> m) => Property(
        id: m['id'] as int?,
        title: m['title'] as String,
        district: m['district'] as String,
        address: (m['address'] as String?) ?? '',
        type: m['type'] as String,
        price: m['price'] as int,
        area: m['area'] as int,
        bedrooms: m['bedrooms'] as int,
        bathrooms: m['bathrooms'] as int,
        parking: m['parking'] as int,
        features: ((m['features'] as String?) ?? '')
            .split('|')
            .where((e) => e.isNotEmpty)
            .toList(),
        description: (m['description'] as String?) ?? '',
        imageUrl: (m['image_url'] as String?) ?? '',
        isFavorite: (m['is_favorite'] as int? ?? 0) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );

  Property copyWith({int? id, bool? isFavorite}) => Property(
        id: id ?? this.id,
        title: title,
        district: district,
        address: address,
        type: type,
        price: price,
        area: area,
        bedrooms: bedrooms,
        bathrooms: bathrooms,
        parking: parking,
        features: features,
        description: description,
        imageUrl: imageUrl,
        isFavorite: isFavorite ?? this.isFavorite,
        createdAt: createdAt,
      );
}

/// Una comparación guardada (tabla `comparisons`).
class Comparison {
  final int? id;
  final String name;
  final List<int> propertyIds;
  final DateTime createdAt;

  const Comparison({
    this.id,
    required this.name,
    required this.propertyIds,
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'property_ids': propertyIds.join(','),
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory Comparison.fromMap(Map<String, Object?> m) => Comparison(
        id: m['id'] as int?,
        name: m['name'] as String,
        propertyIds: (m['property_ids'] as String)
            .split(',')
            .where((e) => e.isNotEmpty)
            .map(int.parse)
            .toList(),
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );
}

enum SortBy { recent, priceAsc, priceDesc, areaDesc }

const kSortLabels = {
  SortBy.recent: 'Más recientes',
  SortBy.priceAsc: 'Precio: menor a mayor',
  SortBy.priceDesc: 'Precio: mayor a menor',
  SortBy.areaDesc: 'Mayor área',
};

/// Estado de los filtros de búsqueda.
class PropertyFilter {
  String query;
  double minPrice;
  double maxPrice;
  Set<String> districts;
  Set<String> types;
  Set<String> features;
  int minBedrooms;
  SortBy sort;

  PropertyFilter({
    this.query = '',
    this.minPrice = 0,
    this.maxPrice = kMaxPrice,
    Set<String>? districts,
    Set<String>? types,
    Set<String>? features,
    this.minBedrooms = 0,
    this.sort = SortBy.recent,
  })  : districts = districts ?? {},
        types = types ?? {},
        features = features ?? {};

  PropertyFilter copy() => PropertyFilter(
        query: query,
        minPrice: minPrice,
        maxPrice: maxPrice,
        districts: {...districts},
        types: {...types},
        features: {...features},
        minBedrooms: minBedrooms,
        sort: sort,
      );

  /// Cantidad de filtros avanzados activos (para el badge).
  int get activeCount =>
      (minPrice > 0 || maxPrice < kMaxPrice ? 1 : 0) +
      types.length +
      features.length +
      (minBedrooms > 0 ? 1 : 0);
}
