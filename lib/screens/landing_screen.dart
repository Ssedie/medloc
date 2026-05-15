import 'package:flutter/material.dart';
import '../models/user.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import '../database/database_helper.dart';

class LandingScreen extends StatefulWidget {
  final User user;
  const LandingScreen({super.key, required this.user});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen>
    with TickerProviderStateMixin {

  // Explicit: staggered entrance controllers
  late AnimationController _headerController;
  late AnimationController _bannerController;
  late AnimationController _cardsController;
  late AnimationController _floatController;

  // Header anims
  late Animation<double> _headerFade;
  late Animation<double> _headerSlide;

  // Banner anims
  late Animation<double> _bannerFade;
  late Animation<double> _bannerScale;

  // Cards anim
  late Animation<double> _cardsFade;
  late Animation<double> _cardsSlide;

  // Float anim (banner pulse)
  late Animation<double> _floatAnim;

  // Implicit: track selected category
  int? _selectedCategory;

  static const _teal = Color(0xFF0B9E8A);
  static const _darkText = Color(0xFF0B2D2A);
  static const _subText = Color(0xFF6B8F8C);
  static const _bg = Color(0xFFF0FAFA);

  final List<_CategoryItem> _categories = const [
    _CategoryItem(
      label: 'Hospital',
      icon: Icons.local_hospital_rounded,
      color: Color(0xFF0B9E8A),
      lightColor: Color(0xFFE0F5F2),
      tag: 'hospital',
    ),
    _CategoryItem(
      label: 'Clinic',
      icon: Icons.medical_services_rounded,
      color: Color(0xFF9C27B0),
      lightColor: Color(0xFFF3E5F5),
      tag: 'clinic',
    ),
    _CategoryItem(
      label: 'Pharmacy',
      icon: Icons.local_pharmacy_rounded,
      color: Color(0xFF2979FF),
      lightColor: Color(0xFFE3EEFF),
      tag: 'pharmacy',
    ),
  ];

  @override
  void initState() {
    super.initState();

    _headerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _bannerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _cardsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    _headerFade = CurvedAnimation(
        parent: _headerController, curve: Curves.easeOut);
    _headerSlide = Tween<double>(begin: 30, end: 0).animate(
      CurvedAnimation(parent: _headerController, curve: Curves.easeOut),
    );

    _bannerFade = CurvedAnimation(
        parent: _bannerController, curve: Curves.easeOut);
    _bannerScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(parent: _bannerController, curve: Curves.easeOutCubic),
    );

    _cardsFade = CurvedAnimation(
        parent: _cardsController, curve: Curves.easeOut);
    _cardsSlide = Tween<double>(begin: 40, end: 0).animate(
      CurvedAnimation(parent: _cardsController, curve: Curves.easeOutCubic),
    );

    _floatAnim = Tween<double>(begin: -4, end: 4).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
    );

