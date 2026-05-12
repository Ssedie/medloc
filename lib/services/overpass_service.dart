import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/facility.dart';

class OverpassService {
  static const String _baseUrl = 'https://overpass-api.de/api/interpreter';

  Future<List<Facility>> fetchNearbyFacilities({
    required double latitude,
    required double longitude,
    double radiusMeters = 5000,
  }) async {
    final query = '''
[out:json][timeout:30];
(
  nwr["amenity"~"hospital|clinic|doctors|pharmacy"](around:$radiusMeters,$latitude,$longitude);
  nwr["healthcare"~"hospital|clinic|pharmacy"](around:$radiusMeters,$latitude,$longitude);
);
out center;
''';

    print('🔍 Fetching from Overpass at ($latitude, $longitude)...');

    try {
      final response = await http
          .post(
            Uri.parse(_baseUrl),
            headers: {
              'Content-Type': 'application/x-www-form-urlencoded',
              'User-Agent': 'MedicalLocatorApp/1.0 (Flutter; contact@medical-locator.app)',
              'Accept': 'application/json',
            },
            body: 'data=${Uri.encodeComponent(query)}',
          )
          .timeout(const Duration(seconds: 30));

      print('📡 Overpass response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final elements = data['elements'] as List;

        print('📦 Raw elements returned: ${elements.length}');

        final List<Facility> facilities = [];

        for (final element in elements) {
          double? lat;
          double? lon;

          if (element['type'] == 'node') {
            lat = element['lat']?.toDouble();
            lon = element['lon']?.toDouble();
          } else if (element['type'] == 'way') {
            lat = element['center']?['lat']?.toDouble();
            lon = element['center']?['lon']?.toDouble();
          }

          if (lat == null || lon == null) continue;

          final tags = element['tags'] ?? {};
          final name = tags['name'] ??
              tags['name:en'] ??
              tags['operator'];

          // Allow unnamed facilities with a placeholder name
          final displayName = (name == null || name.toString().trim().isEmpty)
              ? _defaultName(tags['amenity'] ?? tags['healthcare'] ?? 'facility')
              : name.toString().trim();

          final amenity =
              tags['amenity'] ?? tags['healthcare'] ?? '';
          String type;
          if (amenity == 'hospital') {
            type = 'Hospital';
          } else if (amenity == 'pharmacy') {
            type = 'Pharmacy';
          } else {
            type = 'Clinic';
          }

          final addressParts = <String>[];
          if (tags['addr:housenumber'] != null)
            addressParts.add(tags['addr:housenumber']);
          if (tags['addr:street'] != null)
            addressParts.add(tags['addr:street']);
          if (tags['addr:city'] != null)
            addressParts.add(tags['addr:city']);
          if (tags['addr:province'] != null)
            addressParts.add(tags['addr:province']);
          final address = addressParts.isNotEmpty
              ? addressParts.join(', ')
              : 'La Union, Philippines';

          final phone = tags['phone'] ??
              tags['contact:phone'] ??
              tags['telephone'] ??
              'N/A';

          final servicesList = <String>[];
          if (tags['emergency'] == 'yes') servicesList.add('Emergency');
          if (tags['healthcare:speciality'] != null)
            servicesList.add(tags['healthcare:speciality']);
          if (servicesList.isEmpty) servicesList.add(_defaultServices(type));
          final services = servicesList.join(', ');

          facilities.add(Facility(
            name: displayName,
            type: type,
            address: address,
            phone: phone.toString(),
            services: services,
            latitude: lat,
            longitude: lon,
          ));
        }

        print('✅ Parsed facilities: ${facilities.length}');
        return facilities;
      } else {
        print('❌ Overpass error body: ${response.body}');
        throw Exception('Overpass API error: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Exception: $e');
      throw Exception('Failed to fetch facilities: $e');
    }
  }

  String _defaultName(String type) {
    switch (type) {
      case 'hospital':
        return 'Unnamed Hospital';
      case 'pharmacy':
        return 'Unnamed Pharmacy';
      default:
        return 'Unnamed Clinic';
    }
  }

  String _defaultServices(String type) {
    switch (type) {
      case 'Hospital':
        return 'Emergency, General Medicine, Surgery';
      case 'Clinic':
        return 'General Consultation, Outpatient Care';
      case 'Pharmacy':
        return 'Prescription Drugs, OTC Medicines';
      default:
        return 'Medical Services';
    }
  }
}