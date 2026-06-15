import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_shadows.dart';

class BottomNavBar extends StatelessWidget {
  final int currentIndex;
  final bool isDosen;

  const BottomNavBar({
    super.key,
    required this.currentIndex,
    required this.isDosen,
  });

  void _onItemTapped(int index, BuildContext context) {
    if (index == currentIndex) return;

    if (isDosen) {
      switch (index) {
        case 0:
          context.go('/dosen/dashboard');
          break;
        case 1:
          context.go('/profile');
          break;
      }
    } else {
      switch (index) {
        case 0:
          context.go('/mahasiswa/dashboard');
          break;
        case 1:
          context.go('/mahasiswa/history');
          break;
        case 2:
          context.go('/profile');
          break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = isDosen
        ? [
            BottomNavigationBarItem(
              icon: Icon(PhosphorIcons.house()),
              activeIcon: Icon(PhosphorIcons.house(PhosphorIconsStyle.fill)),
              label: 'Beranda',
            ),
            BottomNavigationBarItem(
              icon: Icon(PhosphorIcons.user()),
              activeIcon: Icon(PhosphorIcons.user(PhosphorIconsStyle.fill)),
              label: 'Profil',
            ),
          ]
        : [
            BottomNavigationBarItem(
              icon: Icon(PhosphorIcons.house()),
              activeIcon: Icon(PhosphorIcons.house(PhosphorIconsStyle.fill)),
              label: 'Beranda',
            ),
            BottomNavigationBarItem(
              icon: Icon(PhosphorIcons.clockCounterClockwise()),
              activeIcon: Icon(PhosphorIcons.clockCounterClockwise(PhosphorIconsStyle.fill)),
              label: 'Riwayat',
            ),
            BottomNavigationBarItem(
              icon: Icon(PhosphorIcons.user()),
              activeIcon: Icon(PhosphorIcons.user(PhosphorIconsStyle.fill)),
              label: 'Profil',
            ),
          ];

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        boxShadow: AppShadows.bottomNav,
      ),
      child: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: (index) => _onItemTapped(index, context),
        items: items,
      ),
    );
  }
}
