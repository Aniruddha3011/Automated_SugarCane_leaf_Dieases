import 'package:flutter/material.dart';

import '../models/disease_info.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../state/auth_controller.dart';
import '../theme/app_theme.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onScanTap;
  final VoidCallback onHistoryTap;
  final AuthController? authController;

  const HomeScreen({
    super.key,
    required this.onScanTap,
    required this.onHistoryTap,
    this.authController,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _lastScanTitle = 'Leaf rust';
  String _lastScanDate = '12 Jun 2025';

  @override
  void initState() {
    super.initState();
    _loadLatestScan();
  }

  Future<void> _loadLatestScan() async {
    final list = await ApiService.instance.getPredictions(limit: 1);
    if (list.isNotEmpty && mounted) {
      final latest = list.first;
      final info = DiseaseCatalog.byApiName(latest.predictedClass);
      setState(() {
        _lastScanTitle = info.displayName;
        _lastScanDate = _formatDate(latest.createdAt);
      });
    }
  }

  String _formatDate(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]} ${dt.year}';
  }

  void _showAllDiseasesSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.canvas,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.5,
          maxChildSize: 0.9,
          expand: false,
          builder: (_, scrollCtrl) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTheme.borderLight,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'All 5 Sugarcane Leaf Classes',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.forestDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Classes recognized by the CaneVision ResNet50 engine',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollCtrl,
                      itemCount: DiseaseCatalog.all.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (_, index) {
                        final item = DiseaseCatalog.all[index];
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.cardWhite,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppTheme.borderLight),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.asset(
                                  item.sampleAsset,
                                  width: 68,
                                  height: 68,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: item.accentColor,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          item.displayName,
                                          style: const TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.forestDark,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item.meaningSummary,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppTheme.textSecondary,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showAccountSheet(AuthUserProfile? user) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderLight,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppTheme.mintSurface,
                    backgroundImage:
                        (user?.imageUrl != null && user!.imageUrl!.isNotEmpty)
                        ? NetworkImage(user.imageUrl!)
                        : null,
                    child: (user?.imageUrl == null || user!.imageUrl!.isEmpty)
                        ? Text(
                            user?.initials ?? 'CV',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppTheme.forestDark,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.displayName ?? 'CaneVision Grower',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.forestDark,
                          ),
                        ),
                        if (user?.email != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            user!.email!,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (user?.emailVerified == true)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.mintSurface,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'Verified',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.forestDark,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (user != null)
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showEditProfileDialog(user);
                    },
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: AppTheme.forestDark,
                      size: 18,
                    ),
                    label: const Text(
                      'Customize grower name',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.forestDark,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppTheme.borderLight),
                      backgroundColor: AppTheme.cardWhite,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(23),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    ApiService.instance.clearAuth();
                    await widget.authController?.signOut();
                  },
                  icon: const Icon(
                    Icons.logout_rounded,
                    color: AppTheme.redRotCrimson,
                    size: 19,
                  ),
                  label: const Text(
                    'Sign out',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.redRotCrimson,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFFCA5A5)),
                    backgroundColor: const Color(0xFFFEF2F2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showEditProfileDialog(AuthUserProfile user) {
    final nameCtrl = TextEditingController(text: user.displayName);
    final handleCtrl = TextEditingController(
      text: user.caneHandle.replaceFirst('@', ''),
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.canvas,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Grower Identity',
          style: TextStyle(
            color: AppTheme.forestDark,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Choose how your name and CaneVision handle appear on the home screen.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: 'Grower name',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: handleCtrl,
              decoration: InputDecoration(
                labelText: 'CaneVision handle',
                prefixText: '@',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.forestDark,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              await AuthUserProfile.saveCustomProfile(
                userId: user.id,
                displayName: nameCtrl.text,
                caneHandle: handleCtrl.text,
              );
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) setState(() {});
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topDiseases = DiseaseCatalog.all.take(3).toList();
    final user = widget.authController?.user;
    final greetingName = user?.displayName ?? 'Grower';
    final initials = user?.initials ?? 'CV';

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppTheme.forestDark,
        onRefresh: _loadLatestScan,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Greeting Header (matches home.png)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Good morning, $greetingName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.forestDark,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user != null
                              ? '${user.caneHandle} · CaneVision Field'
                              : 'Riverbend farm · Asutsuare, Ghana',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  GestureDetector(
                    onTap: () => _showAccountSheet(user),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppTheme.mintSurface,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppTheme.forestDark,
                          width: 1.4,
                        ),
                        image:
                            (user?.imageUrl != null &&
                                user!.imageUrl!.isNotEmpty)
                            ? DecorationImage(
                                image: NetworkImage(user.imageUrl!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: (user?.imageUrl == null || user!.imageUrl!.isEmpty)
                          ? Text(
                              initials,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.forestDark,
                              ),
                            )
                          : null,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // SPOT Hero Banner with right-aligned leaf photo + floating pill
              SizedBox(
                height: 195,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Right-side sugarcane rust leaf image with soft left fade
                    Positioned(
                      right: -4,
                      top: 0,
                      bottom: 0,
                      width: 148,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: ShaderMask(
                          shaderCallback: (rect) {
                            return const LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [Colors.transparent, Colors.black],
                              stops: [0.0, 0.35],
                            ).createShader(rect);
                          },
                          blendMode: BlendMode.dstIn,
                          child: Image.asset(
                            'assets/samples/rust.jpg',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),

                    // Left Typography: SPOT + AI-powered sugarcane diagnosis
                    const Positioned(
                      left: 0,
                      top: 16,
                      right: 110,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SPOT',
                            style: TextStyle(
                              fontSize: 54,
                              fontWeight: FontWeight.w900,
                              height: 0.95,
                              letterSpacing: -1.8,
                              color: AppTheme.forestDark,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'AI-powered\nsugarcane diagnosis',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              height: 1.18,
                              letterSpacing: -0.4,
                              color: AppTheme.forestDark,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Floating frosted pill at bottom-right
                    Positioned(
                      right: 4,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Text(
                          'Leaf rust · early signs',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.forestDark,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(color: AppTheme.borderLight, height: 22),

              // Farm Metadata Row
              const Row(
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.location_on_outlined,
                            size: 16,
                            color: AppTheme.forestDark,
                          ),
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '3 fields · 2.4 ha',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.forestDark,
                                ),
                              ),
                              Text(
                                'Riverbend farm',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.forestMedium,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.directions_car_outlined,
                            size: 16,
                            color: AppTheme.forestDark,
                          ),
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '72 km',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.forestDark,
                                ),
                              ),
                              Text(
                                'from Accra',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.forestMedium,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Asutsuare, Ghana',
                style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
              ),

              const Divider(color: AppTheme.borderLight, height: 24),

              // Tagline
              const Text(
                'CaneVision turns a tiny leaf clue into a readable next step.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: AppTheme.forestDark,
                ),
              ),

              const SizedBox(height: 16),

              // Primary CTA Button: Scan your crop ->
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: widget.onScanTap,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.forestDark,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(27),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.eco_outlined,
                        color: AppTheme.limeAccent,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Scan your crop',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(width: 10),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Secondary Mint Card: AI FIELD SCAN
              GestureDetector(
                onTap: widget.onScanTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.mintSurface,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.cardWhite,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.center_focus_strong_outlined,
                          color: AppTheme.forestDark,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'AI FIELD SCAN',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                                color: AppTheme.forestDark,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'AI-powered leaf analysis',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.forestDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppTheme.forestDark,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // LAST SCAN Summary Row
              GestureDetector(
                onTap: widget.onHistoryTap,
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'LAST SCAN',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.7,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _lastScanTitle,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.forestDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const VerticalDivider(
                        color: AppTheme.borderLight,
                        thickness: 1,
                        width: 24,
                      ),
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _lastScanDate,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Next: photograph one marked leaf',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: AppTheme.forestMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const Divider(color: AppTheme.borderLight, height: 28),

              // Know the early signs section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Know the early signs',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.forestDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _showAllDiseasesSheet,
                    child: const Text(
                      'See all',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.forestDark,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // 3 Disease Cards Row (Rust, Mosaic, Red rot)
              Row(
                children: List.generate(topDiseases.length, (index) {
                  final d = topDiseases[index];
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: index < topDiseases.length - 1 ? 10 : 0,
                      ),
                      child: GestureDetector(
                        onTap: _showAllDiseasesSheet,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppTheme.cardWhite,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppTheme.borderLight),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                height: 74,
                                width: double.infinity,
                                child: Image.asset(
                                  d.sampleAsset,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      d.displayName == 'Leaf rust'
                                          ? 'Rust'
                                          : d.displayName,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.forestDark,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      d.shortSymptom,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
