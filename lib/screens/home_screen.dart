import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:ui';
import '../database/database_helper.dart';
import '../models/facility.dart';
import '../models/user.dart';
import '../screens/login_screen.dart';
import '../services/overpass_service.dart';
import '../screens/facility_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  final User user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final OverpassService _overpassService = OverpassService();
  final MapController _mapController = MapController();

  List<Facility> _facilities = [];
  List<Facility> _filteredFacilities = [];
  Position? _currentPosition;
  LatLng? _initialCameraPosition;

  bool _isLoadingMap = true;
  bool _isFetchingData = false;
  String? _fetchError;

  String _selectedFilter = 'All';
  final List<String> _filterOptions = [
    'All',
    'Hospital',
    'Clinic',
    'Pharmacy'
  ];
  final TextEditingController _searchController = TextEditingController();
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();

  Facility? _selectedFacility;

  static const _teal = Color(0xFF0B9E8A);
  static const _darkText = Color(0xFF0B2D2A);
  static const _subText = Color(0xFF6B8F8C);

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ));
    _init();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _sheetController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    await _getCurrentLocation();
    if (_currentPosition != null) await _loadFacilities();
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Sign Out',
            style: TextStyle(fontWeight: FontWeight.w700)),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel',
                style: TextStyle(color: Color(0xFF6B8F8C))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0B9E8A),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await DatabaseHelper().clearSession();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isLoadingMap = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() => _isLoadingMap = false);
        return;
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() => _isLoadingMap = false);
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        setState(() => _isLoadingMap = false);
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
        timeLimit: const Duration(seconds: 10),
      );
      setState(() {
        _currentPosition = position;
        _initialCameraPosition = LatLng(position.latitude, position.longitude);
        _isLoadingMap = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingMap = false;
        _initialCameraPosition = const LatLng(16.6044, 120.3195);
      });
    }
  }

  Future<void> _loadFacilities() async {
    setState(() {
      _isFetchingData = true;
      _fetchError = null;
    });
    final lat = _currentPosition?.latitude ?? 16.6044;
    final lon = _currentPosition?.longitude ?? 120.3195;
    try {
      final cacheIsFresh = await _dbHelper.isCacheFresh(lat, lon);
      if (cacheIsFresh) {
        final cached = await _dbHelper.getFacilities();
        setState(() {
          _facilities = cached;
          _isFetchingData = false;
        });
        _applyFilter();
        return;
      }
      final fetched = await _overpassService.fetchNearbyFacilities(
        latitude: lat,
        longitude: lon,
        radiusMeters: 5000,
      );
      await _dbHelper.cacheFacilities(fetched, lat, lon);
      setState(() {
        _facilities = fetched;
        _isFetchingData = false;
      });
      _applyFilter();
    } catch (e) {
      final cached = await _dbHelper.getFacilities();
      setState(() {
        _facilities = cached;
        _isFetchingData = false;
        _fetchError =
            cached.isEmpty ? 'Could not load facilities.' : 'Showing cached data.';
      });
      _applyFilter();
    }
  }

  void _applyFilter() {
    final keyword = _searchController.text.toLowerCase();
    setState(() {
      _filteredFacilities = _facilities.where((f) {
        final matchesType =
            _selectedFilter == 'All' || f.type == _selectedFilter;
        final matchesSearch = keyword.isEmpty ||
            f.name.toLowerCase().contains(keyword) ||
            f.address.toLowerCase().contains(keyword) ||
            f.services.toLowerCase().contains(keyword);
        return matchesType && matchesSearch;
      }).toList();
    });
  }

  void _recenterMap() {
    if (_currentPosition != null) {
      _mapController.move(
        LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
        15,
      );
    }
  }

  void _focusOnFacility(Facility facility) {
    _mapController.move(LatLng(facility.latitude, facility.longitude), 16);
    setState(() => _selectedFacility = facility);
    // Collapse sheet a bit so map is visible
    _sheetController.animateTo(
      0.15,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  void _openDetail(Facility facility) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FacilityDetailScreen(
          facility: facility,
          currentPosition: _currentPosition,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // ── Full screen map ──
          _buildFullMap(),

          // ── Top bar (translucent) ──
          _buildTopBar(),

          // ── Recenter button ──
          _buildRecenterButton(),

          // ── Loading overlay ──
          if (_isLoadingMap) _buildLoadingOverlay(),

          // ── Bottom sheet ──
          _buildBottomSheet(),
        ],
      ),
    );
  }

  // ── Full Map ──────────────────────────────────────────────
  Widget _buildFullMap() {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter:
            _initialCameraPosition ?? const LatLng(16.6044, 120.3195),
        initialZoom: 14,
        onTap: (_, __) => setState(() => _selectedFacility = null),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.medical_locator',
          tileProvider: NetworkTileProvider(),
        ),
        MarkerLayer(
          markers: [
            // Current location
            if (_currentPosition != null)
              Marker(
                point: LatLng(
                    _currentPosition!.latitude, _currentPosition!.longitude),
                width: 48,
                height: 48,
                child: Container(
                  decoration: BoxDecoration(
                    color: _teal,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: _teal.withOpacity(0.4),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.person,
                      color: Colors.white, size: 22),
                ),
              ),

            // Facility markers
            ..._filteredFacilities.map((facility) {
              final isSelected = _selectedFacility?.id == facility.id;
              final color = _typeColor(facility.type);
              return Marker(
                point: LatLng(facility.latitude, facility.longitude),
                width: isSelected ? 52 : 38,
                height: isSelected ? 52 : 38,
                child: GestureDetector(
                  onTap: () => _focusOnFacility(facility),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      color: isSelected ? color : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: color,
                        width: isSelected ? 0 : 2.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: color.withOpacity(isSelected ? 0.5 : 0.25),
                          blurRadius: isSelected ? 14 : 6,
                          spreadRadius: isSelected ? 2 : 0,
                        ),
                      ],
                    ),
                    child: Icon(
                      _typeIcon(facility.type),
                      color: isSelected ? Colors.white : color,
                      size: isSelected ? 26 : 18,
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ],
    );
  }

  // ── Top Bar ───────────────────────────────────────────────
  Widget _buildTopBar() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.88),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withOpacity(0.6),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Logo + Name
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: _teal,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Stack(
                      alignment: Alignment.center,
                      children: [
                        Icon(Icons.location_on,
                            color: Colors.white, size: 18),
                        Positioned(
                          bottom: 8,
                          child: Icon(Icons.add,
                              color: Colors.white, size: 8),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  RichText(
                    text: const TextSpan(
                      children: [
                        TextSpan(
                          text: 'Medi',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _darkText,
                            letterSpacing: -0.3,
                          ),
                        ),
                        TextSpan(
                          text: 'seena',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _teal,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Search field
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => _applyFilter(),
                      style: const TextStyle(
                          fontSize: 13,
                          color: _darkText,
                          fontWeight: FontWeight.w500),
                      decoration: InputDecoration(
                        hintText: 'Search facilities...',
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: _subText.withOpacity(0.7),
                        ),
                        prefixIcon: const Icon(Icons.search_rounded,
                            color: _teal, size: 18),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? GestureDetector(
                                onTap: () {
                                  _searchController.clear();
                                  _applyFilter();
                                },
                                child: const Icon(Icons.cancel_rounded,
                                    color: _subText, size: 16),
                              )
                            : null,
                        filled: true,
                        fillColor: const Color(0xFFF0FAFA),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                            vertical: 8, horizontal: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Profile/logout avatar
                  GestureDetector(
                    onTap: _logout,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FAFA),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _teal.withOpacity(0.3),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          widget.user.name[0].toUpperCase(),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _teal,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Recenter Button ───────────────────────────────────────
  Widget _buildRecenterButton() {
    return Positioned(
      right: 14,
      bottom: 220,
      child: Column(
        children: [
          // Refresh data
          GestureDetector(
            onTap: () async {
              await _dbHelper.cacheFacilities([], 0, 0);
              _loadFacilities();
            },
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: _isFetchingData
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: _teal),
                    )
                  : const Icon(Icons.refresh_rounded,
                      color: _teal, size: 22),
            ),
          ),
          const SizedBox(height: 10),
          // Recenter
          GestureDetector(
            onTap: _recenterMap,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(Icons.my_location_rounded,
                  color: _teal, size: 22),
            ),
          ),
        ],
      ),
    );
  }

  // ── Loading Overlay ───────────────────────────────────────
  Widget _buildLoadingOverlay() {
    return Container(
      color: Colors.white,
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: _teal, strokeWidth: 2),
            SizedBox(height: 16),
            Text(
              'Getting your location...',
              style: TextStyle(
                  color: _subText,
                  fontSize: 14,
                  fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  // ── Bottom Sheet ──────────────────────────────────────────
  Widget _buildBottomSheet() {
    return DraggableScrollableSheet(
      controller: _sheetController,
      initialChildSize: 0.12,
      minChildSize: 0.08,
      maxChildSize: 0.75,
      snap: true,
      snapSizes: const [0.12, 0.45, 0.75],
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 20,
                offset: Offset(0, -4),
              ),
            ],
          ),
          child: CustomScrollView(
            controller: scrollController,
            slivers: [
              // ── Drag handle + header (always sticky) ──
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    // Drag handle
                    Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 4),
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),

                    // Header
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: Row(
                        children: [
                          const Icon(Icons.local_hospital_rounded,
                              color: _teal, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            _isFetchingData
                                ? 'Loading nearby facilities...'
                                : '${_filteredFacilities.length} facilit${_filteredFacilities.length == 1 ? 'y' : 'ies'} nearby',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: _darkText,
                            ),
                          ),
                          if (_isFetchingData) ...[
                            const SizedBox(width: 8),
                            const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: _teal),
                            ),
                          ],
                          const Spacer(),
                          if (_fetchError != null)
                            const Icon(Icons.warning_amber_rounded,
                                color: Colors.orange, size: 16),
                        ],
                      ),
                    ),

                    // Filter chips
                    SizedBox(
                      height: 34,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding:
                            const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _filterOptions.length,
                        itemBuilder: (context, index) {
                          final option = _filterOptions[index];
                          final isSelected = _selectedFilter == option;
                          return GestureDetector(
                            onTap: () {
                              setState(() => _selectedFilter = option);
                              _applyFilter();
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.only(right: 8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? _teal
                                    : const Color(0xFFF0FAFA),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isSelected
                                      ? _teal
                                      : const Color(0xFFD0ECEA),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (option != 'All') ...[
                                    Icon(
                                      _typeIcon(option),
                                      size: 12,
                                      color: isSelected
                                          ? Colors.white
                                          : _typeColor(option),
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  Text(
                                    option,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isSelected
                                          ? Colors.white
                                          : _subText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 8),
                    const Divider(height: 1, color: Color(0xFFEEF7F6)),
                  ],
                ),
              ),

              // ── Facility list as sliver ──
              _filteredFacilities.isEmpty && !_isFetchingData
                  ? SliverFillRemaining(
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.search_off_rounded,
                                size: 36, color: Colors.grey.shade300),
                            const SizedBox(height: 8),
                            const Text(
                              'No facilities found',
                              style: TextStyle(
                                  color: _subText,
                                  fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    )
                  : SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final facility = _filteredFacilities[index];
                            final isSelected =
                                _selectedFacility?.id == facility.id;
                            final color = _typeColor(facility.type);
                            return GestureDetector(
                              onTap: () {
                                _focusOnFacility(facility);
                                Future.delayed(
                                  const Duration(milliseconds: 200),
                                  () => _openDetail(facility),
                                );
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? color.withOpacity(0.06)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected
                                        ? color.withOpacity(0.4)
                                        : const Color(0xFFEEF7F6),
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                  boxShadow: isSelected
                                      ? []
                                      : [
                                          BoxShadow(
                                            color: Colors.black
                                                .withOpacity(0.03),
                                            blurRadius: 6,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: color.withOpacity(0.12),
                                        borderRadius:
                                            BorderRadius.circular(11),
                                      ),
                                      child: Icon(_typeIcon(facility.type),
                                          color: color, size: 20),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            facility.name,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: _darkText,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 3),
                                          Row(
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 5,
                                                        vertical: 1),
                                                decoration: BoxDecoration(
                                                  color:
                                                      color.withOpacity(0.1),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  facility.type,
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    fontWeight:
                                                        FontWeight.w700,
                                                    color: color,
                                                    letterSpacing: 0.3,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  facility.address,
                                                  style: const TextStyle(
                                                      fontSize: 11,
                                                      color: _subText),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right_rounded,
                                        color: _subText, size: 18),
                                  ],
                                ),
                              ),
                            );
                          },
                          childCount: _filteredFacilities.length,
                        ),
                      ),
                    ),
            ],
          ),
        );
      },
    );
  }

  // ── Helpers ───────────────────────────────────────────────
  IconData _typeIcon(String type) {
    switch (type) {
      case 'Hospital':
        return Icons.local_hospital_rounded;
      case 'Clinic':
        return Icons.medical_services_rounded;
      case 'Pharmacy':
        return Icons.local_pharmacy_rounded;
      default:
        return Icons.local_hospital_rounded;
    }
  }

  Color _typeColor(String type) {
    switch (type) {
      case 'Hospital':
        return const Color(0xFFE05252);
      case 'Clinic':
        return const Color(0xFF4A90D9);
      case 'Pharmacy':
        return const Color(0xFF0B9E8A);
      default:
        return const Color(0xFFE05252);
    }
  }
}