    // Staggered entrance
    _headerController.forward();
    Future.delayed(const Duration(milliseconds: 250), () {
      if (mounted) _bannerController.forward();
    });
    Future.delayed(const Duration(milliseconds: 450), () {
      if (mounted) _cardsController.forward();
    });
  }

  @override
  void dispose() {
    _headerController.dispose();
    _bannerController.dispose();
    _cardsController.dispose();
    _floatController.dispose();
    super.dispose();
  }

  String _getFirstName() {
    final parts = widget.user.name.trim().split(' ');
    return parts.isNotEmpty ? parts[0] : widget.user.name;
  }

  void _goToMap({String? category}) {
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, __, ___) => HomeScreen(
          user: widget.user, 
          initialFilter: category != null
              ? '${category[0].toUpperCase()}${category.substring(1)}'
              : 'All',
        ),
        transitionsBuilder: (_, animation, __, child) {
          final slide = Tween<Offset>(
            begin: const Offset(0.0, 1.0),
            end: Offset.zero,
          ).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));
          return SlideTransition(
            position: slide,
            child: FadeTransition(opacity: animation, child: child),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 32),

              // ── Header ──
              AnimatedBuilder(
                animation: _headerController,
                builder: (context, child) => FadeTransition(
                  opacity: _headerFade,
                  child: Transform.translate(
                    offset: Offset(0, _headerSlide.value),
                    child: child,
                  ),
                ),
                child: _buildHeader(),
              ),

              const SizedBox(height: 28),

              // ── Featured Banner ──
              AnimatedBuilder(
                animation: _bannerController,
                builder: (context, child) => FadeTransition(
                  opacity: _bannerFade,
                  child: Transform.scale(
                    scale: _bannerScale.value,
                    child: child,
                  ),
                ),
                child: _buildBanner(),
              ),

              const SizedBox(height: 28),

              // ── Categories ──
              AnimatedBuilder(
                animation: _cardsController,
                builder: (context, child) => FadeTransition(
                  opacity: _cardsFade,
                  child: Transform.translate(
                    offset: Offset(0, _cardsSlide.value),
                    child: child,
                  ),
                ),
                child: _buildCategories(),
              ),

              const SizedBox(height: 28),

              // ── How It Works ──
              AnimatedBuilder(
                animation: _cardsController,
                builder: (context, child) => FadeTransition(
                  opacity: _cardsFade,
                  child: Transform.translate(
                    offset: Offset(0, _cardsSlide.value),
                    child: child,
                  ),
                ),
                child: _buildHowItWorks(),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hello, ${_getFirstName()} 👋',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: _darkText,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Find medical care near you',
              style: TextStyle(
                fontSize: 13,
                color: _subText,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        // Logout button
        GestureDetector(
          onTap: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (_) => AlertDialog(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                title: const Text('Sign Out',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                content: const Text('Are you sure you want to sign out?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel',
                        style: TextStyle(color: _subText)),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _teal,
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
              if (!context.mounted) return;
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              );
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFEEEE),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.redAccent.withOpacity(0.25)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.logout_rounded, color: Colors.redAccent, size: 16),
                SizedBox(width: 6),
                Text(
                  'Logout',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.redAccent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBanner() {
    return AnimatedBuilder(
      animation: _floatController,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, _floatAnim.value),
        child: child,
      ),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0B9E8A),
              Color(0xFF076B5F),
            ],
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: _teal.withOpacity(0.35),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Decorative circles
            Positioned(
              right: -20,
              top: -20,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.06),
                ),
              ),
            ),
            Positioned(
              right: 20,
              bottom: -30,
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.06),
                ),
              ),
            ),
            // Content
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Navigating You Closer To Care',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Find hospitals &\npharmacies near you',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: _goToMap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Explore Map',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _teal,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_forward_rounded,
                              size: 14, color: _teal),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Map icon
            Positioned(
              right: 24,
              top: 0,
              bottom: 0,
              child: Center(
                child: Icon(
                  Icons.map_rounded,
                  size: 72,
                  color: Colors.white.withOpacity(0.18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategories() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Browse by Category',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _darkText,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: List.generate(_categories.length, (i) {
            final cat = _categories[i];
            final isSelected = _selectedCategory == i;

            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i < _categories.length - 1 ? 12 : 0),
                // Hero: shared element transition into map
                child: Hero(
                  tag: cat.tag,
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _selectedCategory = i);
                      Future.delayed(const Duration(milliseconds: 150), () {
                        _goToMap(category: cat.tag);
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      height: 110,
                      decoration: BoxDecoration(
                        color: isSelected ? cat.color : cat.lightColor,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: isSelected
                            ? [
                          BoxShadow(
                            color: cat.color.withOpacity(0.35),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          )
                        ]
                            : [],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.white.withOpacity(0.2)
                                  : cat.color.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              cat.icon,
                              size: 26,
                              color: isSelected ? Colors.white : cat.color,
                            ),
                          ),
                          const SizedBox(height: 10),
                          AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 220),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isSelected ? Colors.white : _darkText,
                            ),
                            child: Text(cat.label),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildHowItWorks() {
    final steps = [
      const _StepItem(
        icon: Icons.my_location_rounded,
        color: _teal,
        lightColor: Color(0xFFE0F5F2),
        title: 'Share Location',
        subtitle: 'Allow location access to find care near you',
      ),
      const _StepItem(
        icon: Icons.search_rounded,
        color: Color(0xFF2979FF),
        lightColor: Color(0xFFE3EEFF),
        title: 'Browse & Filter',
        subtitle: 'Find hospitals, clinics, or pharmacies',
      ),
      const _StepItem(
        icon: Icons.directions_rounded,
        color: Color(0xFFFF6B35),
        lightColor: Color(0xFFFFEDE5),
        title: 'Get Directions',
        subtitle: 'Navigate straight to the facility',
      ),
      const _StepItem(
        icon: Icons.add_location_alt_rounded,
        color: Color(0xFF9C27B0),
        lightColor: Color(0xFFF3E5F5),
        title: 'Add a Facility',
        subtitle: 'Can\'t find one? Pin it on the map and add it yourself',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'How It Works',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _darkText,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE8F5F3)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: List.generate(steps.length, (i) {
              final step = steps[i];
              return Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: step.lightColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(step.icon, color: step.color, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              step.title,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _darkText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              step.subtitle,
                              style: const TextStyle(
                                fontSize: 11,
                                color: _subText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: step.color.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: step.color,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (i < steps.length - 1)
                    Padding(
                      padding: const EdgeInsets.only(left: 20, top: 6, bottom: 6),
                      child: Row(
                        children: [
                          Container(
                            width: 2,
                            height: 16,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE0F5F2),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }
}

// ── Data class ────────────────────────────────────────────────
class _CategoryItem {
  final String label;
  final IconData icon;
  final Color color;
  final Color lightColor;
  final String tag;

  const _CategoryItem({
    required this.label,
    required this.icon,
    required this.color,
    required this.lightColor,
    required this.tag,
  });
}

class _StepItem {
  final IconData icon;
  final Color color;
  final Color lightColor;
  final String title;
  final String subtitle;

  const _StepItem({
    required this.icon,
    required this.color,
    required this.lightColor,
    required this.title,
    required this.subtitle,
  });
}