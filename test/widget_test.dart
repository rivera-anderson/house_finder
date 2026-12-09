import 'package:flutter_test/flutter_test.dart';
import 'package:house_finder/core/format.dart';
import 'package:house_finder/models/neighborhood.dart';
import 'package:house_finder/models/property.dart';

void main() {
  test('formatea precios', () {
    expect(money(450000), 'US\$ 450,000');
    expect(moneyShort(1250000), 'US\$ 1.25M');
    expect(moneyShort(315000), 'US\$ 315K');
  });

  test('convierte a soles con el tipo de cambio de la API', () {
    Money.penRate.value = 3.5;
    Money.currency.value = Currency.pen;
    expect(money(100000), 'S/ 350,000');
    expect(moneyShort(400000), 'S/ 1.40M');
    Money.currency.value = Currency.usd;
    expect(money(100000), 'US\$ 100,000');
  });

  test('distancia entre dos puntos (Haversine)', () {
    const a = GeoPoint(-12.1211, -77.0297); // Miraflores
    const b = GeoPoint(-12.1497, -77.0213); // Barranco
    final d = a.distanceTo(b);
    expect(d, greaterThan(3000));
    expect(d, lessThan(3600));
  });

  test('Property se convierte a fila SQLite y de vuelta', () {
    final p = Property(
      id: 1,
      title: 'Test',
      district: 'Barranco',
      address: 'Calle 1',
      type: 'Loft',
      price: 200000,
      area: 100,
      bedrooms: 1,
      bathrooms: 1,
      parking: 0,
      features: ['Terraza', 'Pet friendly'],
      description: '',
      imageUrl: '',
      createdAt: DateTime(2026, 1, 1),
    );
    final back = Property.fromMap(p.toMap());
    expect(back.features, ['Terraza', 'Pet friendly']);
    expect(back.pricePerM2, 2000);
  });
}
