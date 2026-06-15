import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:csv/csv.dart';
import 'package:uuid/uuid.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:cloud_firestore/cloud_firestore.dart' as fs;
import 'package:shared_preferences/shared_preferences.dart';

import 'download_helper.dart'
    if (dart.library.html) 'download_helper_web.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_radius.dart';
import '../../../core/constants/app_shadows.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_snackbar.dart';
import '../../../data/models/user_model.dart';
import '../../../main.dart';

class ImportDataScreen extends ConsumerStatefulWidget {
  const ImportDataScreen({super.key});

  @override
  ConsumerState<ImportDataScreen> createState() => _ImportDataScreenState();
}

class _ImportDataScreenState extends ConsumerState<ImportDataScreen> {
  final _textController = TextEditingController();
  bool _isImporting = false;
  bool _showPasteArea = false;
  String _selectedFileName = '';
  String _selectedFileContent = '';
  
  // Progress tracking
  List<String> _logs = [];
  int _totalRows = 0;
  int _successCount = 0;
  int _errorCount = 0;
  double _progress = 0.0;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  // Generate and share CSV template
  Future<void> _handleDownloadTemplate() async {
    const csvContent = 'email,password,full_name,role,nim_nidn,prodi,institusi\n'
        'dosen.baru@absenku.com,password123,Dr. Budi Utomo,dosen,NIDN. 1985021201,Sistem Informasi,Universitas Nusa Bangsa\n'
        'mhs.baru@absenku.com,password123,Andi Saputra,mahasiswa,NIM. 2201010099,Sistem Informasi,Universitas Nusa Bangsa';

    try {
      if (kIsWeb) {
        downloadWebCsv(csvContent);
      } else {
        final directory = await getTemporaryDirectory();
        final file = File('${directory.path}/template_import.csv');
        await file.writeAsString(csvContent);
        await Share.shareXFiles([XFile(file.path)], text: 'Template Import Absenku');
      }
      if (mounted) {
        AppSnackbar.show(context, message: 'Template CSV siap diunduh/dibagikan.');
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.show(context, message: 'Gagal mengunduh template: $e', isError: true);
      }
    }
  }

  // Pick CSV File
  Future<void> _handlePickFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
        withData: true,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        setState(() {
          _selectedFileName = file.name;
        });

        String content = '';
        if (file.bytes != null) {
          content = utf8.decode(file.bytes!);
        } else if (file.path != null) {
          final fileHandle = File(file.path!);
          content = await fileHandle.readAsString();
        }

        setState(() {
          _selectedFileContent = content;
        });

