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
import 'landing_screen.dart';
import '../screens/facility_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  final User user;
  final String initialFilter;
  const HomeScreen({super.key, required this.user, this.initialFilter = 'All'});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final MapController _mapController = MapController();
  final FocusNode _searchFocusNode = FocusNode();

  List<Facility> _facilities = [];
  List<Facility> _filteredFacilities = [];
  Position? _currentPosition;
  LatLng? _initialCameraPosition;

  bool _isSearchFocused = false;
  bool _isLoadingMap = true;
  bool _isLoadingFacilities = false;

  String _selectedFilter = 'All';
  final List<String> _filterOptions = ['All', 'Hospital', 'Clinic', 'Pharmacy'];
  final TextEditingController _searchController = TextEditingController();
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();

  Facility? _selectedFacility;
  int? _swipedIndex;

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
    _selectedFilter = widget.initialFilter;
    _init();
    _searchFocusNode.addListener(() {
      setState(() => _isSearchFocused = _searchFocusNode.hasFocus);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _sheetController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    await _getCurrentLocation();
    await _loadFacilities();
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isLoadingMap = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _isLoadingMap = false;
          _initialCameraPosition = const LatLng(16.6044, 120.3195);
        });
        return;
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _isLoadingMap = false;
            _initialCameraPosition = const LatLng(16.6044, 120.3195);
          });
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _isLoadingMap = false;
          _initialCameraPosition = const LatLng(16.6044, 120.3195);
        });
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
    setState(() => _isLoadingFacilities = true);
    final facilities = await _dbHelper.getFacilities();
    setState(() {
      _facilities = facilities;
      _isLoadingFacilities = false;
    });
    _applyFilter();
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

  Future<void> _deleteFacility(Facility facility) async {
    await _dbHelper.deleteFacility(facility.id!, widget.user.id!, facility);
    await _loadFacilities();
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 100),
        backgroundColor: const Color(0xFF0B2D2A),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            const Icon(Icons.delete_rounded,
                color: Colors.redAccent, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${facility.name} removed',
                style:
                    const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'Undo',
          textColor: const Color(0xFF06D6A0),
          onPressed: () async {
            await _dbHelper.insertFacility(facility, widget.user.id!);
            await _loadFacilities();
          },
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showAddFacilitySheet() {
    setState(() => _swipedIndex = null);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddFacilitySheet(
        currentPosition: _currentPosition,
        onSubmit: (facility) async {
          await _dbHelper.insertFacility(facility, widget.user.id!);
          await _loadFacilities();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 100),
              backgroundColor: _teal,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              content: Row(
                children: [
                  const Icon(Icons.check_circle_rounded,
                      color: Colors.white, size: 18),
                  const SizedBox(width: 10),
                  Text(
                    '${facility.name} added!',
                    style: const TextStyle(
                        color: Colors.white, fontSize: 13),
                  ),
                ],
              ),
              duration: const Duration(seconds: 3),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        onTap: () {
          _searchFocusNode.unfocus();
        },
        behavior: HitTestBehavior.translucent,
        child: Stack(
          children: [
            _buildFullMap(),
            _buildTopBar(),
            _buildFloatingButtons(),
            if (_isLoadingMap) _buildLoadingOverlay(),
            _buildBottomSheet(),
          ],
        ),
      ),
    );
  }

  Widget _buildFullMap() {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter:
            _initialCameraPosition ?? const LatLng(16.6044, 120.3195),
        initialZoom: 14,
        onTap: (_, __) => setState(() {
          _selectedFacility = null;
          _swipedIndex = null;
        }),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.mediseena',
          tileProvider: NetworkTileProvider(),
        ),
        MarkerLayer(
          markers: [
            if (_currentPosition != null)
              Marker(
                point: LatLng(_currentPosition!.latitude,
                    _currentPosition!.longitude),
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
                          color:
                              color.withOpacity(isSelected ? 0.5 : 0.25),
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
              border: Border.all(color: Colors.white.withOpacity(0.6), width: 1),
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
                // Logo — always visible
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
                      Icon(Icons.location_on, color: Colors.white, size: 18),
                      Positioned(
                        bottom: 8,
                        child: Icon(Icons.add, color: Colors.white, size: 8),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Wordmark — hidden when search is focused
                AnimatedSize(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  child: _isSearchFocused
                      ? const SizedBox(width: 0, height: 30)
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            RichText(
                              text: const TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'MEDI',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: _darkText,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                  TextSpan(
                                    text: 'SEE',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: _teal,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                  TextSpan(
                                    text: 'NA',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: _darkText,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ),
                ),

                // Search — expands to fill
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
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

                const SizedBox(width: 8),

                // Home button — always visible, now on the RIGHT
                GestureDetector(
                  onTap: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) => LandingScreen(user: widget.user),
                      ),
                    );
                  },
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FAFA),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFD0ECEA)),
                    ),
                    child: const Icon(
                      Icons.home_rounded,
                      color: _teal,
                      size: 16,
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

  Widget _buildFloatingButtons() {
    return Positioned(
      right: 14,
      bottom: 210,
      child: GestureDetector(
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
    );
  }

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
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    // Handle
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
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE0F5F2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                                Icons.local_hospital_rounded,
                                color: _teal,
                                size: 16),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            _isLoadingFacilities
                                ? 'Loading...'
                                : '${_filteredFacilities.length} facilit${_filteredFacilities.length == 1 ? 'y' : 'ies'}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: _darkText,
                            ),
                          ),
                          const Spacer(),
                          // Add button
                          GestureDetector(
                            onTap: _showAddFacilitySheet,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: _teal,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: _teal.withOpacity(0.3),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.add_rounded,
                                      color: Colors.white, size: 16),
                                  SizedBox(width: 4),
                                  Text(
                                    'Add',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Filter chips
                    SizedBox(
                      height: 34,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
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

              // Facility list
              _filteredFacilities.isEmpty && !_isLoadingFacilities
                  ? SliverFillRemaining(
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: const BoxDecoration(
                                color: Color(0xFFE0F5F2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.local_hospital_outlined,
                                size: 32,
                                color: _teal,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'No facilities yet',
                              style: TextStyle(
                                color: _darkText,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Tap + Add to get started',
                              style: TextStyle(color: _subText, fontSize: 13),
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
                            final isSwiped = _swipedIndex == index;

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Stack(
                                  children: [
                                    if (isSwiped)
                                      Positioned.fill(
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFFEEEE),
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            border: Border.all(
                                              color: Colors.redAccent
                                                  .withOpacity(0.3),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            children: [
                                              GestureDetector(
                                                onTap: () {
                                                  setState(
                                                      () => _swipedIndex = null);
                                                  _deleteFacility(facility);
                                                },
                                                child: Container(
                                                  width: 72,
                                                  height: double.infinity,
                                                  decoration: const BoxDecoration(
                                                    color: Colors.redAccent,
                                                    borderRadius: BorderRadius.only(
                                                      topRight:
                                                          Radius.circular(14),
                                                      bottomRight:
                                                          Radius.circular(14),
                                                    ),
                                                  ),
                                                  child: const Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.center,
                                                    children: [
                                                      Icon(
                                                        Icons.delete_rounded,
                                                        color: Colors.white,
                                                        size: 22,
                                                      ),
                                                      SizedBox(height: 4),
                                                      Text(
                                                        'Delete',
                                                        style: TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),

                                    // ── Swipeable card ──
                                    AnimatedSlide(
                                      offset: isSwiped
                                          ? const Offset(-0.22, 0)
                                          : Offset.zero,
                                      duration:
                                          const Duration(milliseconds: 250),
                                      curve: Curves.easeOutCubic,
                                      child: GestureDetector(
                                        onTap: () {
                                          if (isSwiped) {
                                            setState(
                                                () => _swipedIndex = null);
                                          } else {
                                            _focusOnFacility(facility);
                                            Future.delayed(
                                              const Duration(milliseconds: 200),
                                              () => _openDetail(facility),
                                            );
                                          }
                                        },
                                        onHorizontalDragEnd: (details) {
                                          if (details.primaryVelocity! < -300) {
                                            setState(
                                                () => _swipedIndex = index);
                                          } else if (details.primaryVelocity! >
                                              300) {
                                            setState(
                                                () => _swipedIndex = null);
                                          }
                                        },
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                              milliseconds: 200),
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? color.withOpacity(0.06)
                                                : Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(14),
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
                                                      offset:
                                                          const Offset(0, 2),
                                                    ),
                                                  ],
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 42,
                                                height: 42,
                                                decoration: BoxDecoration(
                                                  color:
                                                      color.withOpacity(0.12),
                                                  borderRadius:
                                                      BorderRadius.circular(11),
                                                ),
                                                child: Icon(
                                                    _typeIcon(facility.type),
                                                    color: color,
                                                    size: 20),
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
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: _darkText,
                                                      ),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                    const SizedBox(height: 3),
                                                    Row(
                                                      children: [
                                                        Container(
                                                          padding: const EdgeInsets
                                                              .symmetric(
                                                              horizontal: 5,
                                                              vertical: 1),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: color
                                                                .withOpacity(0.1),
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(4),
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
                                                            overflow: TextOverflow
                                                                .ellipsis,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Icon(
                                                Icons.chevron_right_rounded,
                                                color: isSwiped
                                                    ? Colors.redAccent
                                                    : _subText,
                                                size: 18,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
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

// ═══════════════════════════════════════════════════════════════
// MAP PICKER SCREEN
// ═══════════════════════════════════════════════════════════════
class _MapPickerScreen extends StatefulWidget {
  final LatLng initialCenter;
  final LatLng? existingPin;

  const _MapPickerScreen({
    required this.initialCenter,
    this.existingPin,
  });

  @override
  State<_MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<_MapPickerScreen> {
  LatLng? _droppedPin;
  final MapController _mapController = MapController();

  static const _teal = Color(0xFF0B9E8A);
  static const _darkText = Color(0xFF0B2D2A);
  static const _subText = Color(0xFF6B8F8C);

  @override
  void initState() {
    super.initState();
    _droppedPin = widget.existingPin;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FAFA),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.arrow_back_rounded,
                color: _darkText, size: 20),
          ),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pin Location',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _darkText,
              ),
            ),
            Text(
              'Tap anywhere on the map',
              style: TextStyle(fontSize: 11, color: _subText),
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          // Map
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: widget.initialCenter,
              initialZoom: 15,
              onTap: (_, point) {
                setState(() => _droppedPin = point);
              },
            ),
            children: [
              TileLayer(
                urlTemplate:
                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.mediseena',
                tileProvider: NetworkTileProvider(),
              ),
              if (_droppedPin != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _droppedPin!,
                      width: 60,
                      height: 60,
                      child: Column(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: _teal,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: Colors.white, width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color: _teal.withOpacity(0.4),
                                  blurRadius: 8,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.local_hospital_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                          // Pin stem
                          Container(
                            width: 2,
                            height: 12,
                            color: _teal,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),

          // Instruction banner (shown when no pin dropped yet)
          if (_droppedPin == null)
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Row(
                  children: [
                    Icon(Icons.touch_app_rounded,
                        color: _teal, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Tap on the map to drop a pin at the facility location',
                        style: TextStyle(
                          fontSize: 13,
                          color: _darkText,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Coordinates badge (shown after pin dropped)
          if (_droppedPin != null)
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border:
                      Border.all(color: const Color(0xFFD0ECEA), width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F5F2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.location_on_rounded,
                          color: _teal, size: 16),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Pin dropped',
                            style: TextStyle(
                              fontSize: 11,
                              color: _subText,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            '${_droppedPin!.latitude.toStringAsFixed(5)}, ${_droppedPin!.longitude.toStringAsFixed(5)}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _darkText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _droppedPin = null),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF0F0),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.refresh_rounded,
                            color: Colors.redAccent, size: 16),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Confirm button
          Positioned(
            bottom: 24,
            left: 16,
            right: 16,
            child: AnimatedOpacity(
              opacity: _droppedPin != null ? 1.0 : 0.4,
              duration: const Duration(milliseconds: 200),
              child: GestureDetector(
                onTap: _droppedPin != null
                    ? () => Navigator.pop(context, _droppedPin)
                    : null,
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: _teal,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: _droppedPin != null
                        ? [
                            BoxShadow(
                              color: _teal.withOpacity(0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : [],
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_rounded,
                          color: Colors.white, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Confirm Location',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// ADD FACILITY SHEET
// ═══════════════════════════════════════════════════════════════
class _AddFacilitySheet extends StatefulWidget {
  final Position? currentPosition;
  final Function(Facility) onSubmit;

  const _AddFacilitySheet({
    required this.currentPosition,
    required this.onSubmit,
  });

  @override
  State<_AddFacilitySheet> createState() => _AddFacilitySheetState();
}

class _AddFacilitySheetState extends State<_AddFacilitySheet>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _servicesController = TextEditingController();

  String _selectedType = 'Hospital';
  bool _isSubmitting = false;
  LatLng? _pickedLocation;

  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<double> _slideAnim;

  static const _teal = Color(0xFF0B9E8A);
  static const _darkText = Color(0xFF0B2D2A);
  static const _subText = Color(0xFF6B8F8C);

  final List<_TypeOption> _typeOptions = const [
    _TypeOption(
      type: 'Hospital',
      icon: Icons.local_hospital_rounded,
      color: Color(0xFFE05252),
      lightColor: Color(0xFFFFEEEE),
    ),
    _TypeOption(
      type: 'Clinic',
      icon: Icons.medical_services_rounded,
      color: Color(0xFF4A90D9),
      lightColor: Color(0xFFEEF4FF),
    ),
    _TypeOption(
      type: 'Pharmacy',
      icon: Icons.local_pharmacy_rounded,
      color: Color(0xFF0B9E8A),
      lightColor: Color(0xFFE0F5F2),
    ),
  ];

  @override
  void initState() {
    super.initState();
    // Pre-set picked location to current position
    if (widget.currentPosition != null) {
      _pickedLocation = LatLng(
        widget.currentPosition!.latitude,
        widget.currentPosition!.longitude,
      );
    }
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnim =
        CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideAnim = Tween<double>(begin: 60, end: 0).animate(
      CurvedAnimation(
          parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _servicesController.dispose();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _openMapPicker() async {
    final center = _pickedLocation ??
        LatLng(
          widget.currentPosition?.latitude ?? 16.6044,
          widget.currentPosition?.longitude ?? 120.3195,
        );

    final result = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (_) => _MapPickerScreen(
          initialCenter: center,
          existingPin: _pickedLocation,
        ),
      ),
    );

    if (result != null) {
      setState(() => _pickedLocation = result);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_pickedLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.redAccent,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
          content: const Row(
            children: [
              Icon(Icons.location_off_rounded,
                  color: Colors.white, size: 16),
              SizedBox(width: 8),
              Text('Please pin the facility location on the map',
                  style: TextStyle(color: Colors.white, fontSize: 13)),
            ],
          ),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final facility = Facility(
      name: _nameController.text.trim(),
      type: _selectedType,
      address: _addressController.text.trim(),
      phone: _phoneController.text.trim(),
      services: _servicesController.text.trim(),
      latitude: _pickedLocation!.latitude,
      longitude: _pickedLocation!.longitude,
    );

    await widget.onSubmit(facility);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animController,
      builder: (context, child) => FadeTransition(
        opacity: _fadeAnim,
        child: Transform.translate(
          offset: Offset(0, _slideAnim.value),
          child: child,
        ),
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),

                // Title row
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F5F2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.add_location_alt_rounded,
                          color: _teal, size: 20),
                    ),
                    const SizedBox(width: 12),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add Facility',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: _darkText,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          'Fill in the details below',
                          style:
                              TextStyle(fontSize: 12, color: _subText),
                        ),
                      ],
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FAFA),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.close_rounded,
                            color: _subText, size: 18),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // Type selector
                const Text(
                  'FACILITY TYPE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _subText,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: _typeOptions.map((opt) {
                    final isSelected = _selectedType == opt.type;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: opt.type != 'Pharmacy' ? 8 : 0,
                        ),
                        child: GestureDetector(
                          onTap: () =>
                              setState(() => _selectedType = opt.type),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.symmetric(
                                vertical: 12, horizontal: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? opt.color
                                  : opt.lightColor,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? opt.color
                                    : Colors.transparent,
                                width: 1.5,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color:
                                            opt.color.withOpacity(0.3),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      )
                                    ]
                                  : [],
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  opt.icon,
                                  color: isSelected
                                      ? Colors.white
                                      : opt.color,
                                  size: 24,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  opt.type,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isSelected
                                        ? Colors.white
                                        : _darkText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 20),

                // Fields
                _buildField(
                  controller: _nameController,
                  label: 'FACILITY NAME',
                  hint: 'e.g. Lorma Medical Center',
                  icon: Icons.business_rounded,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter facility name'
                      : null,
                ),
                const SizedBox(height: 14),
                _buildField(
                  controller: _addressController,
                  label: 'ADDRESS',
                  hint: 'e.g. MacArthur Highway, San Fernando',
                  icon: Icons.location_on_rounded,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter address'
                      : null,
                ),
                const SizedBox(height: 14),
                _buildField(
                  controller: _phoneController,
                  label: 'PHONE NUMBER',
                  hint: 'e.g. +63 72 700 0000',
                  icon: Icons.phone_rounded,
                  keyboardType: TextInputType.phone,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter phone number'
                      : null,
                ),
                const SizedBox(height: 14),
                _buildField(
                  controller: _servicesController,
                  label: 'SERVICES',
                  hint: 'e.g. Emergency, Pediatrics, Surgery',
                  icon: Icons.medical_services_rounded,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter services offered'
                      : null,
                ),

                const SizedBox(height: 20),

                // ── Pin Location ──
                const Text(
                  'LOCATION',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _subText,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 10),

                GestureDetector(
                  onTap: _openMapPicker,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _pickedLocation != null
                          ? const Color(0xFFE0F5F2)
                          : const Color(0xFFF8FFFE),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _pickedLocation != null
                            ? _teal
                            : const Color(0xFFD0ECEA),
                        width: _pickedLocation != null ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: _pickedLocation != null
                                ? _teal
                                : const Color(0xFFE0F5F2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            _pickedLocation != null
                                ? Icons.location_on_rounded
                                : Icons.add_location_alt_rounded,
                            color: _pickedLocation != null
                                ? Colors.white
                                : _teal,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _pickedLocation != null
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Location pinned ✓',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: _teal,
                                      ),
                                    ),
                                    Text(
                                      '${_pickedLocation!.latitude.toStringAsFixed(5)}, ${_pickedLocation!.longitude.toStringAsFixed(5)}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: _teal.withOpacity(0.7),
                                      ),
                                    ),
                                  ],
                                )
                              : const Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Pin on Map',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: _darkText,
                                      ),
                                    ),
                                    Text(
                                      'Tap to open map and drop a pin',
                                      style: TextStyle(
                                          fontSize: 11, color: _subText),
                                    ),
                                  ],
                                ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: _pickedLocation != null ? _teal : _subText,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Submit button
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _teal,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: _teal.withOpacity(0.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_location_alt_rounded,
                                  size: 18),
                              SizedBox(width: 8),
                              Text(
                                'Add Facility',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: _subText,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          style: const TextStyle(fontSize: 13, color: _darkText),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
                color: _subText.withOpacity(0.5), fontSize: 13),
            prefixIcon: Icon(icon, color: _teal, size: 16),
            filled: true,
            fillColor: const Color(0xFFF8FFFE),
            contentPadding: const EdgeInsets.symmetric(
                vertical: 12, horizontal: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFD0ECEA)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFD0ECEA)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _teal, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  BorderSide(color: Colors.red.shade300, width: 1),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                  color: Colors.red.shade400, width: 1.5),
            ),
          ),
          validator: validator,
        ),
      ],
    );
  }
}

// ── Type option data class ────────────────────────────────────
class _TypeOption {
  final String type;
  final IconData icon;
  final Color color;
  final Color lightColor;

  const _TypeOption({
    required this.type,
    required this.icon,
    required this.color,
    required this.lightColor,
  });
}