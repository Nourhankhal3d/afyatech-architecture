import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/app_colors.dart';

/// The AfyaTech logo from `assets/Logo.jpg` (the same file the existing patient app uses).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 100});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/Logo.jpg',
    height: size,
    width: size,
    fit: BoxFit.contain,
    errorBuilder: (_, _, _) =>
        Icon(Icons.medical_services, size: size, color: AppColors.darkTeal),
  );
}

/// Pill-shaped text field with a leading icon and a hint, as on the existing login screen.
InputDecoration pillDecoration(
  String hint,
  IconData icon, {
  Widget? suffix,
  String? label,
}) => InputDecoration(
  hintText: hint,
  labelText: label,
  hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
  prefixIcon: Icon(icon, color: AppColors.darkTeal),
  suffixIcon: suffix,
  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
);

/// "Login | Sign Up" switch: the active side is a filled teal pill.
class PillTabs extends StatelessWidget {
  const PillTabs({
    super.key,
    required this.left,
    required this.right,
    required this.rightActive,
    required this.onLeft,
    required this.onRight,
  });

  final String left;
  final String right;
  final bool rightActive;
  final VoidCallback onLeft;
  final VoidCallback onRight;

  @override
  Widget build(BuildContext context) {
    Widget side(String text, bool active, VoidCallback onTap) => Expanded(
      child: GestureDetector(
        onTap: active ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: active ? AppColors.darkTeal : Colors.transparent,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Center(
            child: Text(
              text,
              style: TextStyle(
                color: active ? Colors.white : Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        children: [
          side(left, !rightActive, onLeft),
          side(right, rightActive, onRight),
        ],
      ),
    );
  }
}

/// Header of the patient home: logo, "Welcome back" with the user's name and a bell.
class WelcomeHeader extends StatelessWidget {
  const WelcomeHeader({super.key, required this.name, this.onBell});

  final String name;
  final VoidCallback? onBell;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const AppLogo(size: 40),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Welcome back,',
              style: TextStyle(color: AppColors.navigationTeal, fontSize: 12),
            ),
            Text(
              name,
              style: const TextStyle(
                color: AppColors.navigationTeal,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
      if (onBell != null)
        IconButton(
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            elevation: 2,
          ),
          icon: const Icon(
            Icons.notifications_none_rounded,
            color: AppColors.navigationTeal,
          ),
          onPressed: onBell,
        ),
    ],
  );
}

/// White rounded search bar with a soft shadow. Read-only when [onTap] is given.
class SearchBar24 extends StatelessWidget {
  const SearchBar24({
    super.key,
    this.onChanged,
    this.onTap,
    this.hint = 'Search doctor or specialty...',
    this.trailing,
  });

  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final String hint;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
    height: 56,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.05),
          blurRadius: 15,
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: Row(
      children: [
        const Icon(Icons.search, color: AppColors.darkTeal),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            readOnly: onTap != null,
            onTap: onTap,
            onChanged: onChanged,
            style: const TextStyle(
              color: AppColors.navigationTeal,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.onSeeAll});

  final String title;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppColors.navigationTeal,
        ),
      ),
      if (onSeeAll != null)
        GestureDetector(
          onTap: onSeeAll,
          child: const Row(
            children: [
              Text(
                'See All',
                style: TextStyle(fontSize: 12, color: AppColors.primaryCyan),
              ),
              Icon(Icons.chevron_right, size: 16, color: AppColors.primaryCyan),
            ],
          ),
        ),
    ],
  );
}

/// Bottom navigation of the patient app: the selected item is an orange pill.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.selected,
    required this.onTap,
    this.items = const [
      (Icons.home, 'Home'),
      (Icons.calendar_month_outlined, 'Schedule'),
      (Icons.priority_high, 'Priority'),
      (Icons.notifications_none, 'Alerts'),
      (Icons.person_outline, 'Profile'),
    ],
  });

  final int selected;
  final ValueChanged<int> onTap;
  final List<(IconData, String)> items;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 24),
    decoration: const BoxDecoration(
      color: AppColors.background,
      border: Border(top: BorderSide(color: Color(0xFFE5E5E5))),
    ),
    child: SafeArea(
      top: false,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final (i, item) in items.indexed)
            GestureDetector(
              onTap: () => onTap(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: i == selected
                      ? AppColors.burntOrange
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.$1,
                      color: i == selected
                          ? Colors.white
                          : AppColors.navigationTeal,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.$2,
                      style: TextStyle(
                        fontSize: 10,
                        color: i == selected
                            ? Colors.white
                            : AppColors.navigationTeal,
                        fontWeight: i == selected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Dark-teal highlight card (the "Virtual Queue" card style).
class TealCard extends StatelessWidget {
  const TealCard({super.key, required this.child, this.onTap, this.color});

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.darkTeal;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: c.withValues(alpha: 0.3),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: child,
      ),
    );
  }
}

/// A doctor row/card: pastel-blue rounded card with avatar, name, specialty and fee.
class DoctorTile extends StatelessWidget {
  const DoctorTile({
    super.key,
    required this.name,
    required this.specialty,
    this.fee,
    this.photoUrl,
    this.onTap,
  });

  final String name;
  final String specialty;
  final String? fee;
  final String? photoUrl;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.pastelBlue,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          DoctorAvatar(name: name, photoUrl: photoUrl, size: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.navigationTeal,
                    fontSize: 15,
                  ),
                ),
                Text(
                  specialty,
                  style: const TextStyle(
                    color: AppColors.navigationTeal,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (fee != null)
            Text(
              fee!,
              style: const TextStyle(
                color: AppColors.navigationTeal,
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
    ),
  );
}

/// Photo when the doctor has a `photoUrl`, otherwise the initials on a pastel circle.
class DoctorAvatar extends StatelessWidget {
  const DoctorAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.size = 56,
  });

  final String name;
  final String? photoUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = name
        .replaceFirst(RegExp(r'^Dr\.?\s*', caseSensitive: false), '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        initials.isEmpty ? 'Dr' : initials,
        style: const TextStyle(
          color: AppColors.darkTeal,
          fontWeight: FontWeight.bold,
          fontSize: 18,
        ),
      ),
    );
    if (photoUrl == null || photoUrl!.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.network(
        photoUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

/// Orange full-width call-to-action button (e.g. "Proceed to Confirmation").
class OrangeButton extends StatelessWidget {
  const OrangeButton({super.key, required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 52,
    child: ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.burntOrange,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.burntOrange.withValues(alpha: 0.4),
        disabledForegroundColor: Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
    ),
  );
}

/// Home-menu row used by the doctor, receptionist and administrator homes: rounded pastel tile,
/// icon on a white circle, title and a chevron (same look as the patient app's tiles).
class MenuTile extends StatelessWidget {
  const MenuTile({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.6),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.navigationTeal),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppColors.navigationTeal,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.navigationTeal,
                    ),
                  ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.navigationTeal),
        ],
      ),
    ),
  );
}

/// Small rounded status label ("Confirmed", "Awaiting payment", ...).
class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, this.color = AppColors.pastelBlue});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.bold,
        color: AppColors.navigationTeal,
      ),
    ),
  );
}

/// Small teal label above a form field, as in the original design.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.optional = false});

  final String text;
  final bool optional;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 6, top: 4),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(
          text: text,
          children: [
            if (optional)
              const TextSpan(
                text: ' (Optional)',
                style: TextStyle(fontSize: 11),
              ),
          ],
        ),
        style: const TextStyle(color: AppColors.darkTeal, fontSize: 13),
      ),
    ),
  );
}
