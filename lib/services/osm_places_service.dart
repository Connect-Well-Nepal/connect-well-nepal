import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:connect_well_nepal/models/place_model.dart';
import 'package:connect_well_nepal/services/location_service.dart';

/// OSM Places Service - Uses OpenStreetMap Overpass API (FREE, works worldwide!)
///
/// This is a free alternative to Google Places API that works globally
class OSMPlacesService {
  static final OSMPlacesService _instance = OSMPlacesService._internal();
  factory OSMPlacesService() => _instance;
  OSMPlacesService._internal();

  // Multiple Overpass API endpoints for redundancy
  static const List<String> _overpassUrls = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
  ];

  final LocationService _locationService = LocationService();

  // Cache
  List<PlaceModel> _cachedPlaces = [];
  DateTime? _lastFetch;
  double? _lastLat;
  double? _lastLng;
  int _currentUrlIndex = 0;

  List<PlaceModel> get cachedPlaces => _cachedPlaces;

  /// Fetch nearby healthcare facilities (hospitals, clinics, doctors)
  /// Works anywhere in the world!
  Future<List<PlaceModel>> getNearbyHealthcare({
    int radiusMeters = 5000,
    bool forceRefresh = false,
  }) async {
    try {
      // Get current location
      final position = await _locationService.getCurrentLocation();
      if (position == null) {
        throw Exception('Location access is required.');
      }

      final lat = position.latitude;
      final lng = position.longitude;

      // Check cache (valid for 5 minutes and same location within ~100m)
      if (!forceRefresh &&
          _cachedPlaces.isNotEmpty &&
          _lastFetch != null &&
          _lastLat != null &&
          _lastLng != null &&
          DateTime.now().difference(_lastFetch!).inMinutes < 5 &&
          _isNearby(lat, lng, _lastLat!, _lastLng!)) {
        debugPrint('OSM: Using cached data (${_cachedPlaces.length} places)');
        return _cachedPlaces;
      }

      debugPrint('OSM: Fetching healthcare near $lat, $lng');

      // Simplified query for faster response (hospitals and clinics only)
      final query =
          '''
[out:json][timeout:15];
(
  node["amenity"="hospital"](around:$radiusMeters,$lat,$lng);
  node["amenity"="clinic"](around:$radiusMeters,$lat,$lng);
  way["amenity"="hospital"](around:$radiusMeters,$lat,$lng);
  way["amenity"="clinic"](around:$radiusMeters,$lat,$lng);
);
out center;
''';

      // Try multiple endpoints with retry
      http.Response? response;
      String? lastError;

      for (int attempt = 0; attempt < _overpassUrls.length; attempt++) {
        final urlIndex = (_currentUrlIndex + attempt) % _overpassUrls.length;
        final url = _overpassUrls[urlIndex];

        try {
          debugPrint(
            'OSM: Trying endpoint ${urlIndex + 1}/${_overpassUrls.length}',
          );

          response = await http
              .post(
                Uri.parse(url),
                headers: {'Content-Type': 'application/x-www-form-urlencoded'},
                body: {'data': query},
              )
              .timeout(const Duration(seconds: 15));

          if (response.statusCode == 200) {
            _currentUrlIndex = urlIndex; // Remember working endpoint
            break;
          } else {
            lastError = 'Status ${response.statusCode}';
            debugPrint(
              'OSM: Endpoint $urlIndex returned ${response.statusCode}',
            );
          }
        } catch (e) {
          lastError = e.toString();
          debugPrint('OSM: Endpoint $urlIndex failed: $e');
        }
      }

      if (response == null || response.statusCode != 200) {
        debugPrint('OSM: All endpoints failed. Last error: $lastError');
        throw Exception('Map service unavailable.');
      }

      final data = json.decode(response.body);
      final elements = data['elements'] as List? ?? [];

      debugPrint('OSM: Found ${elements.length} places');

      if (elements.isEmpty) {
        return [];
      }

      final places = <PlaceModel>[];

      for (final element in elements) {
        try {
          final tags = element['tags'] as Map<String, dynamic>? ?? {};
          final name =
              tags['name'] ??
              tags['name:en'] ??
              tags['brand'] ??
              _getGenericName(tags);

          // Get coordinates (for ways, use center)
          double placeLat, placeLng;
          if (element['type'] == 'way' && element['center'] != null) {
            placeLat = (element['center']['lat'] as num).toDouble();
            placeLng = (element['center']['lon'] as num).toDouble();
          } else {
            placeLat = (element['lat'] as num?)?.toDouble() ?? lat;
            placeLng = (element['lon'] as num?)?.toDouble() ?? lng;
          }

          // Calculate distance
          final distance = _locationService.calculateDistance(
            placeLat,
            placeLng,
          );

          // Determine type
          final types = _getPlaceTypes(tags);

          places.add(
            PlaceModel(
              placeId: 'osm_${element['id']}',
              name: name,
              address: _buildAddress(tags),
              latitude: placeLat,
              longitude: placeLng,
              isOpen: tags['opening_hours'] == '24/7',
              phone: (tags['phone'] ?? tags['contact:phone'])?.toString(),
              types: types,
              distanceKm: distance,
            ),
          );
        } catch (e) {
          debugPrint('OSM: Error parsing place: $e');
        }
      }

      // Sort by distance
      places.sort(
        (a, b) => (a.distanceKm ?? 999).compareTo(b.distanceKm ?? 999),
      );

      _cachedPlaces = places;
      _lastFetch = DateTime.now();
      _lastLat = lat;
      _lastLng = lng;

      return places;
    } catch (e) {
      debugPrint('OSM fetch error: $e');
      rethrow;
    }
  }

  /// Check if two locations are nearby (within ~100m)
  bool _isNearby(double lat1, double lng1, double lat2, double lng2) {
    const threshold = 0.001; // ~100m
    return (lat1 - lat2).abs() < threshold && (lng1 - lng2).abs() < threshold;
  }

  /// Get generic name based on place type
  String _getGenericName(Map<String, dynamic> tags) {
    final amenity = tags['amenity'];
    final healthcare = tags['healthcare'];

    if (amenity == 'hospital' || healthcare == 'hospital') return 'Hospital';
    if (amenity == 'clinic' || healthcare == 'clinic') return 'Medical Clinic';
    if (amenity == 'doctors' || healthcare == 'doctor') {
      return 'Doctor\'s Office';
    }
    if (amenity == 'pharmacy') return 'Pharmacy';
    if (healthcare == 'centre') return 'Healthcare Center';
    return 'Healthcare Facility';
  }

  /// Get place types from OSM tags
  List<String> _getPlaceTypes(Map<String, dynamic> tags) {
    final types = <String>[];
    final amenity = tags['amenity'];
    final healthcare = tags['healthcare'];

    if (amenity == 'hospital' || healthcare == 'hospital') {
      types.add('hospital');
    }
    if (amenity == 'clinic' ||
        healthcare == 'clinic' ||
        healthcare == 'centre') {
      types.add('clinic');
    }
    if (amenity == 'doctors' || healthcare == 'doctor') {
      types.add('doctor');
    }
    if (amenity == 'pharmacy') {
      types.add('pharmacy');
    }

    return types.isEmpty ? ['clinic'] : types;
  }

  String _buildAddress(Map<String, dynamic> tags) {
    final parts = <String>[];

    if (tags['addr:housenumber'] != null && tags['addr:street'] != null) {
      parts.add('${tags['addr:housenumber']} ${tags['addr:street']}');
    } else if (tags['addr:street'] != null) {
      parts.add(tags['addr:street']);
    }

    if (tags['addr:city'] != null) {
      parts.add(tags['addr:city']);
    } else if (tags['addr:town'] != null) {
      parts.add(tags['addr:town']);
    } else if (tags['addr:suburb'] != null) {
      parts.add(tags['addr:suburb']);
    }

    if (tags['addr:district'] != null) {
      parts.add(tags['addr:district']);
    } else if (tags['addr:state'] != null) {
      parts.add(tags['addr:state']);
    }

    if (tags['addr:country'] != null) {
      parts.add(tags['addr:country']);
    }

    if (parts.isEmpty) {
      if (tags['operator'] != null) return tags['operator'];
      if (tags['description'] != null) return tags['description'];
      return 'Address not available';
    }

    return parts.join(', ');
  }
}
