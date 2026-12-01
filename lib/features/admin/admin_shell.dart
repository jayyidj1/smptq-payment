import 'package:flutter/material.dart';

import '../../core/app_models.dart';
import '../../core/app_theme.dart';
import '../../core/app_data.dart';
import '../../data/spps_repository.dart';
import '../../shared/school_logo.dart';
import '../../shared/ui.dart';
import 'admin_pages.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({
    super.key,
    required this.role,
    required this.repository,
    required this.onLogout,
    required this.onOpenPortal,
  });

  final AppRole role;
  final SppsRepository repository;
  final VoidCallback onLogout;
  final VoidCallback onOpenPortal;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  AdminPageId _selected = AdminPageId.dashboard;
  int _refreshToken = 0;

  List<AdminDestination> get _visibleDestinations => adminDestinations
      .where((item) => !item.hiddenSupport)
      .where((item) => !item.superuserOnly || widget.role.isSuperuser)
      .where(
        (item) =>
            item.id != AdminPageId.majors ||
            AppData.schoolLevel == 'SMK/SMA/SMU/MA',
      )
      .toList();

  void _select(AdminPageId id) {
    setState(() => _selected = id);
    if (Scaffold.maybeOf(context)?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _refreshSelectedPage() async {
    setState(() => _refreshToken++);
    await Future<void>.delayed(const Duration(milliseconds: 450));
  }

  String get _title =>
      adminDestinations.firstWhere((item) => item.id == _selected).label;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showPermanentMenu = constraints.maxWidth >= 1050;
        final menu = _AdminMenu(
          role: widget.role,
          destinations: _visibleDestinations,
          selected: _selected,
          onSelected: _select,
        );
        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: !showPermanentMenu,
            title: Row(
              children: [
                if (showPermanentMenu) ...[
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.mintLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.space_dashboard_rounded,
                      size: 19,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Flexible(
                  child: AppFitText(
                    _title,
                    style: Theme.of(context).appBarTheme.titleTextStyle,
                  ),
                ),
              ],
            ),
            actions: [
              if (constraints.maxWidth >= 620)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Chip(
                    avatar: const Icon(Icons.verified_user_outlined, size: 18),
                    label: Text(widget.role.label),
                  ),
                ),
              PopupMenuButton<String>(
                tooltip: 'Menu akun',
                icon: const CircleAvatar(
                  backgroundColor: AppColors.mintLight,
                  child: Icon(
                    Icons.person_outline_rounded,
                    color: AppColors.primaryDark,
                  ),
                ),
                onSelected: (value) {
                  switch (value) {
                    case 'profile':
                      _select(AdminPageId.profile);
                    case 'portal':
                      widget.onOpenPortal();
                    case 'logout':
                      widget.onLogout();
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'profile', child: Text('Profil Admin')),
                  PopupMenuItem(
                    value: 'portal',
                    child: Text('Kembali ke Portal Publik'),
                  ),
                  PopupMenuDivider(),
                  PopupMenuItem(value: 'logout', child: Text('Logout')),
                ],
              ),
              const SizedBox(width: 8),
            ],
          ),
          drawer: showPermanentMenu
              ? null
              : Drawer(child: SafeArea(child: menu)),
          body: Row(
            children: [
              if (showPermanentMenu)
                Container(
                  width: 280,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.white, AppColors.mintLight],
                    ),
                    border: Border(right: BorderSide(color: AppColors.border)),
                  ),
                  child: SafeArea(child: menu),
                ),
              Expanded(
                child: AdminPageRouter(
                  pageId: _selected,
                  role: widget.role,
                  repository: widget.repository,
                  onNavigate: _select,
                  refreshToken: _refreshToken,
                  onRefresh: _refreshSelectedPage,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AdminMenu extends StatelessWidget {
  const _AdminMenu({
    required this.role,
    required this.destinations,
    required this.selected,
    required this.onSelected,
  });

  final AppRole role;
  final List<AdminDestination> destinations;
  final AdminPageId selected;
  final ValueChanged<AdminPageId> onSelected;

  @override
  Widget build(BuildContext context) {
    String? lastGroup;
    final children = <Widget>[
      Container(
        margin: const EdgeInsets.fromLTRB(8, 10, 8, 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.mintLight, AppColors.lime],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const SchoolLogo(size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppData.schoolName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.primaryDark,
                    ),
                  ),
                  Text(
                    'Panel ${role.label}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ];
    for (final destination in destinations) {
      if (lastGroup != destination.group) {
        lastGroup = destination.group;
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 16, 15, 7),
            child: Text(
              destination.group.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.primaryDark,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),
        );
      }
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: ListTile(
            selected: selected == destination.id,
            selectedTileColor: AppColors.mint,
            selectedColor: AppColors.primaryDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected == destination.id
                    ? Colors.white.withValues(alpha: .72)
                    : AppColors.mintLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(destination.icon, size: 20),
            ),
            title: Text(
              destination.label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            trailing: selected == destination.id
                ? const Icon(Icons.chevron_right_rounded, size: 20)
                : null,
            onTap: () => onSelected(destination.id),
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      children: children,
    );
  }
}