        if (mounted) {
          AppSnackbar.show(context, message: 'File ${file.name} berhasil dimuat.');
        }
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.show(context, message: 'Gagal membaca file: $e', isError: true);
      }
    }
  }

  // Execute Import
  Future<void> _startImport(String csvData) async {
    if (csvData.trim().isEmpty) {
      AppSnackbar.show(context, message: 'Data CSV tidak boleh kosong', isError: true);
      return;
    }

    setState(() {
      _isImporting = true;
      _logs = ['Memulai proses impor data...', 'Menganalisis format CSV...'];
      _totalRows = 0;
      _successCount = 0;
      _errorCount = 0;
      _progress = 0.0;
    });

    try {
      // Parse CSV
      final rows = const CsvToListConverter().convert(csvData);
      if (rows.isEmpty || rows.length < 2) {
        throw Exception('Format CSV tidak valid atau tidak memiliki data.');
      }

      // Read Header & Find Column Indices
      final headers = rows[0].map((e) => e.toString().trim().toLowerCase()).toList();
      
      int emailIdx = headers.indexOf('email');
      int passwordIdx = headers.indexOf('password');
      int fullNameIdx = headers.firstWhere((h) => h == 'full_name' || h == 'fullname', orElse: () => 'full_name') == headers.firstWhere((h) => h == 'full_name' || h == 'fullname', orElse: () => '') ? headers.indexWhere((h) => h == 'full_name' || h == 'fullname') : -1;
      int roleIdx = headers.indexOf('role');
      int nimNidnIdx = headers.firstWhere((h) => h == 'nim_nidn' || h == 'nimnidn', orElse: () => 'nim_nidn') == headers.firstWhere((h) => h == 'nim_nidn' || h == 'nimnidn', orElse: () => '') ? headers.indexWhere((h) => h == 'nim_nidn' || h == 'nimnidn') : -1;
      int prodiIdx = headers.indexOf('prodi');
      int institusiIdx = headers.indexOf('institusi');

      // Validation
      if (emailIdx == -1 || passwordIdx == -1 || fullNameIdx == -1 || roleIdx == -1) {
        throw Exception('Header CSV wajib memiliki kolom: email, password, full_name, role.');
      }

      final dataRows = rows.sublist(1);
      setState(() {
        _totalRows = dataRows.length;
        _logs.add('Ditemukan $_totalRows baris data pengguna.');
      });

      String getVal(List<dynamic> row, int index, String defaultVal) {
        if (index >= 0 && index < row.length) {
          return row[index]?.toString().trim() ?? defaultVal;
        }
        return defaultVal;
      }

      for (int i = 0; i < dataRows.length; i++) {
        final row = dataRows[i];
        if (row.isEmpty || row.join().trim().isEmpty) {
          continue;
        }

        final email = getVal(row, emailIdx, '');
        final password = getVal(row, passwordIdx, '');
        final fullName = getVal(row, fullNameIdx, '');
        final roleVal = getVal(row, roleIdx, '').toLowerCase();
        final nimNidn = getVal(row, nimNidnIdx, '-');
        final prodi = getVal(row, prodiIdx, 'Teknik Informatika');
        final institusi = getVal(row, institusiIdx, 'Universitas Nusa Bangsa');

        final rowNum = i + 2; // CSV row number (1-based + 1 for header)

        setState(() {
          _logs.add('[$rowNum/$_totalRows] Memproses $email...');
        });

        if (email.isEmpty || password.isEmpty || fullName.isEmpty || roleVal.isEmpty) {
          setState(() {
            _errorCount++;
            _logs.add('[$rowNum/$_totalRows] Gagal: Data utama (email/pass/nama/role) kosong.');
            _progress = (i + 1) / _totalRows;
          });
          continue;
        }

        if (roleVal != 'dosen' && roleVal != 'mahasiswa') {
          setState(() {
            _errorCount++;
            _logs.add('[$rowNum/$_totalRows] Gagal: Role harus "dosen" atau "mahasiswa".');
            _progress = (i + 1) / _totalRows;
          });
          continue;
        }

        try {
          if (isOfflineMode) {
            // Offline import
            final uuid = const Uuid().v4();
            final user = UserModel(
              id: uuid,
              fullName: fullName,
              email: email,
              role: roleVal,
              nimNidn: nimNidn,
              prodi: prodi,
              institusi: institusi,
              avatarUrl: roleVal == 'dosen'
                  ? 'https://images.unsplash.com/photo-1472099645785-5658abf4ff4e?w=150'
                  : 'https://images.unsplash.com/photo-1539571696357-5a69c17a67c6?w=150',
            );
            final prefs = await SharedPreferences.getInstance();
            final importedProfilesJson = prefs.getStringList('offline_imported_profiles') ?? [];
            
            // Check duplicate email
            importedProfilesJson.removeWhere((p) {
              final existing = UserModel.fromJson(jsonDecode(p));
              return existing.email.toLowerCase() == email.toLowerCase();
            });

            importedProfilesJson.add(jsonEncode(user.toJson()));
            await prefs.setStringList('offline_imported_profiles', importedProfilesJson);
          } else {
            // Online Firebase register using secondary app
            final appName = 'TempImportApp_${DateTime.now().microsecondsSinceEpoch}';
            final tempApp = await Firebase.initializeApp(
              name: appName,
              options: Firebase.app().options,
            );
            
            try {
              final tempAuth = fb.FirebaseAuth.instanceFor(app: tempApp);
              final creds = await tempAuth.createUserWithEmailAndPassword(
                email: email,
                password: password,
              );
              final uid = creds.user!.uid;

              // Main Firestore profile creation
              await fs.FirebaseFirestore.instance.collection('profiles').doc(uid).set({
                'full_name': fullName,
                'email': email,
                'role': roleVal,
                'nim_nidn': nimNidn,
                'prodi': prodi,
                'institusi': institusi,
                'avatar_url': roleVal == 'dosen'
                    ? 'https://images.unsplash.com/photo-1472099645785-5658abf4ff4e?w=150'
                    : 'https://images.unsplash.com/photo-1539571696357-5a69c17a67c6?w=150',
              });

              await tempAuth.signOut();
            } finally {
              await tempApp.delete();
            }
          }

          setState(() {
            _successCount++;
            _logs.add('[$rowNum/$_totalRows] Berhasil diimpor.');
            _progress = (i + 1) / _totalRows;
          });
        } catch (e) {
          setState(() {
            _errorCount++;
            _logs.add('[$rowNum/$_totalRows] Gagal: $e');
            _progress = (i + 1) / _totalRows;
          });
        }
      }

      setState(() {
        _logs.add('=== Selesai ===');
        _logs.add('Total Berhasil: $_successCount');
        _logs.add('Total Gagal: $_errorCount');
      });

      if (mounted) {
        AppSnackbar.show(
          context,
          message: 'Proses Impor Selesai! ($_successCount berhasil, $_errorCount gagal)',
          isError: _errorCount > 0 && _successCount == 0,
        );
      }
    } catch (e) {
      setState(() {
        _logs.add('Kesalahan Sistem: $e');
      });
      if (mounted) {
        AppSnackbar.show(context, message: 'Terjadi kesalahan impor: $e', isError: true);
      }
    } finally {
      setState(() {
        _isImporting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Impor Data Pengguna'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Intro Card
              _buildIntroCard(),
              const SizedBox(height: AppSpacing.lg),

              // Template Download Card
              _buildTemplateCard(),
              const SizedBox(height: AppSpacing.lg),

              // Source Selector (File Upload vs Manual Paste)
              _buildSourceSelector(),
              const SizedBox(height: AppSpacing.lg),

              // Executing Logs / Progress (Only show when processing or logs exist)
              if (_logs.isNotEmpty) ...[
                _buildProgressConsole(),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Action button to start import
              AppButton(
                text: _isImporting ? 'Mengimpor Data...' : 'Mulai Impor CSV',
                isLoading: _isImporting,
                onPressed: () {
                  final csvData = _showPasteArea ? _textController.text : _selectedFileContent;
                  _startImport(csvData);
                },
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIntroCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.05),
        borderRadius: AppRadius.cardRadius,
        border: Border.all(color: AppColors.primary.withOpacity(0.1)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: AppColors.primary, size: 24),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fitur Impor Akun Massal',
                  style: AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'Anda dapat mengimpor data dosen dan mahasiswa sekaligus menggunakan file CSV. Akun akan didaftarkan ke sistem Autentikasi dan data profil akan disimpan di database.',
                  style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTemplateCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.cardRadius,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '1. Unduh Template CSV',
            style: AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Sesuaikan format kolom file CSV Anda dengan template yang kami sediakan untuk menghindari kegagalan pendaftaran.',
            style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: const SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text(
                'email,password,full_name,role,nim_nidn,prodi,institusi',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            icon: const Icon(Icons.download, size: 16),
            label: const Text('Unduh Template CSV'),
            onPressed: _handleDownloadTemplate,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 40),
              side: const BorderSide(color: AppColors.primary),
              foregroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSourceSelector() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.cardRadius,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '2. Sumber Data CSV',
            style: AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Center(child: Text('Pilih File CSV')),
                  selected: !_showPasteArea,
                  selectedColor: AppColors.primary.withOpacity(0.1),
                  labelStyle: TextStyle(
                    color: !_showPasteArea ? AppColors.primary : AppColors.textSecondary,
                    fontWeight: !_showPasteArea ? FontWeight.bold : FontWeight.normal,
                  ),
                  onSelected: (val) {
                    setState(() => _showPasteArea = false);
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: ChoiceChip(
                  label: const Center(child: Text('Paste Teks CSV')),
                  selected: _showPasteArea,
                  selectedColor: AppColors.primary.withOpacity(0.1),
                  labelStyle: TextStyle(
                    color: _showPasteArea ? AppColors.primary : AppColors.textSecondary,
                    fontWeight: _showPasteArea ? FontWeight.bold : FontWeight.normal,
                  ),
                  onSelected: (val) {
                    setState(() => _showPasteArea = true);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (!_showPasteArea) ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.description_outlined, color: AppColors.textSecondary),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      _selectedFileName.isEmpty
                          ? 'Belum ada file CSV terpilih'
                          : _selectedFileName,
                      style: AppTypography.bodyMedium.copyWith(
                        color: _selectedFileName.isEmpty ? AppColors.textSecondary : AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: _isImporting ? null : _handlePickFile,
                    child: const Text('Pilih File'),
                  ),
                ],
              ),
            ),
          ] else ...[
            TextField(
              controller: _textController,
              maxLines: 6,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              decoration: InputDecoration(
                hintText: 'email,password,full_name,role,nim_nidn,prodi,institusi\n...',
                hintStyle: TextStyle(color: AppColors.textDisabled),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                contentPadding: const EdgeInsets.all(AppSpacing.md),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildProgressConsole() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E), // Dark terminal style
        borderRadius: AppRadius.cardRadius,
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'LOG IMPOR DATA',
                style: AppTypography.caption.copyWith(
                  color: Colors.grey[400],
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
              Text(
                '${(_progress * 100).toStringAsFixed(0)}%',
                style: AppTypography.label.copyWith(
                  color: AppColors.secondary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          // Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: _progress,
              backgroundColor: Colors.grey[800],
              color: AppColors.secondary,
              minHeight: 6,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // Scrollable Console logs
          Container(
            height: 180,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: const Color(0xFF151515),
              borderRadius: BorderRadius.circular(4),
            ),
            child: ListView.builder(
              itemCount: _logs.length,
              itemBuilder: (context, index) {
                final log = _logs[index];
                Color textColor = Colors.white70;
                if (log.contains('Berhasil') || log.contains('Total Berhasil:')) {
                  textColor = Colors.greenAccent;
                } else if (log.contains('Gagal') || log.contains('Kesalahan') || log.contains('Total Gagal:')) {
                  textColor = Colors.redAccent;
                } else if (log.contains('=== Selesai ===')) {
                  textColor = AppColors.secondary;
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    log,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: textColor,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

