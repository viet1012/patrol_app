import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:chuphinh/core/api/api_conflict_exception.dart';
import 'package:chuphinh/core/api/hse_master_service.dart';
import 'package:chuphinh/core/api/patrol_report_api.dart';
import 'package:chuphinh/core/api/replace_image_api.dart';
import 'package:chuphinh/shared/widgets/common_searchable_dropdown.dart';
import 'package:chuphinh/shared/widgets/common_ui_helper.dart';
import 'package:chuphinh/core/models/patrol_group.dart';
import 'package:chuphinh/core/models/patrol_report_model.dart';
import 'package:chuphinh/features/patrol/recheck/recheck_detail_page.dart';
import 'package:chuphinh/features/patrol/redo/redo_detail_page.dart';
import 'package:chuphinh/core/i18n/translator.dart';
import 'package:chuphinh/shared/animations/ambient_loop.dart';
import 'package:chuphinh/shared/widgets/glass_action_button.dart';
import 'package:chuphinh/features/patrol/common/after_camera_box.dart';
import 'package:chuphinh/features/patrol/common/replaceable_image_item.dart';

class AfterReportScreen extends StatefulWidget {
  final String accountCode;

  final int? id; // bắt buộc
  final String? qrCode; // có thể null
  final PatrolGroup patrolGroup;

  const AfterReportScreen({
    super.key,
    required this.accountCode,
    this.id,
    this.qrCode,
    required this.patrolGroup,
  });

  @override
  State<AfterReportScreen> createState() => _AfterReportScreenState();
}

