import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// Data satu menu di navbar bawah.
class NavItemData {
  const NavItemData({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.badgeCount = 0,
    this.badgeColor,
    this.badgeTextColor,
  });

  final String label;
  final IconData icon; // ikon saat tidak aktif
  final IconData selectedIcon; // ikon saat aktif

  /// Angka badge kecil di kanan atas ikon (0 = tidak tampil).
  final int badgeCount;

  /// Warna latar badge (default merah untuk chat).
  final Color? badgeColor;

  /// Warna teks badge (default putih).
  final Color? badgeTextColor;
}

/// Memberi akses ke tab utama dari halaman mana pun di dalam [MainShell].
///
/// Dipakai mis. empty-state Favorit untuk benar-benar pindah ke tab Home,
/// bukan sekadar menampilkan snackbar.
class MainShellScope extends InheritedWidget {
  const MainShellScope({
    super.key,
    required this.selectTab,
    required this.tabIndex,
    required super.child,
  });

  final void Function(int index) selectTab;

  /// Indeks tab aktif. Halaman bisa mendengarkannya untuk memuat ulang data
  /// saat tabnya dibuka kembali (mis. daftar Favorit).
  final ValueListenable<int> tabIndex;

  static MainShellScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<MainShellScope>();
  }

  @override
  bool updateShouldNotify(MainShellScope oldWidget) => false;
}

/// Kerangka halaman utama: isi halaman + navbar pil di bawah.
///
/// Dipakai bersama oleh UserNavbar dan AdminNavbar. Bedanya hanya di daftar
/// [items] (menu) dan [pages] (halaman). Urutan [items] harus sama dengan
/// urutan [pages].
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.items,
    required this.pages,
    this.onBeforeChange,
  });

  final List<NavItemData> items;
  final List<Widget> pages;
  final bool Function(int index)? onBeforeChange;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  final ValueNotifier<int> _indexNotifier = ValueNotifier<int>(0);

  @override
  void dispose() {
    _indexNotifier.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    assert(
      widget.items.length == widget.pages.length,
      'Jumlah items dan pages harus sama.',
    );
  }

  void _select(int index) {
    if (index == _index) return;
    if (widget.onBeforeChange != null && !widget.onBeforeChange!(index)) {
      return;
    }
    setState(() => _index = index);
    _indexNotifier.value = index;
  }

  @override
  Widget build(BuildContext context) {
    // Saat keyboard terbuka, sembunyikan navbar.
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return MainShellScope(
      selectTab: _select,
      tabIndex: _indexNotifier,
      child: Scaffold(
        // IndexedStack menjaga posisi scroll & isi form tiap tab.
        body: IndexedStack(index: _index, children: widget.pages),
        bottomNavigationBar: keyboardOpen
            ? null
            : _BottomPillNav(
                items: widget.items,
                index: _index,
                onChanged: _select,
              ),
      ),
    );
  }
}

/// Navbar bentuk pil di bagian bawah (gaya mengikuti website).
class _BottomPillNav extends StatelessWidget {
  const _BottomPillNav({
    required this.items,
    required this.index,
    required this.onChanged,
  });

  final List<NavItemData> items;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Center(
        // heightFactor 1 membuat tinggi navbar mengikuti isi (bukan memenuhi
        // seluruh tinggi layar), sehingga area body tidak terdorong ke nol.
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Material(
            color: Colors.white.withValues(alpha: 0.96),
            elevation: 10,
            shadowColor: AppColors.charcoal.withValues(alpha: 0.18),
            shape: const StadiumBorder(
              side: BorderSide(color: AppColors.neutral300),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              height: 62,
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    _NavItem(
                      data: items[i],
                      selected: i == index,
                      onTap: () => onChanged(i),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.data,
    required this.selected,
    required this.onTap,
  });

  final NavItemData data;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.lime700 : AppColors.textPrimary;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 30,
              height: 28,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Icon(
                    selected ? data.selectedIcon : data.icon,
                    size: 25,
                    color: color,
                  ),
                  if (data.badgeCount > 0)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        constraints: const BoxConstraints(minWidth: 16),
                        height: 16,
                        decoration: BoxDecoration(
                          color: data.badgeColor ?? AppColors.errorBase,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          data.badgeCount > 99 ? '99+' : '${data.badgeCount}',
                          style: AppTextStyles.caption().copyWith(
                            fontSize: 9,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            color: data.badgeTextColor ?? Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              data.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption().copyWith(
                color: color,
                fontSize: 11,
                height: 1.1,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Halaman sementara untuk tab yang belum dibuat.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(child: Text(title, style: AppTextStyles.h4())),
    );
  }
}
