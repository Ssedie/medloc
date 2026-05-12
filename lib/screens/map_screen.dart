import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';
import '../models/facility.dart';

class MapScreen extends StatefulWidget {
  final Facility facility;
  final Position currentPosition;

  const MapScreen({
    super.key,
    required this.facility,
    required this.currentPosition,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  List<LatLng> _routePoints = [];
  String _distance = '';
  String _duration = '';
  bool _isLoadingRoute = true;
  String? _routeError;

  @override
  void initState() {
    super.initState();
    _getRouteFromOSRM();
  }

  Future<void> _getRouteFromOSRM() async {
    final origin =
        '${widget.currentPosition.longitude},${widget.currentPosition.latitude}';
    final destination =
        '${widget.facility.longitude},${widget.facility.latitude}';

    final url =
        'https://router.project-osrm.org/route/v1/driving/$origin;$destination?overview=full&geometries=geojson';

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['routes'] != null && data['routes'].isNotEmpty) {
          final route = data['routes'][0];
          final geometry = route['geometry'];
          final coordinates = geometry['coordinates'] as List;
          final points = coordinates.map<LatLng>((coord) {
            return LatLng(coord[1], coord[0]);
          }).toList();

          final distanceInKm = route['distance'] / 1000;
          final durationInMinutes = route['duration'] / 60;

          setState(() {
            _routePoints = points;
            _distance = '${distanceInKm.toStringAsFixed(1)} km';
            _duration = '${durationInMinutes.toStringAsFixed(0)} mins';
            _isLoadingRoute = false;
          });

          if (points.isNotEmpty) {
            _mapController.fitCamera(
              CameraFit.bounds(
                bounds: LatLngBounds.fromPoints(points),
                padding: const EdgeInsets.all(50),
              ),
            );
          }
        } else {
          _setSimulatedRoute();
        }
      } else {
        _setSimulatedRoute();
      }
    } catch (e) {
      setState(() {
        _routeError = 'Could not fetch route. Using straight line.';
      });
      _setSimulatedRoute();
    }
  }

  void _setSimulatedRoute() {
    final origin = LatLng(
        widget.currentPosition.latitude, widget.currentPosition.longitude);
    final destination =
        LatLng(widget.facility.latitude, widget.facility.longitude);

    final points = <LatLng>[];
    points.add(origin);

    final latStep = (destination.latitude - origin.latitude) / 5;
    final lngStep = (destination.longitude - origin.longitude) / 5;

    for (int i = 1; i <= 4; i++) {
      points.add(LatLng(
        origin.latitude + latStep * i,
        origin.longitude + lngStep * i,
      ));
    }
    points.add(destination);

    final distanceInKm = _calculateDistance(
      origin.latitude,
      origin.longitude,
      destination.latitude,
      destination.longitude,
    );

    setState(() {
      _routePoints = points;
      _distance = '${distanceInKm.toStringAsFixed(1)} km';
      _duration = '${(distanceInKm / 40 * 60).toStringAsFixed(0)} mins';
      _isLoadingRoute = false;
    });
  }

  double _calculateDistance(
      double lat1, double lon1, double lat2, double lon2) {
    const double R = 6371;
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) *
            cos(_toRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  double _toRadians(double degree) {
    return degree * pi / 180;
  }

  void _openExternalMap() async {
    final startLat = widget.currentPosition.latitude;
    final startLon = widget.currentPosition.longitude;

    final endLat = widget.facility.latitude;
    final endLon = widget.facility.longitude;

    final uri = Uri.parse(
      'https://www.openstreetmap.org/directions'
      '?engine=osrm_car'
      '&route=$startLat,$startLon;$endLat,$endLon',
    );

    try {
      await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      print('❌ Launch failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final origin = LatLng(
        widget.currentPosition.latitude, widget.currentPosition.longitude);
    final destination =
        LatLng(widget.facility.latitude, widget.facility.longitude);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.facility.name,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0B2D2A),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_browser),
            onPressed: _openExternalMap,
            tooltip: 'Open in OpenStreetMap',
          ),
        ],
      ),
      body: Column(
        children: [
          // Route error banner
          if (_routeError != null)
            Container(
              padding: const EdgeInsets.all(8),
              color: Colors.orange.shade100,
              child: Row(
                children: [
                  const Icon(Icons.warning, color: Colors.orange),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_routeError!)),
                ],
              ),
            ),

          // Distance & Duration Info Bar
          if (_distance.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              color: Colors.green.shade50,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      Icon(_typeIcon(widget.facility.type),
                          color: _typeColor(widget.facility.type)),
                      const SizedBox(height: 4),
                      Text(
                        widget.facility.type,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      const Icon(Icons.straighten, color: Colors.blue),
                      const SizedBox(height: 4),
                      _isLoadingRoute
                          ? const SizedBox(
                              width: 40,
                              height: 20,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_distance),
                    ],
                  ),
                  Column(
                    children: [
                      const Icon(Icons.timer, color: Colors.orange),
                      const SizedBox(height: 4),
                      _isLoadingRoute
                          ? const SizedBox(
                              width: 40,
                              height: 20,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_duration),
                    ],
                  ),
                ],
              ),
            ),

          // Map
          Expanded(
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: origin,
                initialZoom: 12,
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.medical_locator',
                  tileProvider: NetworkTileProvider(),
                ),
                MarkerLayer(
                  markers: [
                    // Current location marker
                    Marker(
                      point: origin,
                      width: 40,
                      height: 40,
                      child: const Icon(
                        Icons.my_location,
                        color: Colors.blue,
                        size: 35,
                      ),
                    ),
                    // Facility marker
                    Marker(
                      point: destination,
                      width: 40,
                      height: 40,
                      child: Icon(
                        _typeIcon(widget.facility.type),
                        color: _typeColor(widget.facility.type),
                        size: 35,
                      ),
                    ),
                  ],
                ),
                if (_routePoints.isNotEmpty)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _routePoints,
                        color: const Color(0xFF0B9E8A),
                        strokeWidth: 4,
                      ),
                    ],
                  ),
              ],
            ),
          ),

          // Open in OSM Button
          Container(
            padding: const EdgeInsets.all(12),
            color: Colors.white,
            child: ElevatedButton.icon(
              onPressed: _openExternalMap,
              icon: const Icon(Icons.directions_car),
              label: const Text('Open in OpenStreetMap for Turn-by-Turn'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0B9E8A),
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _typeIcon(String type) {
    switch (type) {
      case 'Hospital':
        return Icons.local_hospital;
      case 'Clinic':
        return Icons.medical_services;
      case 'Pharmacy':
        return Icons.local_pharmacy;
      default:
        return Icons.local_hospital;
    }
  }

  Color _typeColor(String type) {
    switch (type) {
      case 'Hospital':
        return Colors.red;
      case 'Clinic':
        return Colors.blue;
      case 'Pharmacy':
        return Colors.green;
      default:
        return Colors.red;
    }
  }
}