class _AfterReportScreenState extends State<AfterReportScreen>
    with AmbientLoopStateMixin {
  final GlobalKey<AfterCameraBoxState> _cameraKey =
      GlobalKey<AfterCameraBoxState>();

  final TextEditingController _commentAfStatusCtrl = TextEditingController();
  final TextEditingController _msnvCtrl = TextEditingController();
  String? _employeeName;

  // ✅ PIC dropdown
  String? _currentPIC; // readonly
  String? _selectedAssignPIC; // dropdown

  static const String emptyLabel = '';
  Future<List<String>>? _futurePics;
  String? _selectedPIC; // UI selected

  PatrolReportModel? _report;
  bool _loading = true;
  bool _submitting = false;
  bool _errorDialogScheduled = false;
  int _loadGeneration = 0;

  /// Vệt sáng chạy trên nút SEND. Trước đây là `AnimationController.repeat()`
  /// chạy suốt từ initState: cả màn (kèm camera) bị vẽ lại 60fps kể cả khi
  /// nút chưa hiện. [AmbientLoop] chỉ chạy khi nút SEND đang hiển thị.
  late final AmbientLoop _sendGlowController = ambientLoop(
    const Duration(seconds: 2),
  );

  String? _error;

  String? patrolUser;

  String get _lookupKey {
    final q = widget.qrCode?.trim();
    if (q != null && q.isNotEmpty) return q;
    return widget.id?.toString() ?? 'NO_ID';
  }

  ////////////////////////////////////////////////////////////
  /// ONLY CURRENT PIC CAN ASSIGN
  ////////////////////////////////////////////////////////////
  bool get canAssign {
    final loginUser = '${widget.accountCode}_${_employeeName ?? ''}'
        .trim()
        .toLowerCase();

    final currentPic = (_currentPIC ?? '').trim().toLowerCase();

    return loginUser == currentPic;
  }

  String? get _employeeUser {
    final code = _msnvCtrl.text.trim();
    final name = _employeeName?.trim();

    if (code.isEmpty) {
      return null;
    }

    if (name == null || name.isEmpty || name.toLowerCase() == 'null') {
      return null;
    }

    return '${code}_$name';
  }

  List<Uint8List> get _cameraImages {
    return _cameraKey.currentState?.images ?? const <Uint8List>[];
  }

  DateTime? _selectedDueDate;

  Future<void> _loadReport() async {
    if (!mounted) return;

    final generation = ++_loadGeneration;

    setState(() {
      _loading = true;
      _error = null;
      _errorDialogScheduled = false;
    });

    try {
      final q = widget.qrCode?.trim();

      final list = await PatrolReportApi.fetchReports(
        qrKey: q != null && q.isNotEmpty ? q : null,
        id: q == null || q.isEmpty ? widget.id : null,
      );

      if (!mounted || generation != _loadGeneration) return;

      if (list.isEmpty) {
        setState(() {
          _error = 'Không tìm thấy report cho key=$_lookupKey';
          _loading = false;
        });

        return;
      }

      final picked = widget.id != null
          ? list.firstWhere((e) => e.id == widget.id, orElse: () => list.first)
          : list.first;

      final rawPic = picked.pic?.trim();

      final assignUser = picked.atAssign?.trim();

      final currentPic = rawPic == null || rawPic.isEmpty ? emptyLabel : rawPic;

      final assignPic = assignUser == null || assignUser.isEmpty
          ? emptyLabel
          : assignUser;

      _commentAfStatusCtrl.text = picked.atComment ?? '';

      patrolUser = picked.atPic;

      if (!mounted || generation != _loadGeneration) return;

      setState(() {
        _report = picked;

        _currentPIC = currentPic;
        _selectedPIC = currentPic;
        _selectedAssignPIC = assignPic;

        // Nên fallback về dueDate nếu chưa từng revise.
        _selectedDueDate = picked.dueDateUpdatedAt ?? picked.dueDate;

        _futurePics = findPicsByPlantFromApi(picked.plant);

        _loading = false;
      });

      _routeByAfStatus(picked);
    } catch (e, stackTrace) {
      debugPrint('[LOAD REPORT ERROR] $e');

      debugPrintStack(stackTrace: stackTrace);

      if (!mounted || generation != _loadGeneration) return;

      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _submitAfterReport(PatrolReportModel report) async {
    if (_submitting) {
      return;
    }

    final reportId = report.id;

    if (reportId == null) {
      _showSnackBar('Report ID không hợp lệ.', Colors.redAccent);
      return;
    }

    final comment = _commentAfStatusCtrl.text.trim();

    if (comment.isEmpty) {
      _showSnackBar('Please enter comment before saving.', Colors.orange);
      return;
    }

    final employeeUser = _employeeUser;

    if (employeeUser == null) {
      _showSnackBar('Không tìm thấy thông tin nhân viên.', Colors.orange);
      return;
    }

    final images = List<Uint8List>.from(_cameraImages);

    if (images.isEmpty) {
      _showSnackBar('Please take or upload at least one image.', Colors.orange);
      return;
    }

    setState(() {
      _submitting = true;
    });

    bool loadingVisible = false;
    bool success = false;

    try {
      showLoading(context);
      loadingVisible = true;

      await updateAfterReportApi(
        reportId: reportId,
        atPic: employeeUser,
        comment: comment,
        images: images,
      );

      if (!mounted) return;

      if (loadingVisible) {
        hideLoading(context);
        loadingVisible = false;
      }

      if (!mounted) return;

      success = true;

      // API OK -> BACK NGAY
      Navigator.of(context).pop(true);
    } catch (e, stackTrace) {
      debugPrint('[UPDATE AFTER ERROR] $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      if (loadingVisible) {
        hideLoading(context);
        loadingVisible = false;
      }

      if (!mounted) return;

      if (e is ApiConflictException) {
        _showSnackBar(e.message, Colors.orange);
      } else {
        _showSnackBar('Server error: $e', Colors.redAccent);
      }
    } finally {
      // Chỉ unlock nếu submit thất bại.
      // Thành công thì page đã pop rồi.
      if (!success && mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();

    _msnvCtrl.text = widget.accountCode;

    fetchEmployeeName(widget.accountCode);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _loadReport();
    });
  }

  @override
  void dispose() {
    _loadGeneration++;

    _commentAfStatusCtrl.dispose();
    _msnvCtrl.dispose();

    super.dispose();
  }

  bool _redirected = false;

  void _routeByAfStatus(PatrolReportModel r) {
    if (_redirected) return;

    final st = (r.atStatus ?? '').trim();
    if (st.isEmpty || st == 'Doing') return;

    if (st != 'Pro_Done' && st != 'Redo') return;

    _redirected = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (st == 'Pro_Done') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => RecheckDetailPage(
              accountCode: widget.accountCode,
              report: r,
              patrolGroup: widget.patrolGroup,
              qrCode: widget.qrCode,
            ),
          ),
        );
      } else if (st == 'Redo') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => RedoDetailPage(
              accountCode: widget.accountCode,
              report: r,
              patrolGroup: widget.patrolGroup,
              qrCode: widget.qrCode,
            ),
          ),
        );
      }
    });
  }

  static Future<List<String>> findPicsByPlantFromApi(String plant) async {
    debugPrint('🔍 Fetch reports for plant = [$plant]');

    final reports = await PatrolReportApi.fetchReports(plant: plant);
    debugPrint('📦 Total reports: ${reports.length}');

    final Set<String> uniquePics = {};
    final List<String> pics = [];

    for (final r in reports) {
      final rawPic = r.pic?.trim();
      final pic = (rawPic == null || rawPic.isEmpty) ? emptyLabel : rawPic;

      if (uniquePics.add(pic)) {
        pics.add(pic);
      }
    }

    debugPrint('🎯 Unique PIC count: ${pics.length}');
    debugPrint('📋 PIC LIST: $pics');
    return pics;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Color(0xFF121826),
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      if (!_errorDialogScheduled) {
        _errorDialogScheduled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          CommonUI.showGoHomeDialog(context: context, message: 'No value');
        });
      }

      return const Center(child: CircularProgressIndicator());
    }

    final report = _report!; //  dùng report thay widget.report
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 4,
        // 👈 kéo sát về leading
        leading: GlassActionButton(
          icon: Icons.arrow_back_rounded,
          onTap: () {
            final hasQr = (widget.qrCode ?? '').trim().isNotEmpty;
            if (hasQr) {
              context.go('/home');
            } else {
              Navigator.pop(context, true);
            }
          },
        ),
        backgroundColor: const Color(0xFF121826),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              children: [
                Text(
                  'Patrol After',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                Text(
                  report.plant,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
            Text(
              widget.id == null
                  ? 'QR: ${widget.qrCode ?? "-"}'
                  : 'ID: ${widget.id}',
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
      body: Container(
        height: MediaQuery.of(context).size.height,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF121826), Color(0xFF1F2937), Color(0xFF374151)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // ===== THÔNG TIN CHÍNH (Group, Area, Fac, Machine) =====
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildInfoCard(
                          icon: Icons.groups_rounded,
                          label: "group".tr(context),
                          value: report.grp,
                          color: Colors.blue.shade400,
                        ),
                        const SizedBox(height: 8),
                        _buildInfoCard(
                          icon: Icons.location_on_rounded,
                          label: "area".tr(context),
                          value: report.area,
                          color: Colors.orange.shade400,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildInfoCard(
                          icon: Icons.business_rounded,
                          label: "fac".tr(context),
                          value: report.division,
                          color: Colors.purple.shade400,
                        ),
                        const SizedBox(height: 8),

                        _buildInfoCard(
                          icon: Icons.precision_manufacturing_rounded,
                          label: "machine".tr(context),
                          value: report.machine,
                          color: Colors.teal.shade400,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch, // ⭐ QUAN TRỌNG
                  children: [
                    Expanded(
                      child: _buildSectionCard(
                        title: 'Comment',
                        content: report.comment,
                        icon: Icons.comment_rounded,
                        accentColor: Colors.amber.shade600,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildSectionCard(
                        title: 'Countermeasure',
                        content: report.countermeasure,
                        icon: Icons.handyman_rounded,
                        accentColor: Colors.green.shade600,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              const SizedBox(height: 8),
              IntrinsicHeight(
                child: Column(
                  children: [
                    ////////////////////////////////////////////////////////////
                    /// DEADLINE + RISK
                    ////////////////////////////////////////////////////////////
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildInfoCard(
                            icon: Icons.event_rounded,
                            label: "Deadline",
                            value: formatDateTime(report.dueDate),
                            color: Colors.orangeAccent,
                          ),
                        ),

                        const SizedBox(width: 8),

                        Expanded(
                          child: _buildRiskCard(
                            icon: Icons.warning_amber_rounded,
                            label: "label_risk".tr(context),
                            value: report.riskTotal,
                            color:
                                (report.riskTotal == "V" ||
                                    report.riskTotal == "IV")
                                ? Colors.red
                                : Colors.white70,
                            riskTotal: true,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    ////////////////////////////////////////////////////////////
                    /// UPDATE DUE DATE + COUNT
                    ////////////////////////////////////////////////////////////
                    Row(
                      children: [
                        Expanded(flex: 1, child: _buildDueDateUpdateBox()),

                        const SizedBox(width: 8),

                        Expanded(child: _buildDueDateUpdateCountBox(report)),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              IntrinsicHeight(
                child: _buildInfoCard(
                  icon: Icons.groups_rounded,
                  label: "Patrol User",
                  color: Colors.white70,
                  value: report.patrol_user!,
                ),
              ),

              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    ////////////////////////////////////////////////////////////
                    /// PIC LABEL
                    ////////////////////////////////////////////////////////////
                    const SizedBox(
                      width: 30,
                      child: Text(
                        'PIC',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    ////////////////////////////////////////////////////////////
                    /// CURRENT PIC VALUE
                    ////////////////////////////////////////////////////////////
                    Flexible(flex: 2, child: _buildPicDropdown()),
                    const SizedBox(width: 8),

                    ////////////////////////////////////////////////////////////
                    /// ASSIGN LABEL
                    ////////////////////////////////////////////////////////////
                    const Text(
                      'Assign To',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),

                    const SizedBox(width: 8),

                    ////////////////////////////////////////////////////////////
                    /// DROPDOWN
                    ////////////////////////////////////////////////////////////
                    Flexible(flex: 2, child: _buildAssignDropdown()),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: _sectionInlineEdit('Comment', _commentAfStatusCtrl),
                  ),

                  // Chỉ nút lưu rebuild khi gõ, không rebuild cả màn.
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _commentAfStatusCtrl,
                    builder: (context, value, _) {
                      if (value.text.trim().isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return GlassActionButton(
                        icon: Icons.browser_updated,
                        onTap: _onSaveUpdateAfStatus,
                        backgroundColor: Colors.lightBlue,
                      );
                    },
                  ),
                ],
              ),

              const SizedBox(height: 12),
              _buildImageGrid(report.imageNames, report),
              const SizedBox(height: 8),
              _buildRetakeSection(report),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start, // 👈 quan trọng
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 4),

          // 👇 CHO PHÉP XUỐNG DÒNG
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              softWrap: true,
              maxLines: null, // 👈 không giới hạn dòng
              overflow: TextOverflow.visible,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String formatDateTime(DateTime? dt) {
    if (dt == null) return '-';

    // tuỳ bạn muốn format kiểu nào
    return '${dt.day.toString().padLeft(2, '0')}/'
        '${dt.month.toString().padLeft(2, '0')}/'
        '${dt.year} ';
  }

  Widget _buildRiskCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    bool riskTotal = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value.trim().isEmpty ? '-' : value.trim(),
            style: TextStyle(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required String content,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08), // mờ nhẹ hơn một chút
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withValues(alpha: 0.25), width: 1),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min, // ⭐
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              content.isEmpty ? '-' : content,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageGrid(List<String> images, PatrolReportModel patrolReport) {
    // ===== CASE 1: chỉ có 1 ảnh → căn giữa =====
    if (images.length == 1) {
      return SizedBox(
        height: 320,
        child: Center(
          child: SizedBox(
            width: 320,
            child: ReplaceableImageItem(
              imageName: images.first,
              report: patrolReport,
              patrolGroup: widget.patrolGroup,
              plant: patrolReport.plant,
              onReplaced: (newImage) {
                setState(() {
                  images[0] = newImage;
                });
              },
            ),
          ),
        ),
      );
    }

    // ===== CASE 2: nhiều ảnh → scroll ngang =====
    return SizedBox(
      height: 320,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: images.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          return SizedBox(
            width: 320,
            child: ReplaceableImageItem(
              imageName: images[index],
              report: patrolReport,
              patrolGroup: widget.patrolGroup,
              plant: patrolReport.plant,
              onReplaced: (newImage) {
                setState(() {
                  images[index] = newImage;
                });
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildThumbPreview() {
    if (_cameraKey.currentState == null ||
        _cameraKey.currentState!.images.isEmpty) {
      return const SizedBox();
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _cameraKey.currentState!.images.asMap().entries.map((entry) {
          final idx = entry.key;
          final img = entry.value;

          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(
                    img,
                    width: 56,
                    height: 56,
                    // Decode theo kích thước hiển thị (~3x), không giữ ảnh gốc.
                    cacheWidth: 168,
                    fit: BoxFit.cover,
                  ),
                ),

                /// ❌ REMOVE
                Positioned(
                  top: -4,
                  right: -4,
                  child: GestureDetector(
                    onTap: () {
                      _cameraKey.currentState?.removeImage(idx);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildAssignDropdown() {
    return FutureBuilder<List<String>>(
      future: _futurePics,
      builder: (context, snapshot) {
        ////////////////////////////////////////////////////////////
        /// LOADING
        ////////////////////////////////////////////////////////////
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 48,
            child: Center(child: CircularProgressIndicator()),
          );
        }

        ////////////////////////////////////////////////////////////
        /// ERROR
        ////////////////////////////////////////////////////////////
        if (snapshot.hasError) {
          return const Text(
            'Load PIC failed',
            style: TextStyle(color: Colors.redAccent),
          );
        }

        ////////////////////////////////////////////////////////////
        /// DATA
        ////////////////////////////////////////////////////////////
        final picList = snapshot.data ?? const <String>[];

        final items = <String>{emptyLabel, ...picList}.toList();
        return CommonSearchableDropdown(
          label: "Assign PIC",
          selectedValue: _selectedAssignPIC,
          items: items,
          isRequired: false,
          allowAddNew: false,
          ////////////////////////////////////////////////////////////
          /// CHANGE
          ////////////////////////////////////////////////////////////
          onChanged: (v) async {
            if (v == null || v == _selectedAssignPIC) {
              return;
            }

            final prev = _selectedAssignPIC;

            ////////////////////////////////////////////////////////////
            /// UPDATE UI FIRST
            ////////////////////////////////////////////////////////////
            setState(() {
              _selectedAssignPIC = v;
            });

            ////////////////////////////////////////////////////////////
            /// CONFIRM
            ////////////////////////////////////////////////////////////
            final ok = await CommonUI.showGlassConfirm(
              context: context,
              icon: Icons.assignment_ind_rounded,
              iconColor: Colors.orangeAccent,
              title: "Confirm assignment",
              message: 'Assign report to "$v" ?',
              cancelText: "Cancel",
              confirmText: "Assign",
              confirmColor: const Color(0xFF22C55E),
            );

            ////////////////////////////////////////////////////////////
            /// CANCEL
            ////////////////////////////////////////////////////////////
            if (!ok) {
              setState(() {
                _selectedAssignPIC = prev;
              });
              return;
            }

            ////////////////////////////////////////////////////////////
            /// SAVE
            ////////////////////////////////////////////////////////////
            await _onSaveAssign();
          },
        );
      },
    );
  }

  Widget _buildPicDropdown() {
    return FutureBuilder<List<String>>(
      future: _futurePics,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 48,
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return const Text(
            'Load PIC failed',
            style: TextStyle(color: Colors.redAccent),
          );
        }

        final picList = snapshot.data ?? const <String>[];
        final items = <String>{emptyLabel, ...picList}.toList();
        return CommonSearchableDropdown(
          label: "PIC",
          selectedValue: _selectedPIC,
          items: items,
          isRequired: true,
          onChanged: (v) async {
            if (v == null || v == _selectedPIC) return;

            final prev = _selectedPIC;

            // cập nhật UI trước để user thấy họ vừa chọn gì
            setState(() => _selectedPIC = v);

            final ok = await CommonUI.showGlassConfirm(
              context: context,
              icon: Icons.help_outline_rounded,
              iconColor: Colors.orangeAccent,
              title: "Confirm update",
              message: 'Update PIC to "$v" ?',
              cancelText: "Cancel",
              confirmText: "Update",
              confirmColor: const Color(0xFF22C55E),
            );

            if (!ok) {
              // ❌ user cancel -> revert lại giá trị cũ
              setState(() => _selectedPIC = prev);
              return;
            }

            // ✅ user confirm -> gọi save
            await _onSavePic();
          },
        );
      },
    );
  }

  Widget _buildDueDateUpdateCountBox(PatrolReportModel report) {
    final count = report.dueDateUpdateCount ?? 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.orangeAccent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.history_rounded,
            color: Colors.orangeAccent,
            size: 18,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '$count Revisions',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDueDateUpdateBox() {
    final text = _selectedDueDate == null
        ? '--'
        : formatDateTime(_selectedDueDate);

    return InkWell(
      onTap: _pickAndConfirmDueDate,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Revise Deadline',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    text,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),

            ////////////////////////////////////////////////////
            /// ACTION
            ////////////////////////////////////////////////////
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white70.withValues(alpha: .15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.edit_calendar_rounded,
                    size: 16,
                    color: Colors.white70,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'Select',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onSaveUpdateAfStatus() async {
    final employeeUser = _employeeUser;

    if (employeeUser == null) {
      _showSnackBar('Không tìm thấy thông tin nhân viên.', Colors.orange);

      return;
    }

    try {
      await updateReportApi(
        id: _report!.id!,
        atComment: _commentAfStatusCtrl.text.trim(),
        atUser: employeeUser,
        atStatus: 'Doing',
      );

      if (!mounted) return;

      Navigator.of(context).pop(true);
    } catch (e, stackTrace) {
      debugPrint('[UPDATE AF STATUS ERROR] $e');

      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      CommonUI.showWarning(
        context: context,
        title: 'Update Failed',
        message:
            'Unable to update the report.\n'
            'Please check your connection or try again.',
      );
    }
  }

  Widget _sectionInlineEdit(String title, TextEditingController ctrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            SizedBox(width: 16),
            if (patrolUser != null && patrolUser!.trim().isNotEmpty)
              Text(
                patrolUser!,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          maxLines: 6,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Enter $title',
            hintStyle: TextStyle(color: Colors.white38),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
          ),
          // Nút lưu tự hiện/ẩn qua ValueListenableBuilder trên controller.
        ),
      ],
    );
  }

  Widget _buildRetakeSection(PatrolReportModel report) {
    return Card(
      color: const Color(0xFF121826).withValues(alpha: .4),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          /// ===== THUMBNAIL PREVIEW =====
          _buildThumbPreview(),

          const SizedBox(height: 12),

          /// ===== CAMERA =====
          AfterCameraBox(
            key: _cameraKey,
            size: 320,
            plant: report.plant,
            patrolGroup: widget.patrolGroup,
            type: "RETAKE",
            onImagesChanged: (_) => setState(() {}),
          ),

          /// ===== COMMENT =====
          if (_cameraKey.currentState != null &&
              _cameraKey.currentState!.images.isNotEmpty) ...[
            const SizedBox(height: 20),

            /// ===== SAVE =====
            SizedBox(
              height: 58,
              child: Builder(
                builder: (context) {
                  final canSend =
                      !_submitting &&
                      _cameraImages.isNotEmpty &&
                      _employeeUser != null;

                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: canSend
                          ? const LinearGradient(
                              colors: [Color(0xFF606F8F), Color(0xFF08265C)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : LinearGradient(
                              colors: [
                                Colors.grey.shade700,
                                Colors.grey.shade800,
                              ],
                            ),
                      boxShadow: canSend
                          ? [
                              BoxShadow(
                                color: const Color(0xFF1647A3).withValues(alpha: .38),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ]
                          : [],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Stack(
                        children: [
                          if (canSend)
                            Positioned.fill(
                              child: AnimatedBuilder(
                                animation: _sendGlowController,

                                builder: (context, child) {
                                  final value =
                                      -1.2 + (_sendGlowController.value * 3.0);

                                  return Transform.translate(
                                    offset: Offset(value * 220, 0),

                                    child: Transform.rotate(
                                      angle: -0.35,

                                      child: Container(
                                        width: 56,

                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              Colors.white.withValues(alpha: 0),
                                              Colors.white.withValues(alpha: .10),
                                              Colors.white.withValues(alpha: .24),
                                              Colors.white.withValues(alpha: .10),
                                              Colors.white.withValues(alpha: 0),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),

                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: canSend && !_submitting
                                  ? () => _submitAfterReport(report)
                                  : null,
                              child: const Center(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.send_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'SEND',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: .5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showSnackBar(
    String message,
    Color color, {
    Duration duration = const Duration(seconds: 10),
  }) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _pickAndConfirmDueDate() async {
    if (_report == null) return;

    final now = DateTime.now();
    final prev = _selectedDueDate ?? _report?.dueDate;
    final today = DateTime(now.year, now.month, now.day);

    final picked = await showDatePicker(
      context: context,
      // initialDate: prev ?? now,
      initialDate: today,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );

    if (picked == null) return;

    final sameDate =
        prev != null &&
        prev.year == picked.year &&
        prev.month == picked.month &&
        prev.day == picked.day;

    if (sameDate) return;

    setState(() {
      _selectedDueDate = picked;
    });

    final ok = await CommonUI.showGlassConfirm(
      context: context,
      icon: Icons.event_available_rounded,
      iconColor: Colors.orangeAccent,
      title: "Confirm Due Date",
      message: "Update Due Date to ${formatDateTime(picked)} ?",
      cancelText: "Cancel",
      confirmText: "Update",
      confirmColor: const Color(0xFF22C55E),
    );

    if (!ok) {
      setState(() {
        _selectedDueDate = prev;
      });
      return;
    }

    await _onSaveDueDate(picked, rollbackDate: prev);
  }

  Future<void> _onSaveDueDate(
    DateTime newDueDate, {
    DateTime? rollbackDate,
  }) async {
    if (_report == null) return;

    try {
      final editUser = _employeeUser;

      if (editUser == null) {
        _showSnackBar('Không tìm thấy thông tin nhân viên.', Colors.orange);

        return;
      }

      await updateReportApi(
        id: _report!.id!,
        dueDate: newDueDate,
        editUser: editUser,
      );

      if (!mounted) return;

      setState(() {
        _selectedDueDate = newDueDate;

        _report = _report!.copyWith(
          dueDateUpdateCount: (_report!.dueDateUpdateCount ?? 0) + 1,
        );
      });

      CommonUI.showSnackBar(
        context: context,
        message: "Due Date updated successfully",
        color: Colors.green,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _selectedDueDate = rollbackDate;
      });

      CommonUI.showWarning(
        context: context,
        title: 'Update Failed',
        message: 'Unable to update Due Date.',
      );
    }
  }

  Future<void> _onSavePic() async {
    final editUser = _employeeUser;

    if (editUser == null) {
      _showSnackBar('Không tìm thấy thông tin nhân viên.', Colors.orange);

      return;
    }

    try {
      await updateReportApi(
        id: _report!.id!,
        pic: _selectedPIC,
        editUser: editUser,
      );

      if (!mounted) return;

      CommonUI.showSnackBar(
        context: context,
        message: "PIC updated successfully",
        color: Colors.green,
      );
    } catch (e) {
      if (!mounted) return;

      CommonUI.showWarning(
        context: context,
        title: 'Update Failed',
        message: 'Unable to update PIC.',
      );
    }
  }

  Future<void> _onSaveAssign() async {
    final editUser = _employeeUser;

    if (editUser == null) {
      _showSnackBar('Không tìm thấy thông tin nhân viên.', Colors.orange);

      return;
    }

    try {
      await updateReportApi(
        id: _report!.id!,
        atAssign: _selectedAssignPIC,
        editUser: editUser,
      );

      if (!mounted) return;

      CommonUI.showSnackBar(
        context: context,
        message: "Assignment updated successfully",
        color: Colors.green,
      );
    } catch (e) {
      if (!mounted) return;

      CommonUI.showWarning(
        context: context,
        title: 'Update Failed',
        message: 'Unable to update assignment.',
      );
    }
  }

  Future<String?> fetchEmployeeName(String code) async {
    final empCode = code.trim();

    if (empCode.isEmpty) {
      return null;
    }

    if (!mounted) {
      return null;
    }

    try {
      final result = await HseMasterService.fetchEmployeeName(empCode);

      final rawName = result?.trim();

      final name =
          rawName == null || rawName.isEmpty || rawName.toLowerCase() == 'null'
          ? null
          : rawName;

      if (!mounted) {
        return name;
      }

      setState(() {
        _employeeName = name;
      });

      debugPrint(
        '[EMPLOYEE] '
        '$empCode -> $name',
      );

      return name;
    } catch (e) {
      debugPrint(
        '[EMPLOYEE ERROR] '
        '$empCode -> $e',
      );

      if (!mounted) {
        return null;
      }

      setState(() {
        _employeeName = null;
      });

      return null;
    }
  }

  void showLoading(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
  }

  void hideLoading(BuildContext context) {
    Navigator.of(context, rootNavigator: true).pop();
  }

}
