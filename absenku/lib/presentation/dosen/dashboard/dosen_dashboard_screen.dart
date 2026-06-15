import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_radius.dart';
import '../../../core/constants/app_shadows.dart';
import '../../shared/widgets/bottom_nav_bar.dart';
import '../../shared/widgets/initial_avatar.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../../shared/widgets/empty_state.dart';
import '../../providers/state_providers.dart';
import '../../../data/models/class_model.dart';
import '../../../main.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as fs;

class DosenDashboardScreen extends ConsumerStatefulWidget {
  const DosenDashboardScreen({super.key});

  @override
  ConsumerState<DosenDashboardScreen> createState() => _DosenDashboardScreenState();
}

class _DosenDashboardScreenState extends ConsumerState<DosenDashboardScreen> {
  int _totalStudents = 0;
  bool _loadingStats = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(classProvider.notifier).fetchClasses();
      _loadStats();
    });
  }

  Future<void> _loadStats() async {
    if (isOfflineMode) {
      setState(() {
        _totalStudents = 3;
      });
      return;
    }

    setState(() => _loadingStats = true);
    try {
      final user = ref.read(authProvider).user;
      if (user == null) return;

      final classesSnapshot = await fs.FirebaseFirestore.instance
          .collection('classes')
          .where('dosen_id', isEqualTo: user.id)
          .get();

      final classIds = classesSnapshot.docs.map((doc) => doc.id).toList();
      if (classIds.isEmpty) {
        setState(() {
          _totalStudents = 0;
          _loadingStats = false;
        });
        return;
      }

      final attendanceSnapshot = await fs.FirebaseFirestore.instance
          .collection('attendances')
          .get();

      final uniqueStudents = attendanceSnapshot.docs
          .where((doc) => classIds.contains(doc.data()['class_id']))
          .map((doc) => doc.data()['mahasiswa_id'])
          .toSet();

      setState(() {
        _totalStudents = uniqueStudents.length;
        _loadingStats = false;
      });
    } catch (e) {
      debugPrint('Error loading stats: $e');
      setState(() => _loadingStats = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final classState = ref.watch(classProvider);
    final user = authState.user;

    final todayStr = DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(DateTime.now());

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await ref.read(classProvider.notifier).fetchClasses();
            await _loadStats();
          },
          color: AppColors.primary,
          child: CustomScrollView(
            slivers: [
              // Header
              SliverPadding(
                padding: const EdgeInsets.all(AppSpacing.screenPadding),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hei, ${user?.fullName.split(',').first ?? 'Dosen'} 👋',
                              style: AppTypography.h2,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              todayStr,
                              style: AppTypography.bodyMedium.copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      InitialAvatar(
                        name: user?.fullName ?? '',
                        size: AvatarSize.md,
                      ),
                    ],
                  ),
                ),
              ),

              // Stats Row
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
                sliver: SliverToBoxAdapter(
                  child: SizedBox(
                    height: 104,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _buildStatCard(
                          icon: PhosphorIcons.graduationCap(),
                          value: '${classState.classes.length}',
                          label: 'Total Kelas',
                          bgColor: const Color(0xFFD3E4FF),
                          textColor: const Color(0xFF004882),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        _buildStatCard(
                          icon: PhosphorIcons.broadcast(),
                          value: '${classState.classes.where((c) => c.status == 'aktif').length}',
                          label: 'Sesi Aktif',
                          bgColor: const Color(0xFFFFDDB2),
                          textColor: const Color(0xFF60410c),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        _buildStatCard(
                          icon: PhosphorIcons.users(),
                          value: _loadingStats ? '...' : '$_totalStudents',
                          label: 'Mahasiswa',
                          bgColor: AppColors.primary,
                          textColor: AppColors.textOnPrimary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // CSV Import Banner
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding, vertical: AppSpacing.sm),
                sliver: SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.05),
                      borderRadius: AppRadius.cardRadius,
                      border: Border.all(color: AppColors.primary.withOpacity(0.1)),
                    ),
                    child: Row(
                      children: [
                        Icon(PhosphorIcons.fileCsv(), color: AppColors.primary, size: 28),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Import Data Dosen & Mahasiswa',
                                style: AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Unduh template dan import data dari file CSV.',
                                style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () => context.push('/dosen/import-data'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.textOnPrimary,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            minimumSize: Size.zero,
                          ),
                          child: const Text('Mulai'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Title and Action
              SliverPadding(
                padding: const EdgeInsets.only(
                  left: AppSpacing.screenPadding,
                  right: AppSpacing.screenPadding,
                  top: AppSpacing.lg,
                  bottom: AppSpacing.md,
                ),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Kelas Anda',
                        style: AppTypography.h3,
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Tambah Kelas'),
                        onPressed: () => context.push('/dosen/create-class'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(120, 36),
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          side: const BorderSide(color: AppColors.primary),
                          foregroundColor: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Class List
              if (classState.isLoading)
                const SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      children: [
                        SkeletonCard(height: 120),
                        const SizedBox(height: 12),
                        SkeletonCard(height: 120),
                      ],
                    ),
                  ),
                )
              else if (classState.classes.isEmpty)
                const SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
                  sliver: SliverToBoxAdapter(
                    child: EmptyState(
                      title: 'Belum Ada Kelas',
                      description: 'Silakan tambah kelas baru untuk memulai absensi digital.',
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final item = classState.classes[index];
                        return _buildClassCard(item);
                      },
                      childCount: classState.classes.length,
                    ),
                  ),
                ),
              
              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const BottomNavBar(currentIndex: 0, isDosen: true),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String value,
    required String label,
    required Color bgColor,
    required Color textColor,
  }) {
    return Container(
      width: 130,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadius.cardRadius,
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: textColor, size: 24),
          const Spacer(),
          Text(
            value,
            style: AppTypography.h1.copyWith(color: textColor, height: 1.1),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            label,
            style: AppTypography.caption.copyWith(
              color: textColor.withOpacity(0.8),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassCard(ClassModel item) {
    final isActive = item.status == 'aktif';
    final isUpcoming = item.status == 'nanti';
    final dateFormatted = DateFormat('d MMM yyyy', 'id_ID').format(item.tanggal);
    
    Color indicatorColor = AppColors.textDisabled;
    if (isActive) {
      indicatorColor = AppColors.secondary;
    } else if (isUpcoming) {
      indicatorColor = AppColors.warning;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.cardRadius,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: ClipRRect(
        borderRadius: AppRadius.cardRadius,
        child: InkWell(
          onTap: () => context.push('/dosen/class/${item.id}'),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Status Stripe
                Container(
                  width: 4,
                  color: indicatorColor,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.namaMatkul,
                          style: AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${item.kodeKelas} • $dateFormatted',
                          style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.schedule, size: 12, color: AppColors.textSecondary),
                            const SizedBox(width: 4),
                            Text(
                              '${item.jamMulai} - ${item.jamSelesai}',
                              style: AppTypography.caption.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            const Icon(Icons.location_on_outlined, size: 12, color: AppColors.textSecondary),
                            const SizedBox(width: 2),
                            Text(
                              '${item.radiusGps}m',
                              style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: Row(
                    children: [
                      StatusBadge(
                        variant: item.status == 'aktif' ? StatusBadgeVariant.aktif : StatusBadgeVariant.selesai,
                        label: item.status,
                      ),
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert, size: 20, color: AppColors.textSecondary),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onSelected: (value) {
                          if (value == 'detail') {
                            context.push('/dosen/class/${item.id}');
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'detail',
                            child: Row(
                              children: [
                                Icon(Icons.info_outline, size: 18, color: AppColors.textPrimary),
                                SizedBox(width: 8),
                                Text('Detail Kelas'),
                              ],
                            ),
                          ),
                        ],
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
  }
}
