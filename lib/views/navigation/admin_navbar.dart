import 'package:flutter/material.dart';

import 'user_navbar.dart';

/// Navbar untuk Admin.
///
/// Website memakai navigasi bawah yang sama untuk semua peran
/// (Home · Favorite · Jual · Transaksi · Chat). Pintu masuk Dashboard Admin
/// dipindahkan ke header (ikon dashboard) agar tidak menggeser tab Transaksi.
class AdminNavbar extends StatelessWidget {
  const AdminNavbar({super.key});

  @override
  Widget build(BuildContext context) {
    return const UserNavbar();
  }
}
