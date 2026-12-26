import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/rideflow_models.dart';
import '../state/rideflow_controller.dart';
import 'rideflow_theme.dart';

/// SRC-047: Safely pops the current route if a back stack exists; otherwise falls back to
/// the active role home (or `/login` when unauthenticated) instead of throwing `GoError`.
void safePopOrGo(BuildContext context, {String? fallback}) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    if (router.canPop()) {
      router.pop();
      return;
    }
    String target = fallback ?? '/home';
    if (fallback == null) {
      try {
        final ctrl = ProviderScope.containerOf(context, listen: false).read(rideFlowProvider);
        target = ctrl.isAuthenticated ? ctrl.routeForRole(ctrl.activeRole) : '/login';
      } catch (_) {
        target = '/home';
      }
    }
    router.go(target);
    return;
  }
  Navigator.of(context).maybePop();
}

enum RideFlowButtonStyle { royalBlue, deepNavy, emerald, dangerRed }

enum RideFlowTab { home, search, publish, chat, profile }

class RideFlowLogoMark extends StatelessWidget {
  final double size;
  const RideFlowLogoMark({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _LogoPainter(),
    );
  }
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final sw = w * 0.14;

    final topPaint = Paint()
      ..shader = const LinearGradient(
        colors: [RideFlowColors.skyAccent, RideFlowColors.royalBlue],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final topPath = Path()
      ..moveTo(w * 0.18, h * 0.42)
      ..lineTo(w * 0.48, h * 0.16)
      ..lineTo(w * 0.82, h * 0.48)
      ..lineTo(w * 0.62, h * 0.66);
    canvas.drawPath(topPath, topPaint);

    final bottomPaint = Paint()
      ..shader = const LinearGradient(
        colors: [RideFlowColors.royalBlue, RideFlowColors.skyAccent],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bottomPath = Path()
      ..moveTo(w * 0.82, h * 0.58)
      ..lineTo(w * 0.52, h * 0.84)
      ..lineTo(w * 0.18, h * 0.52)
      ..lineTo(w * 0.38, h * 0.34);
    canvas.drawPath(bottomPath, bottomPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class RideFlowAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final bool isClose;
  final Widget? trailing;

  const RideFlowAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.isClose = false,
    this.trailing,
  });

  @override
  Size get preferredSize => const Size.fromHeight(58);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: RideFlowColors.surface,
      elevation: 0,
      leading: onBack != null
          ? IconButton(
              tooltip: isClose ? 'Close' : 'Back',
              icon: Icon(isClose ? Icons.close : Icons.arrow_back_ios_new_rounded, size: 20),
              onPressed: () {
                try {
                  onBack!();
                } on GoError {
                  safePopOrGo(context);
                }
              },
            )
          : null,
      title: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.25,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: RideFlowColors.textPrimary),
            ),
            if (subtitle != null && subtitle!.isNotEmpty)
              Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: RideFlowColors.royalBlue),
              ),
          ],
        ),
      ),
      actions: trailing != null ? [trailing!, const SizedBox(width: 8)] : null,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, color: RideFlowColors.border),
      ),
    );
  }
}

class RideFlowPrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final RideFlowButtonStyle style;
  final IconData? icon;

  const RideFlowPrimaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.style = RideFlowButtonStyle.deepNavy,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final bg = switch (style) {
      RideFlowButtonStyle.royalBlue => RideFlowColors.royalBlue,
      RideFlowButtonStyle.deepNavy => RideFlowColors.deepNavy,
      RideFlowButtonStyle.emerald => RideFlowColors.emerald,
      RideFlowButtonStyle.dangerRed => RideFlowColors.dangerRed,
    };

    return SizedBox(
      width: double.infinity,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: Colors.white,
          disabledBackgroundColor: RideFlowColors.border,
          disabledForegroundColor: RideFlowColors.textMuted,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 17),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class RideFlowOutlinedButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? textColor;

  const RideFlowOutlinedButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.icon,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: textColor ?? RideFlowColors.textPrimary,
            side: const BorderSide(color: RideFlowColors.border),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RideFlowTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String placeholder;
  final IconData? leadingIcon;
  final Widget? trailing;
  final bool obscureText;
  final int maxLines;
  final bool readOnly;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  const RideFlowTextField({
    super.key,
    required this.controller,
    this.label = '',
    this.placeholder = '',
    this.leadingIcon,
    this.trailing,
    this.obscureText = false,
    this.maxLines = 1,
    this.readOnly = false,
    this.keyboardType,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) ...[
          Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: RideFlowColors.textPrimary)),
          const SizedBox(height: 6),
        ],
        TextField(
          controller: controller,
          obscureText: obscureText,
          maxLines: obscureText ? 1 : maxLines,
          readOnly: readOnly,
          keyboardType: keyboardType,
          onChanged: onChanged,
          style: const TextStyle(fontSize: 14, color: RideFlowColors.textPrimary),
          decoration: InputDecoration(
            hintText: placeholder,
            hintStyle: const TextStyle(color: RideFlowColors.textMuted, fontSize: 14),
            prefixIcon: leadingIcon != null ? Icon(leadingIcon, color: RideFlowColors.textSecondary, size: 20) : null,
            suffixIcon: trailing,
            filled: true,
            fillColor: RideFlowColors.surface,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: RideFlowColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: RideFlowColors.royalBlue, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

class RideFlowCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final Color borderColor;
  final EdgeInsetsGeometry padding;

  const RideFlowCard({
    super.key,
    required this.child,
    this.onTap,
    this.color = RideFlowColors.surface,
    this.borderColor = RideFlowColors.border,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class SelectableOptionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  const SelectableOptionCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? RideFlowColors.softBlueTint : RideFlowColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? RideFlowColors.royalBlue : RideFlowColors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: selected ? RideFlowColors.royalBlue.withValues(alpha: 0.14) : RideFlowColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 20, color: selected ? RideFlowColors.royalBlue : RideFlowColors.textSecondary),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: RideFlowColors.textPrimary)),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                    ],
                  ],
                ),
              ),
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? RideFlowColors.royalBlue : RideFlowColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class UserAvatarBadge extends StatelessWidget {
  final String initials;
  final double size;
  final bool isVerified;
  final bool isOnline;

  const UserAvatarBadge({
    super.key,
    required this.initials,
    this.size = 46,
    this.isVerified = false,
    this.isOnline = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: RideFlowColors.softBlueTint,
              border: Border.all(color: RideFlowColors.softBlueBorder, width: 1.5),
            ),
            alignment: Alignment.center,
            child: Text(
              initials.length > 2 ? initials.substring(0, 2).toUpperCase() : initials.toUpperCase(),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: size * 0.36,
                color: RideFlowColors.royalBlueDark,
              ),
            ),
          ),
          if (isVerified)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: size * 0.34,
                height: size * 0.34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: RideFlowColors.royalBlue,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Icon(Icons.check, color: Colors.white, size: size * 0.2),
              ),
            )
          else if (isOnline)
            Positioned(
              right: 1,
              bottom: 1,
              child: Container(
                width: size * 0.28,
                height: size * 0.28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: RideFlowColors.emerald,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  final String text;
  final Color backgroundColor;
  final Color textColor;

  const StatusPill({
    super.key,
    required this.text,
    required this.backgroundColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(50),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: textColor),
      ),
    );
  }
}

class RideFlowBottomBar extends StatelessWidget {
  final RideFlowTab selectedTab;
  final ValueChanged<RideFlowTab> onSelectTab;
  final bool useNavyFab;
  final bool showPublishFab;

