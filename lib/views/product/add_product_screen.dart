import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../controllers/AddProductController.dart';
import '../../controllers/AuthController.dart';
import '../../controllers/HomeController.dart';
import '../../core/api_exception.dart';
import '../../models/CategoryModel.dart';
import '../../models/CodAreaModel.dart';
import '../../models/ProductModel.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../auth/login_popup.dart';
import '../widgets/app_network_image.dart';
import '../widgets/app_toast.dart';
import 'product_detail.dart';

/// Halaman "Jual Produk" (versi mobile).
///
/// Dipakai sebagai salah satu tab di UserNavbar, jadi tidak ada tombol back
/// saat menambah produk.
///
/// Bila [initialProduct] diisi, halaman ini berubah menjadi mode EDIT:
/// form terisi data produk, gambar lama ditampilkan read-only, dan tombol
/// submit menyimpan perubahan (`PUT /api/v1/products/{id}`).
///
/// Urutan isi halaman (sama seperti wireframe):
///   1. Kotak "Pilih Sampai 3 Gambar Produk"
///   2. Daftar gambar terpilih (bisa digeser untuk mengubah urutan, gambar
///      pertama = cover)
///   3. Kartu form: nama, kategori, kondisi, harga, deskripsi, lokasi,
///      patokan lokasi, lalu tombol "Pasang Barang"
class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key, this.initialProduct});

  /// Produk yang akan diubah. `null` = mode tambah produk.
  final ProductModel? initialProduct;

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  // ---------------------------------------------------------------------------
  // DATA & STATE
  // ---------------------------------------------------------------------------

  /// Maksimal gambar yang boleh dipilih.
  static const _maxImages = 3;

  /// Kondisi yang diterima backend (harus persis sama).
  static const _conditions = [
    'Seperti baru',
    'Dirawat dengan baik',
    'Bekas pakai',
  ];

  // Kunci untuk mengecek semua kolom form sekaligus (validate()).
  final _formKey = GlobalKey<FormState>();

  // Alat untuk membuka galeri.
  final _picker = ImagePicker();

  // Controller = "pegangan" untuk membaca / mengosongkan isi kolom teks.
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _descController = TextEditingController();
  final _locationController = TextEditingController();
  final _landmarkController = TextEditingController();

  // Pengelola data kategori & area COD dari API.
  late final AddProductController _controller;

  // Gambar yang dipilih. Urutan list = urutan tampil. Index 0 = cover.
  final List<XFile> _images = [];

  // Kategori terpilih (null = belum memilih).
  CategoryModel? _selectedCategory;

  // Area COD terpilih. Bila user mengetik manual, area ini dikosongkan lagi.
  CodAreaModel? _selectedArea;

  // Index kondisi terpilih. Default 0 ("Seperti baru").
  int _conditionIndex = 0;

  // Sedang mengirim produk ke server.
  bool _isSubmitting = false;

  /// Mode edit: form diisi dari [AddProductScreen.initialProduct].
  bool get _isEditing => widget.initialProduct != null;

  @override
  void initState() {
    super.initState();
    _controller = AddProductController();
    _controller.addListener(_onControllerChanged);
    _locationController.addListener(_onLocationChanged);

    // Mode edit: isi form dengan data produk yang mau diubah.
    final product = widget.initialProduct;
    if (product != null) {
      _nameController.text = product.title;
      // Kolom harga hanya menerima digit, jadi kirim angka mentah.
      _priceController.text = product.price > 0 ? product.price.toString() : '';
      _descController.text = product.description ?? '';
      _locationController.text = product.location;
      _landmarkController.text = product.patokanLokasi ?? '';

      // Samakan kondisi dengan daftar yang diterima backend
      // (trim + case-insensitive).
      final targetCondition = product.condition.trim().toLowerCase();
      final conditionIndex = _conditions.indexWhere(
        (condition) => condition.trim().toLowerCase() == targetCondition,
      );
      if (conditionIndex >= 0) _conditionIndex = conditionIndex;
    }

    // Muat setelah frame pertama agar notifyListeners() tidak memicu
    // setState saat initState.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.load();
    });
  }

  void _onControllerChanged() {
    if (!mounted) return;
    _syncInitialCategory();
    setState(() {});
  }

  /// Mode edit: setelah kategori dari API selesai dimuat, pilih kategori yang
  /// namanya sama dengan kategori produk lama. Hanya sekali (tidak berulang).
  void _syncInitialCategory() {
    if (!_isEditing) return;
    if (_selectedCategory != null) return;
    if (_controller.categoryStatus != CategoryLoadStatus.ready) return;

    final target =
        (widget.initialProduct?.categoryName ?? '').trim().toLowerCase();
    if (target.isEmpty) return;

    for (final category in _controller.categories) {
      if (category.name.trim().toLowerCase() == target) {
        _selectedCategory = category;
        return;
      }
    }
  }

  /// Ketikan manual pada "Lokasi Barang" membatalkan area COD terpilih,
  /// supaya koordinat lama tidak ikut terkirim.
  void _onLocationChanged() {
    final area = _selectedArea;
    if (area == null) return;

    final current = _locationController.text.trim();
    if (current == area.city.trim() || current == area.name.trim()) return;

    setState(() => _selectedArea = null);
  }

  @override
  void dispose() {
    // Controller wajib dibuang supaya tidak bocor memori.
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    _locationController.removeListener(_onLocationChanged);
    _nameController.dispose();
    _priceController.dispose();
    _descController.dispose();
    _locationController.dispose();
    _landmarkController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _showSnack(String message, {AppToastType type = AppToastType.info}) {
    showAppToast(context, message: message, type: type);
  }

  /// Buka galeri lalu tambahkan gambar (sampai total 3).
  ///
  /// Mode edit: `_images` hanya berisi gambar BARU, jadi batasnya 3 gambar
  /// baru (gambar lama tetap tersimpan di server).
  Future<void> _pickImages() async {
    final remaining = _maxImages - _images.length;
    if (remaining <= 0) {
      _showSnack(
        _isEditing
            ? 'Maksimal $_maxImages gambar baru. Hapus salah satu dulu.'
            : 'Maksimal $_maxImages gambar. Hapus salah satu dulu.',
        type: AppToastType.warning,
      );
      return;
    }

    final picked = await _picker.pickMultiImage();
    if (picked.isEmpty || !mounted) return; // batal memilih

    setState(() {
      for (final file in picked) {
        if (_images.length >= _maxImages) break;
        // Lewati gambar yang sama (path sama) supaya tidak dobel.
        if (_images.any((e) => e.path == file.path)) continue;
        _images.add(file);
      }
    });

    if (picked.length > remaining) {
      _showSnack('Hanya $_maxImages gambar pertama yang dipakai.');
    }
  }

  void _removeImage(int index) {
    setState(() => _images.removeAt(index));
  }

  /// Dipanggil saat gambar digeser. Memindahkan gambar ke posisi baru.
  void _onReorder(int oldIndex, int newIndex) {
    setState(() {
      // Aturan bawaan Flutter: kalau digeser ke kanan, newIndex harus -1.
      if (newIndex > oldIndex) newIndex -= 1;
      final item = _images.removeAt(oldIndex);
      _images.insert(newIndex, item);
    });
  }

  /// Dipanggil saat tombol "Pasang Barang" ditekan.
  Future<void> _submit() async {
    FocusScope.of(context).unfocus(); // tutup keyboard

    // Tamu harus masuk dulu; jangan kirim apa pun.
    if (AuthController.instance.isGuest) {
      await showLoginPopup(context);
      return;
    }

    if (_isSubmitting) return;

    // validate() menjalankan semua `validator` di form dan menampilkan
    // pesan merah di kolom yang salah. Hasilnya true kalau semua valid.
    final formValid = _formKey.currentState!.validate();

    // Mode tambah wajib punya gambar. Mode edit boleh tanpa gambar baru
    // karena gambar lama tetap tersimpan di server.
    if (!_isEditing && _images.isEmpty) {
      _showSnack('Pilih minimal 1 gambar produk.', type: AppToastType.warning);
      return;
    }
    if (!formValid) return;

    final description = _descController.text.trim();
    if (description.length < 10) {
      _showSnack('Deskripsi minimal 10 karakter.', type: AppToastType.warning);
      return;
    }

    final category = _selectedCategory;
    final categoryId = int.tryParse((category?.id ?? '').trim());
    if (category == null || categoryId == null || categoryId <= 0) {
      _showSnack('Pilih kategori produk.', type: AppToastType.warning);
      return;
    }

    final price = int.tryParse(_priceController.text.trim());
    final city = _locationController.text.trim();
    if (price == null || price <= 0) {
      _showSnack('Harga wajib diisi.', type: AppToastType.warning);
      return;
    }
    if (city.isEmpty) {
      _showSnack('Lokasi barang wajib diisi.', type: AppToastType.warning);
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final area = _selectedArea;
      final newImagePaths = _images.map((e) => e.path).toList();

      if (_isEditing) {
        await _controller.updateProduct(
          productId: widget.initialProduct!.id,
          judul: _nameController.text.trim(),
          categoryId: categoryId,
          kondisi: _conditions[_conditionIndex],
          harga: price,
          deskripsi: description,
          kota: city,
          patokanLokasi: _landmarkController.text.trim(),
          codPlaceName: area?.label,
          province: area?.province,
          codLat: area?.lat,
          codLng: area?.lng,
          newImagePaths: newImagePaths,
        );

        if (!mounted) return;
        _showSnack('Perubahan produk berhasil disimpan.',
            type: AppToastType.success);
        Navigator.pop(context, true);
        return;
      }

      final created = await _controller.createProduct(
        judul: _nameController.text.trim(),
        categoryId: categoryId,
        kondisi: _conditions[_conditionIndex],
        harga: price,
        deskripsi: description,
        kota: city,
        patokanLokasi: _landmarkController.text.trim(),
        codPlaceName: area?.label,
        province: area?.province,
        codLat: area?.lat,
        codLng: area?.lng,
        imagePaths: newImagePaths,
      );

      if (!mounted) return;
      _showSnack('Produk berhasil dipasang.', type: AppToastType.success);
      _resetForm();
      // Segarkan beranda di latar belakang agar produk baru langsung muncul.
      HomeController.instance.load(silent: true, force: true);
      // Seperti website: setelah berhasil, buka detail produk yang baru
      // dipasang agar penjual bisa langsung memeriksa tampilannya.
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (context) => ProductDetailPage(product: created.product),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      final imagesError = _firstError(e.errors['images']);
      _showSnack(imagesError ?? e.displayMessage, type: AppToastType.error);
    } catch (_) {
      if (!mounted) return;
      _showSnack(
        _isEditing
            ? 'Gagal menyimpan perubahan. Coba lagi.'
            : 'Gagal memasang produk. Coba lagi.',
        type: AppToastType.error,
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Ambil pesan pertama dari error validasi Laravel (String / List).
  String? _firstError(dynamic value) {
    if (value is String && value.isNotEmpty) return value;
    if (value is List && value.isNotEmpty) {
      final first = value.first;
      if (first != null && first.toString().isNotEmpty) {
        return first.toString();
      }
    }
    return null;
  }

  void _retryCategories() {
    setState(() => _selectedCategory = null);
    _controller.loadCategories(forceRefresh: true);
  }

  /// Bottom sheet daftar area COD. Memilih area mengisi "Lokasi Barang"
  /// sekaligus menyimpan kota/provinsi/koordinat untuk payload produk.
  Future<void> _pickCodArea() async {
    FocusScope.of(context).unfocus();

    final selected = await showModalBottomSheet<CodAreaModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final areas = _controller.codAreas;
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Pilih Area COD',
                          style: AppTextStyles.h4().copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.charcoal,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    if (_controller.isLoadingAreas)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(ctx).size.height * 0.55,
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: areas.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, i) {
                            final area = areas[i];
                            final isSelected = _selectedArea?.id == area.id;
                            final subtitle = area.city.isEmpty
                                ? 'Area COD'
                                : area.province == null ||
                                        area.province!.isEmpty
                                    ? area.city
                                    : '${area.city}, ${area.province}';

                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                isSelected
                                    ? Icons.radio_button_checked
                                    : Icons.location_on_outlined,
                                color: isSelected
                                    ? AppColors.lime700
                                    : AppColors.textSecondary,
                              ),
                              title: Text(
                                area.name,
                                style: AppTextStyles.label().copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                subtitle,
                                style: AppTextStyles.caption().copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              onTap: () => Navigator.pop(ctx, area),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );

    if (selected == null || !mounted) return;

    // Isi teks dulu, baru simpan area. Listener lokasi akan melihat teks yang
    // sama dengan city/name sehingga area tidak langsung dikosongkan.
    _locationController.text =
        selected.city.isEmpty ? selected.name : selected.city;
    setState(() => _selectedArea = selected);
  }

  /// Kosongkan form setelah berhasil. Layar ini tetap hidup di IndexedStack,
  /// jadi tanpa reset isinya masih tersisa saat kembali ke tab ini.
  void _resetForm() {
    _formKey.currentState?.reset();
    _nameController.clear();
    _priceController.clear();
    _descController.clear();
    _locationController.clear();
    _landmarkController.clear();
    setState(() {
      _images.clear();
      _selectedCategory = null;
      _selectedArea = null;
      _conditionIndex = 0;
    });
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false, // bagian bawah sudah diurus navbar
        child: GestureDetector(
          // Tap area kosong -> keyboard tertutup.
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusScope.of(context).unfocus(),
          child: SingleChildScrollView(
            // Menggeser layar juga menutup keyboard.
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header: mode tambah tetap tanpa tombol back (tab navbar).
                if (_isEditing)
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Kembali',
                        onPressed: () => Navigator.maybePop(context),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        icon: const Icon(
                          Icons.arrow_back,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text('Edit Produk', style: AppTextStyles.h3()),
                      ),
                    ],
                  )
                else
                  Text('Jual Produk', style: AppTextStyles.h3()),
                const SizedBox(height: 16),

                // 0. Gambar lama (read-only, hanya saat edit).
                if (_isEditing) ...[
                  _buildCurrentImages(),
                  const SizedBox(height: 16),
                ],

                // 1. Kotak pilih gambar
                _ImagePickerBox(
                  onTap: _pickImages,
                  title: _isEditing
                      ? 'Tambah Gambar Baru'
                      : 'Pilih Sampai 3 Gambar Produk',
                  caption: _isEditing
                      ? 'Maksimal 3 gambar baru. Gambar pertama menjadi cover.'
                      : 'Gambar pertama akan digunakan sebagai cover produk.',
                ),

                // 2. Daftar gambar terpilih (hanya muncul kalau sudah ada)
                if (_images.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildReorderHint(),
                  const SizedBox(height: 8),
                  _buildImageList(),
                ],

                const SizedBox(height: 16),

                // 3. Kartu form
                _buildFormCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Bagian "Gambar saat ini" pada mode edit: thumbnail dari server,
  /// read-only (tidak bisa dihapus / diurutkan di sini).
  Widget _buildCurrentImages() {
    final images = widget.initialProduct?.galleryImages ?? const <String>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Gambar saat ini',
          style: AppTextStyles.h5().copyWith(fontSize: 16),
        ),
        const SizedBox(height: 4),
        Text(
          'Gambar lama tidak dapat dihapus dari sini.',
          style:
              AppTextStyles.caption().copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 8),
        if (images.isEmpty)
          Text(
            'Produk ini belum memiliki gambar.',
            style: AppTextStyles.body().copyWith(color: AppColors.textMuted),
          )
        else
          SizedBox(
            height: 96,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 96,
                    height: 96,
                    child: AppNetworkImage(
                      url: images[i],
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: AppColors.neutral200,
                        child: const Icon(
                          Icons.broken_image_outlined,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  /// Teks petunjuk "geser untuk mengatur urutan".
  Widget _buildReorderHint() {
    return Row(
      children: [
        const Icon(Icons.drag_indicator,
            size: 18, color: AppColors.textPrimary),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            'Tahan lalu geser gambar untuk mengatur urutan tampilan.',
            style: AppTextStyles.label(),
          ),
        ),
      ],
    );
  }

  /// Baris gambar terpilih yang bisa diurutkan dengan tahan-lalu-geser.
  Widget _buildImageList() {
    // LayoutBuilder dipakai supaya ukuran tiap gambar menyesuaikan lebar layar:
    // 3 gambar + 2 jarak (8px) = lebar penuh.
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final tileSize =
            (constraints.maxWidth - gap * (_maxImages - 1)) / _maxImages;

        return SizedBox(
          // Tinggi = ukuran gambar + ruang label "Cover" (22px).
          height: tileSize + 22,
          child: ReorderableListView.builder(
            scrollDirection: Axis.horizontal,
            // Matikan ikon drag bawaan; kita pakai tahan-lama (long press).
            buildDefaultDragHandles: false,
            itemCount: _images.length,
            onReorder: _onReorder,
            itemBuilder: (context, i) {
              final file = _images[i];
              return ReorderableDelayedDragStartListener(
                // key wajib unik per item supaya animasi geser benar.
                key: ValueKey(file.path),
                index: i,
                child: Padding(
                  // Jarak antar gambar (kecuali yang terakhir).
                  padding: EdgeInsets.only(
                    right: i == _images.length - 1 ? 0 : gap,
                  ),
                  child: _ImageTile(
                    file: file,
                    size: tileSize,
                    isCover: i == 0, // urutan pertama = cover
                    onRemove: () => _removeImage(i),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  /// Kartu putih berisi semua kolom form.
  Widget _buildFormCard() {
    const gap = SizedBox(height: 16); // jarak antar bagian

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- Nama Produk ---
            const _FieldLabel('Nama Produk'),
            TextFormField(
              controller: _nameController,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.sentences,
              style: AppTextStyles.body(),
              decoration: _decoration(hint: 'Masukkan nama barang...'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Nama produk wajib diisi'
                  : null,
            ),
            gap,

            // --- Kategori Produk ---
            const _FieldLabel('Kategori Produk'),
            _buildCategoryField(),
            gap,

            // --- Kondisi Produk (pilih salah satu) ---
            const _FieldLabel('Kondisi Produk'),
            Wrap(
              spacing: 8, // jarak horizontal antar pil
              runSpacing: 8, // jarak vertikal kalau turun baris
              children: [
                for (var i = 0; i < _conditions.length; i++)
                  _ChoicePill(
                    label: _conditions[i],
                    selected: i == _conditionIndex,
                    onTap: () => setState(() => _conditionIndex = i),
                  ),
              ],
            ),
            gap,

            // --- Harga (hanya angka) ---
            const _FieldLabel('Harga'),
            TextFormField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              // Hanya boleh angka 0-9.
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: AppTextStyles.body(),
              decoration: _decoration(
                hint: 'Masukkan harga...',
                prefix: Text(
                  'Rp.',
                  style: AppTextStyles.label()
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              validator: (v) {
                final price = int.tryParse(v ?? '');
                if (price == null || price <= 0) return 'Harga wajib diisi';
                return null;
              },
            ),
            gap,

            // --- Deskripsi (minimal 10 karakter) ---
            const _FieldLabel('Deskripsi'),
            TextFormField(
              controller: _descController,
              keyboardType: TextInputType.multiline,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              style: AppTextStyles.body(),
              decoration: _decoration(
                hint: 'Jelaskan kondisi, ukuran, kelengkapan, kekurangan, '
                    'atau hal lain yang perlu diketahui pembeli...',
              ),
              validator: (v) {
                final text = v?.trim() ?? '';
                if (text.length < 10) {
                  return 'Deskripsi minimal 10 karakter';
                }
                return null;
              },
            ),
            gap,

            // --- Lokasi Barang ---
            const _FieldLabel('Lokasi Barang'),
            TextFormField(
              controller: _locationController,
              textInputAction: TextInputAction.next,
              style: AppTextStyles.body(),
              decoration: _decoration(
                hint: 'Cari lokasi atau area...',
                prefix: const Icon(Icons.search,
                    size: 20, color: AppColors.textSecondary),
                suffix: IconButton(
                  tooltip: 'Pilih area COD',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  icon: const Icon(Icons.location_on_outlined,
                      size: 20, color: AppColors.textSecondary),
                  onPressed: _pickCodArea,
                ),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Lokasi barang wajib diisi'
                  : null,
            ),
            if (_selectedArea != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.check_circle_rounded,
                      size: 16, color: AppColors.successBase),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Area COD: ${_selectedArea!.label}',
                      style: AppTextStyles.caption()
                          .copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ],
            gap,

            // --- Patokan Lokasi (boleh kosong) ---
            const _FieldLabel('Patokan Lokasi'),
            Text(
              'Tambahkan patokan agar pembeli lebih mudah menemukan lokasi.',
              style: AppTextStyles.label(),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _landmarkController,
              textInputAction: TextInputAction.done,
              style: AppTextStyles.body(),
              decoration: _decoration(hint: 'Contoh: dekat gerbang...'),
            ),
            const SizedBox(height: 20),

            // --- Tombol kirim ---
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.lime,
                  foregroundColor: AppColors.charcoal,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  textStyle: AppTextStyles.h5().copyWith(fontSize: 16),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppColors.charcoal,
                          ),
                        ),
                      )
                    : Text(_isEditing ? 'Simpan Perubahan' : 'Pasang Barang'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Kolom kategori: loading, error + "Coba lagi", atau dropdown dari API.
  Widget _buildCategoryField() {
    if (_controller.categoryStatus == CategoryLoadStatus.loading) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.borderDefault),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            Text(
              'Memuat kategori...',
              style: AppTextStyles.body().copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      );
    }

    if (_controller.categoryStatus == CategoryLoadStatus.error) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.errorTint,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.errorBase.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 20,
                  color: AppColors.errorBase,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _controller.categoryError ?? 'Gagal memuat kategori.',
                    style: AppTextStyles.body()
                        .copyWith(color: AppColors.errorBase),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          TextButton.icon(
            onPressed: _retryCategories,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Coba lagi'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.charcoal,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      );
    }

    return DropdownButtonFormField<CategoryModel>(
      key: ValueKey(_selectedCategory?.id),
      initialValue: _selectedCategory,
      isExpanded: true,
      icon: const Icon(Icons.keyboard_arrow_down_rounded),
      borderRadius: BorderRadius.circular(8),
      style: AppTextStyles.body(),
      decoration: _decoration(hint: 'Pilih kategori...'),
      items: [
        for (final category in _controller.categories)
          DropdownMenuItem<CategoryModel>(
            value: category,
            child: Text(
              category.name,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (v) => setState(() => _selectedCategory = v),
      validator: (v) => v == null ? 'Pilih salah satu kategori' : null,
    );
  }

  /// Tampilan kolom input yang dipakai semua TextField di halaman ini,
  /// supaya konsisten. [prefix]/[suffix] = widget kecil di sisi kolom.
  InputDecoration _decoration({
    required String hint,
    Widget? prefix,
    Widget? suffix,
  }) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: color),
        );

    return InputDecoration(
      isDense: true,
      filled: true,
      fillColor: AppColors.surfaceElevated,
      hintText: hint,
      hintStyle: AppTextStyles.body().copyWith(color: AppColors.textMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      // Prefix diberi jarak kiri 12 dan kanan 8 supaya rapi.
      prefixIcon: prefix == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 12, right: 8),
              child: prefix,
            ),
      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
      suffixIcon: suffix == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 8, right: 8),
              child: suffix,
            ),
      suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
      enabledBorder: border(AppColors.borderDefault),
      focusedBorder: border(AppColors.charcoal),
      errorBorder: border(AppColors.errorBase),
      focusedErrorBorder: border(AppColors.errorBase),
      errorStyle: AppTextStyles.caption().copyWith(color: AppColors.errorBase),
    );
  }
}

// =============================================================================
// KOMPONEN KECIL (private: hanya dipakai di file ini)
// =============================================================================

/// Judul di atas tiap kolom ("Nama Produk", "Harga", dst).
class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: AppTextStyles.h5().copyWith(fontSize: 16),
      ),
    );
  }
}

/// Kotak hijau muda besar berisi ajakan memilih gambar. Ditekan = buka galeri.
/// [title]/[caption] berbeda antara mode tambah dan mode edit.
class _ImagePickerBox extends StatelessWidget {
  const _ImagePickerBox({
    required this.onTap,
    required this.title,
    required this.caption,
  });

  final VoidCallback onTap;
  final String title;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity, // penuh selebar layar
      child: Material(
        color: AppColors.lime100,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.neutral200, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Kotak hitam berisi ikon gambar.
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.charcoal,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.image_outlined,
                    color: AppColors.textOnDark,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.h5(),
                ),
                const SizedBox(height: 4),
                Text(
                  caption,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption()
                      .copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Satu gambar terpilih. Kalau [isCover], dibungkus kotak hijau + label "Cover".
class _ImageTile extends StatelessWidget {
  const _ImageTile({
    required this.file,
    required this.size,
    required this.isCover,
    required this.onRemove,
  });

  final XFile file;
  final double size; // lebar total tile (termasuk padding 4 di tiap sisi)
  final bool isCover;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    // Ukuran gambar sebenarnya = ukuran tile dikurangi padding kiri-kanan.
    final imageSize = size - 8;

    return Container(
      width: size,
      padding: const EdgeInsets.all(4),
      decoration: isCover
          ? BoxDecoration(
              color: AppColors.lime200,
              borderRadius: BorderRadius.circular(16),
            )
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: imageSize,
            height: imageSize,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    File(file.path),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: AppColors.neutral200,
                      child: const Icon(Icons.broken_image_outlined),
                    ),
                  ),
                ),
                // Tombol hapus (bulat merah, pojok kanan atas).
                Positioned(
                  top: 4,
                  right: 4,
                  child: GestureDetector(
                    onTap: onRemove,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: const BoxDecoration(
                        color: AppColors.errorBase,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close,
                          size: 14, color: AppColors.textOnDark),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Ruang label setinggi 22px. Kosong untuk yang bukan cover, supaya
          // tinggi semua tile sama.
          SizedBox(
            height: 22,
            child: isCover
                ? Center(
                    child: Text(
                      'Cover',
                      style: AppTextStyles.label()
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

/// Pil pilihan untuk "Kondisi Produk". Terpilih = diisi hijau lime.
class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.lime : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppColors.lime : AppColors.textPrimary,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(), // efek tekan mengikuti bentuk pil
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            label,
            style: AppTextStyles.label().copyWith(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
