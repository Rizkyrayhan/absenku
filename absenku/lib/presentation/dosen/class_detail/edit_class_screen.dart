import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_radius.dart';
import '../../../core/constants/app_shadows.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_text_field.dart';
import '../../shared/widgets/app_snackbar.dart';
import '../../../core/utils/gps_helper.dart';
import '../../providers/state_providers.dart';
import '../../../data/models/class_model.dart';

class EditClassScreen extends ConsumerStatefulWidget {
  final ClassModel classModel;
  const EditClassScreen({super.key, required this.classModel});

  @override
  ConsumerState<EditClassScreen> createState() => _EditClassScreenState();
}

class _EditClassScreenState extends ConsumerState<EditClassScreen> {
  final _namaMatkulController = TextEditingController();
  final _kodeKelasController = TextEditingController();
  final _passwordController = TextEditingController();
  final _wifiIpController = TextEditingController();
  
  late DateTime _tanggal;
  late TimeOfDay _jamMulai;
  late TimeOfDay _jamSelesai;
  int _radiusGps = 100;
  bool _obscurePassword = true;
  double? _latitude;
  double? _longitude;
  bool _isFetchingLocation = false;
  bool _useWifi = false;

  @override
  void initState() {
    super.initState();
    _namaMatkulController.text = widget.classModel.namaMatkul;
    _kodeKelasController.text = widget.classModel.kodeKelas;
    _passwordController.text = widget.classModel.passwordHash;
    _wifiIpController.text = widget.classModel.wifiIp ?? '';
    _useWifi = widget.classModel.useWifi;
    
    _tanggal = widget.classModel.tanggal;
    
    // Parse time
    try {
      final mParts = widget.classModel.jamMulai.split(':');
      _jamMulai = TimeOfDay(hour: int.parse(mParts[0]), minute: int.parse(mParts[1]));
    } catch (_) {
      _jamMulai = const TimeOfDay(hour: 8, minute: 0);
    }
    
    try {
      final sParts = widget.classModel.jamSelesai.split(':');
      _jamSelesai = TimeOfDay(hour: int.parse(sParts[0]), minute: int.parse(sParts[1]));
    } catch (_) {
      _jamSelesai = const TimeOfDay(hour: 9, minute: 40);
    }
    
    _radiusGps = widget.classModel.radiusGps;
    _latitude = widget.classModel.latitude;
    _longitude = widget.classModel.longitude;
    
    if (_latitude == null || _longitude == null) {
      _fetchCurrentLocation();
    }
  }

  @override
  void dispose() {
    _namaMatkulController.dispose();
    _kodeKelasController.dispose();
    _passwordController.dispose();
    _wifiIpController.dispose();
    super.dispose();
  }

  Future<void> _fetchCurrentLocation() async {
    setState(() {
      _isFetchingLocation = true;
    });

    final pos = await GpsHelper.getCurrentLocation();
    
    if (mounted) {
      setState(() {
        _isFetchingLocation = false;
        if (pos != null) {
          _latitude = pos.latitude;
          _longitude = pos.longitude;
        } else {
          // Default fallbacks (e.g. Jakarta office)
          _latitude = -6.200000;
          _longitude = 106.816666;
        }
      });
    }
  }

