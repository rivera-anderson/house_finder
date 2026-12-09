# House Finder — explorador inmobiliario

App Flutter para descubrir, filtrar, guardar y comparar propiedades.
El catálogo se guarda localmente en **SQLite** (`sqflite`) y el apartado **"El barrio"** consume **APIs públicas** en vivo.

## Después de actualizar el código

```powershell
flutter pub get        # descarga el paquete nuevo: http
flutter run -d chrome  # web
flutter run            # celular Android conectado por USB
```

## Correrla en tu celular Android (Windows)

1. Abre la carpeta del proyecto en PowerShell.
2. En tu celular activa **Opciones de desarrollador → Depuración USB** y conéctalo por USB (acepta el aviso "¿Permitir depuración USB?").
3. Abre PowerShell dentro de la carpeta y ejecuta una sola vez:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\setup.ps1
   ```
   Esto genera la carpeta `android/`, agrega el permiso de Internet (para las fotos y las fuentes) y descarga las dependencias.
4. Comprueba que Flutter ve tu celular y córrela:
   ```powershell
   flutter devices
   flutter run
   ```
5. ¿Quieres instalar un APK sin cable? `flutter build apk --release`, y luego pasa al celular el archivo `build\app\outputs\flutter-apk\app-release.apk`.

> La primera vez necesita Internet para descargar las fotos de demo y las tipografías (Fraunces + Inter). Si una foto no carga, aparece un fondo de respaldo.

## Funcionalidades

| Módulo | Qué hace |
|---|---|
| **Explorar** | Catálogo de 14 propiedades de demo en Lima, búsqueda en vivo, chips por distrito y filtros avanzados (rango de precio, tipo, dormitorios, características, orden). |
| **Detalle** | Foto con transición Hero, precio por m², ficha técnica, características, editar, eliminar y comparar. |
| **Publicar / Editar** | Formulario validado: galería de fotos o URL, distrito, tipo, precio, área, ambientes y características. |
| **Guardados** | Favoritos guardados en SQLite (`is_favorite`); desliza para quitar uno. |
| **Comparar** | Hasta 3 propiedades lado a lado. Resalta el mejor valor por fila y te dice cuál tiene el mejor precio por m². Las comparaciones se pueden **guardar, abrir, renombrar y eliminar** en SQLite. |

## APIs públicas (gratis, sin API key)

| API | Para qué | Dónde se ve |
|---|---|---|
| **ExchangeRate-API** (`open.er-api.com`) | Tipo de cambio USD → PEN | Interruptor **US$ / S/** arriba en Explorar; todos los precios cambian a soles |
| **Open-Meteo** (`api.open-meteo.com`) | Clima actual (temperatura, sensación, humedad, viento) | Chip "LIMA 19°" en Explorar y tarjeta de clima en Detalle |
| **Open-Meteo Air Quality** | Índice de calidad del aire (US AQI) | Pastilla "Aire Buena · 32" en la tarjeta de clima |
| **Nominatim** (OpenStreetMap) | Dirección → coordenadas | Ubica la propiedad en el mapa (si no la encuentra, usa el centro del distrito) |
| **Overpass** (OpenStreetMap) | Parques, colegios, salud, súper y comida a 600 m (3 servidores en paralelo; plan B con Nominatim) | Lista de lugares con minutos caminando + **puntaje del barrio** |
| **Esri World Street Map** (tiles públicos, sin key) | Imágenes del mapa | Mapa del Detalle (hecho a mano, se arrastra y tiene zoom) |

Todo está en **`lib/data/api_service.dart`** (paquete `http`). Puntos para explicar:
- **Peticiones HTTP + JSON**: `http.get` / `http.post`, `jsonDecode` y modelos con `fromJson` en `lib/models/neighborhood.dart`.
- **Manejo de errores**: `timeout`, código HTTP, 3 servidores Overpass consultados a la vez (gana el más rápido), plan B con Nominatim y botón **Reintentar**.
- **Caché en SQLite** (tabla `api_cache`, base v2 con `onUpgrade`): el tipo de cambio, las coordenadas y los lugares se guardan, así la app funciona **sin internet** con lo último descargado.
- **Carga en paralelo**: clima, aire y lugares se piden a la vez y cada bloque aparece apenas llega (con skeletons mientras tanto).
- **Distancias**: fórmula de Haversine en `GeoPoint.distanceTo`; minutos caminando a ~80 m/min.

## El CRUD en SQLite (para la presentación)

Todo está en **`lib/data/db_helper.dart`**.

**Tablas** (se crean en `onCreate`, junto con los datos de demo):

```sql
properties (id, title, district, address, type, price, area, bedrooms,
            bathrooms, parking, features, description, image_url,
            is_favorite, created_at)
comparisons (id, name, property_ids, created_at)
api_cache   (key, value, updated_at)   -- respuestas de las APIs públicas
```

| Operación | Método | Dónde se usa |
|---|---|---|
| **C**reate | `insertProperty`, `insertComparison` | Botón **+** → `FormScreen`; "Guardar" en Comparar |
| **R**ead | `properties(filter)` — arma el `WHERE` dinámico con precio, distrito, tipo, dormitorios y `features LIKE ?` | Explorar |
| | `propertyById`, `favorites`, `propertiesByIds`, `comparisons` | Detalle, Guardados, Comparar |
| **U**pdate | `updateProperty`, `toggleFavorite`, `renameComparison` | Editar, corazón, renombrar |
| **D**elete | `deleteProperty`, `deleteComparison` | Botón papelera (con confirmación), menú ⋯ |

Detalles que puedes explicar:
- **Consultas parametrizadas** (`whereArgs`): evitan inyección SQL.
- **Mapeo objeto ↔ fila**: `Property.toMap()` y `Property.fromMap()` en `lib/models/property.dart`. Las características se guardan como texto separado por `|`.
- **Refresco reactivo**: `DBHelper.changes` es un `ValueNotifier` que aumenta en cada escritura; las pantallas lo escuchan y vuelven a consultar.
- **Singleton**: `DBHelper.instance` abre la base una sola vez (`house_finder.db`).

## Estructura

```
lib/
├─ main.dart                 # App + navegación flotante + bandeja de comparación
├─ core/   theme.dart, format.dart
├─ models/ property.dart     # Property, Comparison, PropertyFilter
│          neighborhood.dart # GeoPoint, Weather, AirQuality, Place
├─ data/   db_helper.dart    # CRUD SQLite + caché de APIs
│          api_service.dart  # APIs públicas (http)
│          seed.dart         # catálogo de demo
│          compare_store.dart
├─ screens/ explore, detail, form, saved, compare
└─ widgets/ common, property_card, filter_sheet,
            mini_map, neighborhood_section   # mapa y apartado "El barrio"
```
