import 'package:flutter/foundation.dart';

/// Moneda en la que se muestran los precios (se guardan siempre en USD).
enum Currency { usd, pen }

/// Estado global de moneda + tipo de cambio (viene de la API pública ExchangeRate-API).
class Money {
  Money._();

  static final currency = ValueNotifier<Currency>(Currency.usd);

  /// Soles por 1 dólar. `null` mientras no se haya descargado nunca.
  static final penRate = ValueNotifier<double?>(null);

  /// Fecha en que la API actualizó el tipo de cambio.
  static DateTime? rateUpdated;

  static bool get inSoles => currency.value == Currency.pen && penRate.value != null;

  static void toggle() {
    if (penRate.value == null) return;
    currency.value = currency.value == Currency.usd ? Currency.pen : Currency.usd;
  }

  static String get symbol => inSoles ? 'S/' : 'US\$';
  static num convert(num usd) => inSoles ? usd * penRate.value! : usd;
}

String _thousands(num value) {
  final s = value.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// Formatea un precio (guardado en USD) en la moneda elegida:
/// 450000 -> "US$ 450,000"  ó  "S/ 1,687,500".
String money(num usd) => '${Money.symbol} ${_thousands(Money.convert(usd))}';

/// Formato corto: 450000 -> "US$ 450K", 1250000 -> "US$ 1.25M".
String moneyShort(num usd) {
  final value = Money.convert(usd);
  final sym = Money.symbol;
  if (value >= 1000000) {
    final m = value / 1000000;
    final txt = m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toStringAsFixed(2);
    return '$sym ${txt}M';
  }
  return '$sym ${(value / 1000).round()}K';
}

String two(int n) => n.toString().padLeft(2, '0');