  void _handleSubmit() async {
    if (_namaMatkulController.text.trim().isEmpty) {
      AppSnackbar.show(
        context,
        message: 'Nama mata kuliah tidak boleh kosong',
        isError: true,
      );
      return;
    }

    final kodeKelas = _kodeKelasController.text.trim().toUpperCase();
    if (kodeKelas.isEmpty) {
      AppSnackbar.show(
        context,
        message: 'Kode kelas tidak boleh kosong',
        isError: true,
      );
      return;
    }

    final pwd = _passwordController.text;
    if (pwd.isNotEmpty && pwd.length != 6) {
      AppSnackbar.show(
        context,
        message: 'Password kelas harus 6 karakter/digit',
        isError: true,
      );
      return;
    }

    if (_latitude == null || _longitude == null) {
      AppSnackbar.show(
        context,
        message: 'Sedang mendapatkan lokasi GPS Anda...',
        isError: true,
      );
      await _fetchCurrentLocation();
      if (_latitude == null || _longitude == null) return;
    }

    String formatTime(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

    final updatedClass = await ref.read(classProvider.notifier).updateClass(
      id: widget.classModel.id,
      namaMatkul: _namaMatkulController.text.trim(),
      kodeKelas: kodeKelas,
      jamMulai: formatTime(_jamMulai),
      jamSelesai: formatTime(_jamSelesai),
      password: _passwordController.text,
      radiusGps: _radiusGps,
      latitude: _latitude!,
      longitude: _longitude!,
      wifiIp: _useWifi && _wifiIpController.text.trim().isNotEmpty ? _wifiIpController.text.trim() : null,
      useWifi: _useWifi,
    );

    if (mounted) {
      if (updatedClass != null) {
        AppSnackbar.show(
          context,
          message: 'Berhasil mengedit kelas',
        );
        context.pop();
      } else {
        final classState = ref.read(classProvider);
        AppSnackbar.show(
          context,
          message: classState.errorMessage ?? 'Gagal mengedit kelas',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final classState = ref.watch(classProvider);
    final formattedDate = DateFormat('dd MMM yyyy').format(_tanggal);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Kelas'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(
          left: AppSpacing.screenPadding,
          right: AppSpacing.screenPadding,
          top: AppSpacing.lg,
          bottom: 120, // Spacer for fixed bottom button
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Nama Mata Kuliah
            AppTextField(
              label: 'Nama Mata Kuliah',
              controller: _namaMatkulController,
              hint: 'Contoh: Algoritma & Pemrograman',
            ),
            const SizedBox(height: AppSpacing.lg),

            // Kode Kelas
            AppTextField(
              label: 'Kode Kelas',
              controller: _kodeKelasController,
              hint: 'Contoh: IF-301 (Maksimal 10 karakter)',
              textCapitalization: TextCapitalization.characters,
            ),
            const SizedBox(height: AppSpacing.lg),

            // Tanggal
            Text(
              'Tanggal Perkuliahan',
              style: AppTypography.label.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.xs),
            InkWell(
              onTap: () async {
                final selectedDate = await showDatePicker(
                  context: context,
                  initialDate: _tanggal,
                  firstDate: DateTime.now().subtract(const Duration(days: 7)),
                  lastDate: DateTime.now().add(const Duration(days: 30)),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: const ColorScheme.light(
                          primary: AppColors.primary,
                        ),
                      ),
                      child: child!,
                    );
                  },
                );
                if (selectedDate != null) {
                  setState(() {
                    _tanggal = selectedDate;
                  });
                }
              },
              borderRadius: AppRadius.inputRadius,
              child: Container(
                height: 56,
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: AppRadius.inputRadius,
                ),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      formattedDate,
                      style: AppTypography.bodyMedium,
                    ),
                    const Icon(Icons.calendar_month, color: AppColors.textSecondary),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Waktu Mulai & Selesai
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Waktu Mulai',
                        style: AppTypography.label.copyWith(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      InkWell(
                        onTap: () async {
                          final selectedTime = await showTimePicker(
                            context: context,
                            initialTime: _jamMulai,
                          );
                          if (selectedTime != null) {
                            setState(() {
                              _jamMulai = selectedTime;
                            });
                          }
                        },
                        borderRadius: AppRadius.inputRadius,
                        child: Container(
                          height: 56,
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.border),
                            borderRadius: AppRadius.inputRadius,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            _jamMulai.format(context),
                            style: AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Waktu Selesai',
                        style: AppTypography.label.copyWith(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      InkWell(
                        onTap: () async {
                          final selectedTime = await showTimePicker(
                            context: context,
                            initialTime: _jamSelesai,
                          );
                          if (selectedTime != null) {
                            setState(() {
                              _jamSelesai = selectedTime;
                            });
                          }
                        },
                        borderRadius: AppRadius.inputRadius,
                        child: Container(
                          height: 56,
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.border),
                            borderRadius: AppRadius.inputRadius,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            _jamSelesai.format(context),
                            style: AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            // Password Sesi
            AppTextField(
              label: 'Password Kelas (Opsional)',
              controller: _passwordController,
              hint: 'Masukkan password',
              obscureText: _obscurePassword,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility : Icons.visibility_off,
                  color: AppColors.textSecondary,
                  size: 20,
                ),
                onPressed: () {
                  setState(() {
                    _obscurePassword = !_obscurePassword;
                  });
                },
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Toggle Gunakan Wi-Fi
            SwitchListTile(
              title: Text(
                'Wajibkan Koneksi Wi-Fi Kampus',
                style: AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                'Mahasiswa harus terhubung ke Wi-Fi kampus untuk absensi',
                style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
              ),
              value: _useWifi,
              activeColor: AppColors.primary,
              contentPadding: EdgeInsets.zero,
              onChanged: (val) {
                setState(() {
                  _useWifi = val;
                });
              },
            ),
            const SizedBox(height: AppSpacing.md),
            if (_useWifi) ...[
              AppTextField(
                label: 'Wi-Fi IP Subnet (Opsional)',
                controller: _wifiIpController,
                hint: 'Contoh: 192.168.1 (Gunakan IP Network Wifi)',
              ),
              const SizedBox(height: AppSpacing.lg),
            ],

            // GPS Radius Slider
            const Divider(),
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.location_on, color: AppColors.primary, size: 20),
                    const SizedBox(width: 4),
                    Text(
                      'Radius Presensi GPS',
                      style: AppTypography.label.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
                Text(
                  '${_radiusGps}m',
                  style: AppTypography.h3.copyWith(color: AppColors.primary),
                ),
              ],
            ),
            Slider(
              value: _radiusGps.toDouble(),
              min: 50,
              max: 500,
              divisions: 9,
              activeColor: AppColors.secondary,
              inactiveColor: AppColors.border,
              onChanged: (val) {
                setState(() {
                  _radiusGps = val.toInt();
                });
              },
            ),
            const SizedBox(height: AppSpacing.xs),

            // Maps Placeholder
            Container(
              height: 128,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: AppRadius.cardRadius,
                border: Border.all(color: AppColors.border),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: Container(
                      color: AppColors.background,
                      child: Center(
                        child: Icon(
                          Icons.map_outlined,
                          size: 48,
                          color: AppColors.textDisabled.withOpacity(0.5),
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.secondary.withOpacity(0.15),
                      border: Border.all(color: AppColors.secondary.withOpacity(0.3)),
                    ),
                    child: const Icon(
                      Icons.my_location,
                      color: AppColors.secondary,
                    ),
                  ),
                  if (_isFetchingLocation)
                    Container(
                      color: Colors.white70,
                      child: const Center(
                        child: CircularProgressIndicator(),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              _latitude != null 
                  ? 'Lokasi terdeteksi: ${_latitude!.toStringAsFixed(6)}, ${_longitude!.toStringAsFixed(6)}'
                  : 'Mendeteksi lokasi Anda saat ini...',
              textAlign: TextAlign.center,
              style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
      bottomSheet: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        decoration: BoxDecoration(
          color: AppColors.surface,
          boxShadow: AppShadows.card,
          border: const Border(top: BorderSide(color: AppColors.border)),
        ),
        child: AppButton(
          text: 'Simpan Perubahan',
          isLoading: classState.isLoading,
          onPressed: _handleSubmit,
        ),
      ),
    );
  }
}