  const RideFlowBottomBar({
    super.key,
    required this.selectedTab,
    required this.onSelectTab,
    this.useNavyFab = false,
    this.showPublishFab = true,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SizedBox(
        height: showPublishFab ? 78 : 64,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Container(
              height: 64,
              decoration: const BoxDecoration(
                color: RideFlowColors.surface,
                border: Border(top: BorderSide(color: RideFlowColors.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _NavItem(
                      icon: Icons.home_rounded,
                      label: 'Home',
                      selected: selectedTab == RideFlowTab.home,
                      onTap: () => onSelectTab(RideFlowTab.home),
                    ),
                  ),
                  Expanded(
                    child: _NavItem(
                      icon: Icons.search_rounded,
                      label: 'Rides',
                      selected: selectedTab == RideFlowTab.search,
                      onTap: () => onSelectTab(RideFlowTab.search),
                    ),
                  ),
                  if (showPublishFab) const SizedBox(width: 64),
                  Expanded(
                    child: _NavItem(
                      icon: Icons.chat_bubble_outline_rounded,
                      label: 'Inbox',
                      selected: selectedTab == RideFlowTab.chat,
                      onTap: () => onSelectTab(RideFlowTab.chat),
                    ),
                  ),
                  Expanded(
                    child: _NavItem(
                      icon: Icons.person_outline_rounded,
                      label: 'Profile',
                      selected: selectedTab == RideFlowTab.profile,
                      onTap: () => onSelectTab(RideFlowTab.profile),
                    ),
                  ),
                ],
              ),
            ),
            if (showPublishFab)
              Positioned(
                top: 0,
                child: Semantics(
                  label: 'Publish ride',
                  button: true,
                  child: GestureDetector(
                    onTap: () => onSelectTab(RideFlowTab.publish),
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: useNavyFab ? RideFlowColors.deepNavy : RideFlowColors.royalBlue,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: RideFlowColors.midnightNavy.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.add, color: Colors.white, size: 28),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({required this.icon, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = selected ? RideFlowColors.royalBlue : RideFlowColors.textMuted;
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, fontWeight: selected ? FontWeight.w600 : FontWeight.w400, color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 4-Role Switcher Pill for switching seamlessly between Passenger, Driver, Publisher, and Admin workspaces.
class RoleSwitcherPill extends StatelessWidget {
  final UserRole activeRole;
  final ValueChanged<UserRole> onSelectRole;
  final bool darkHeader;

  const RoleSwitcherPill({
    super.key,
    required this.activeRole,
    required this.onSelectRole,
    this.darkHeader = true,
  });

  static IconData iconForRole(UserRole role) => switch (role) {
        UserRole.passenger => Icons.airline_seat_recline_normal_rounded,
        UserRole.driver => Icons.directions_car_filled_rounded,
        UserRole.publisher => Icons.business_center_rounded,
        UserRole.admin => Icons.admin_panel_settings_rounded,
      };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Switch role, current role ${activeRole.label}',
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _openRoleSheet(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: darkHeader ? Colors.white.withValues(alpha: 0.16) : RideFlowColors.softBlueTint,
                borderRadius: BorderRadius.circular(50),
                border: Border.all(
                  color: darkHeader ? Colors.white.withValues(alpha: 0.25) : RideFlowColors.softBlueBorder,
                ),
              ),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.15,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      iconForRole(activeRole),
                      size: 14,
                      color: darkHeader ? Colors.white : RideFlowColors.royalBlue,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      activeRole.label,
                      style: TextStyle(
                        color: darkHeader ? Colors.white : RideFlowColors.royalBlueDark,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: darkHeader ? Colors.white : RideFlowColors.royalBlue,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openRoleSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RideFlowColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: RideFlowColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Switch RideFlow Workspace',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  '4-Role Architecture: Passenger • Driver • Publisher • Admin',
                  style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                ),
                const SizedBox(height: 14),
                ...UserRole.values.map((role) {
                  final selected = role == activeRole;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SelectableOptionCard(
                      title: role.label,
                      subtitle: role.subtitle,
                      icon: iconForRole(role),
                      selected: selected,
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        onSelectRole(role);
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }
}
