import 'package:flutter/material.dart';

import '../../models/CodAreaModel.dart';
import '../../repositories/cod_area_repository.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// Sheet pemilih lokasi (preset Area COD) dengan kolom pencarian.
///
/// [onSelected] menerima area terpilih, atau `null` saat pengguna memilih
/// "Semua Lokasi". Preset diambil dari `GET /api/v1/cod-areas` dan jatuh ke
/// daftar cadangan bila endpoint gagal.
Future<void> showLocationPickerSheet(
  BuildContext context, {
  required ValueChanged<CodAreaModel?> onSelected,
  String? selectedLabel,
}) async {
  List<CodAreaModel> areas;
  try {
    areas = await CodAreaRepository().fetchAll();
  } catch (_) {
    areas = CodAreaRepository.fallback;
  }
  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surfaceElevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => _LocationPickerSheet(
      areas: areas,
      selectedLabel: selectedLabel,
      onSelected: (area) {
        Navigator.pop(sheetContext);
        onSelected(area);
      },
    ),
  );
}

class _LocationPickerSheet extends StatefulWidget {
  const _LocationPickerSheet({
    required this.areas,
    required this.onSelected,
    this.selectedLabel,
  });

  final List<CodAreaModel> areas;
  final ValueChanged<CodAreaModel?> onSelected;
  final String? selectedLabel;

  @override
  State<_LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<_LocationPickerSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CodAreaModel> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.areas;
    return widget.areas.where((area) {
      return area.name.toLowerCase().contains(q) ||
          area.city.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.7;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Pilih Lokasi', style: AppTextStyles.h5()),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: 'Tutup',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Cari kampus, kelurahan, atau kota...',
                  prefixIcon: Icon(Icons.search, size: 20),
                  isDense: true,
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  ListTile(
                    leading: const Icon(Icons.public),
                    title: const Text('Semua Lokasi'),
                    trailing: widget.selectedLabel == null
                        ? const Icon(Icons.check, color: AppColors.lime700)
                        : null,
                    onTap: () => widget.onSelected(null),
                  ),
                  const Divider(height: 1),
                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Lokasi tidak ditemukan.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.caption().copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    )
                  else
                    for (final area in filtered)
                      ListTile(
                        leading: const Icon(Icons.place_outlined),
                        title: Text(area.name),
                        subtitle:
                            area.city.isEmpty ? null : Text(area.city),
                        trailing: (widget.selectedLabel == area.name ||
                                widget.selectedLabel == area.city)
                            ? const Icon(
                                Icons.check,
                                color: AppColors.lime700,
                              )
                            : null,
                        onTap: () => widget.onSelected(area),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
