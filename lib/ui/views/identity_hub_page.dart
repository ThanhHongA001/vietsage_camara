import 'dart:io';

import 'package:flutter/material.dart';

import '../../identity/document_parser.dart';
import '../../identity/identity_models.dart';
import '../../identity/identity_store.dart';
import '../../identity/identity_verifier.dart';
import '../resources/app_resources.dart';
import 'identity_report_card_view.dart';

/// Trung tam Quan ly Ho so CCCD / VNeID / Ho chieu, Kiem tra nhanh & Nhat ky ra vao.
class IdentityHubPage extends StatefulWidget {
  const IdentityHubPage({super.key});

  @override
  State<IdentityHubPage> createState() => _IdentityHubPageState();
}

class _IdentityHubPageState extends State<IdentityHubPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _quickVerifyController = TextEditingController();

  List<IdentityProfileModel> _profiles = const [];
  List<AccessLogEntry> _logs = const [];
  bool _loading = true;

  IdentityProfileStatus? _statusFilter;
  String _searchQuery = '';
  IdentityVerificationReport? _quickReport;
  String? _quickError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _quickVerifyController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final profiles = await IdentityStore.instance.loadProfiles();
    final logs = await IdentityStore.instance.loadAccessLogs();
    if (!mounted) return;
    setState(() {
      _profiles = profiles;
      _logs = logs;
      _loading = false;
    });
  }

  void _runQuickVerify() {
    final text = _quickVerifyController.text.trim();
    if (text.isEmpty) {
      setState(() {
        _quickReport = null;
        _quickError = 'Hãy dán chuỗi QR CCCD/VNeID, 2 dòng MRZ hộ chiếu hoặc nội dung giấy tờ.';
      });
      return;
    }

    final parsed = IdentityDocumentParser.parseAnyText(text);
    if (parsed == null) {
      setState(() {
        _quickReport = null;
        _quickError =
            'Không nhận diện được định dạng QR CCCD/VNeID hoặc MRZ Hộ chiếu hợp lệ.';
      });
      return;
    }

    final report = IdentityVerifier.verify(
      document: parsed,
      existingProfiles: _profiles,
    );

    setState(() {
      _quickReport = report;
      _quickError = null;
    });
  }

  Future<void> _saveFromDocument(
    ParsedIdentityDocument doc, {
    required IdentityProfileStatus targetStatus,
  }) async {
    final roomController = TextEditingController();
    final noteController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('${targetStatus.displayLabel} • ${doc.fullName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: roomController,
              decoration: const InputDecoration(
                labelText: 'Phòng / Nhóm / Bộ phận (tùy chọn)',
                hintText: 'VD: Phòng 201, Khách thuê nhà, Nhân viên...',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteController,
              decoration: InputDecoration(
                labelText: targetStatus == IdentityProfileStatus.blacklisted
                    ? 'Lý do đưa vào Danh sách đen'
                    : 'Ghi chú thêm',
                hintText: targetStatus == IdentityProfileStatus.blacklisted
                    ? 'VD: Nợ tiền phòng / Quấy rối...'
                    : 'VD: Khách đặt qua VietSage',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.actionCancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(AppStrings.actionSave),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final saved = await IdentityStore.instance.upsertFromDocument(
      document: doc,
      status: targetStatus,
      roomOrGroup: roomController.text.trim(),
      note: noteController.text.trim(),
    );

    await IdentityStore.instance.recordAccessLog(
      AccessLogEntry(
        id: 'log_${DateTime.now().millisecondsSinceEpoch}',
        timestamp: DateTime.now(),
        action: targetStatus.displayLabel,
        level: targetStatus == IdentityProfileStatus.blacklisted
            ? VerificationLevel.blocked
            : VerificationLevel.passed,
        summary:
            '${doc.documentType.displayLabel} ${doc.documentNumber}${saved.roomOrGroup.isNotEmpty ? ' • ${saved.roomOrGroup}' : ''}',
        profileId: saved.id,
        documentNumber: saved.documentNumber,
        fullName: saved.fullName,
      ),
    );

    await _loadData();
    if (_quickReport != null) {
      _runQuickVerify();
    }
    _showSnack('Đã lưu hồ sơ "${saved.fullName}" (${saved.status.displayLabel}).');
  }

  Future<void> _openManualAddProfile() async {
    final numController = TextEditingController();
    final nameController = TextEditingController();
    final roomController = TextEditingController();
    final noteController = TextEditingController();
    var docType = IdentityDocumentType.cccd;
    var status = IdentityProfileStatus.checkedIn;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Thêm hồ sơ giấy tờ thủ công'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<IdentityDocumentType>(
                  initialValue: docType,
                  decoration: const InputDecoration(labelText: 'Loại giấy tờ'),
                  items: IdentityDocumentType.values
                      .map((t) => DropdownMenuItem(
                            value: t,
                            child: Text(t.displayLabel),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => docType = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: numController,
                  decoration: const InputDecoration(
                    labelText: 'Số CCCD / Hộ chiếu *',
                    hintText: 'VD: 001099012345',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Họ và tên *',
                    hintText: 'VD: NGUYEN VAN A',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<IdentityProfileStatus>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Trạng thái'),
                  items: IdentityProfileStatus.values
                      .map((s) => DropdownMenuItem(
                            value: s,
                            child: Text(s.displayLabel),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => status = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: roomController,
                  decoration: const InputDecoration(
                    labelText: 'Phòng / Nhóm',
                    hintText: 'VD: Phòng 302 / Gia đình',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: noteController,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text(AppStrings.actionCancel),
            ),
            ElevatedButton(
              onPressed: () {
                if (numController.text.trim().isEmpty ||
                    nameController.text.trim().isEmpty) {
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text(AppStrings.actionSave),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;

    await IdentityStore.instance.upsertFromDocument(
      document: ParsedIdentityDocument(
        documentType: docType,
        documentNumber: numController.text.trim(),
        fullName: nameController.text.trim(),
        sourceMethod: 'Nhập tay',
      ),
      status: status,
      roomOrGroup: roomController.text.trim(),
      note: noteController.text.trim(),
    );
    await _loadData();
    _showSnack('Đã thêm hồ sơ "${nameController.text.trim()}".');
  }

  Future<void> _updateProfileStatus(
    IdentityProfileModel profile,
    IdentityProfileStatus nextStatus,
  ) async {
    final now = DateTime.now();
    await IdentityStore.instance.updateProfile(
      profile.copyWith(
        status: nextStatus,
        lastCheckInAt:
            nextStatus == IdentityProfileStatus.checkedIn ? now : null,
        lastCheckOutAt:
            nextStatus == IdentityProfileStatus.checkedOut ? now : null,
      ),
    );
    await IdentityStore.instance.recordAccessLog(
      AccessLogEntry(
        id: 'log_${now.millisecondsSinceEpoch}',
        timestamp: now,
        action: nextStatus.displayLabel,
        level: nextStatus == IdentityProfileStatus.blacklisted
            ? VerificationLevel.blocked
            : VerificationLevel.passed,
        summary: 'Cập nhật trạng thái hồ sơ ${profile.documentNumber}',
        profileId: profile.id,
        documentNumber: profile.documentNumber,
        fullName: profile.fullName,
      ),
    );
    await _loadData();
  }

  Future<void> _exportCsv() async {
    try {
      if (_tabController.index == 2) {
        final path = await IdentityStore.instance.exportAccessLogsCsv(_logs);
        _showSnack('Đã xuất CSV Nhật ký ra vào tại: $path');
      } else {
        final path = await IdentityStore.instance.exportProfilesCsv(_profiles);
        _showSnack('Đã xuất CSV Hồ sơ giấy tờ tại: $path');
      }
    } catch (e) {
      _showSnack('Lỗi xuất file CSV: $e');
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hồ sơ CCCD / VNeID / Hộ chiếu'),
        actions: [
          IconButton(
            tooltip: 'Xuất file CSV (Excel)',
            onPressed: _exportCsv,
            icon: const Icon(Icons.file_download_outlined),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: [
            Tab(text: 'Hồ sơ (${_profiles.length})'),
            const Tab(text: 'Kiểm tra nhanh'),
            Tab(text: 'Ra vào (${_logs.length})'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.brand,
        foregroundColor: Colors.white,
        onPressed: _openManualAddProfile,
        icon: const Icon(AppIcons.add),
        label: const Text('Thêm hồ sơ'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.brand),
            )
          : TabBarView(
              controller: _tabController,
              children: [
                _buildProfilesTab(),
                _buildQuickVerifyTab(),
                _buildLogsTab(),
              ],
            ),
    );
  }

  Widget _buildProfilesTab() {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _profiles.where((p) {
      if (_statusFilter != null && p.status != _statusFilter) return false;
      if (q.isEmpty) return true;
      return p.fullName.toLowerCase().contains(q) ||
          p.documentNumber.toLowerCase().contains(q) ||
          p.roomOrGroup.toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        Container(
          color: AppColors.cardBg,
          padding: const EdgeInsets.all(AppDimens.paddingSm),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: const InputDecoration(
                  hintText: 'Tìm họ tên, số CCCD, hộ chiếu, số phòng...',
                  prefixIcon: Icon(AppIcons.search, size: 20),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _statusChip('Tất cả', null),
                    const SizedBox(width: 6),
                    _statusChip('Đang ở/Vào', IdentityProfileStatus.checkedIn),
                    const SizedBox(width: 6),
                    _statusChip('VIP/Quen', IdentityProfileStatus.vip),
                    const SizedBox(width: 6),
                    _statusChip(
                      'Danh sách đen',
                      IdentityProfileStatus.blacklisted,
                    ),
                    const SizedBox(width: 6),
                    _statusChip('Đã rời đi', IdentityProfileStatus.checkedOut),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(AppDimens.paddingLg),
                    child: Text(
                      'Chưa có hồ sơ nào. Hãy giơ CCCD/VNeID/Hộ chiếu trước Camera đang bật Quét AI, hoặc bấm "Thêm hồ sơ" / "Kiểm tra nhanh".',
                      textAlign: TextAlign.center,
                      style: AppStyles.caption,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                  itemCount: filtered.length,
                  itemBuilder: (_, idx) => _buildProfileCard(filtered[idx]),
                ),
        ),
      ],
    );
  }

  Widget _statusChip(String label, IdentityProfileStatus? status) {
    final selected = _statusFilter == status;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      selectedColor: AppColors.brandLight,
      visualDensity: VisualDensity.compact,
      onSelected: (_) => setState(() => _statusFilter = status),
    );
  }

  Widget _buildProfileCard(IdentityProfileModel p) {
    final (statusColor, statusBg) = switch (p.status) {
      IdentityProfileStatus.blacklisted =>
        (AppColors.danger, AppColors.dangerLight),
      IdentityProfileStatus.vip => (AppColors.success, AppColors.successLight),
      IdentityProfileStatus.checkedIn =>
        (AppColors.brand, AppColors.brandLight),
      IdentityProfileStatus.registered => (AppColors.info, AppColors.infoLight),
      IdentityProfileStatus.checkedOut =>
        (AppColors.textMuted, AppColors.surface),
    };

    final hasFace =
        p.faceImagePath.isNotEmpty && File(p.faceImagePath).existsSync();

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: statusBg,
              backgroundImage: hasFace ? FileImage(File(p.faceImagePath)) : null,
              child: hasFace
                  ? null
                  : Icon(Icons.badge_outlined, color: statusColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          p.fullName,
                          style: AppStyles.cardTitle.copyWith(fontSize: 14.5),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          p.status.displayLabel,
                          style: AppStyles.badge.copyWith(
                            color: statusColor,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${p.documentType.displayLabel}: ${p.documentNumber}',
                    style: AppStyles.body.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (p.roomOrGroup.isNotEmpty)
                    Text(
                      'Phòng/Nhóm: ${p.roomOrGroup}',
                      style: AppStyles.caption,
                    ),
                  if (p.address.isNotEmpty)
                    Text(
                      p.address,
                      style: AppStyles.caption.copyWith(fontSize: 11.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (p.note.isNotEmpty)
                    Text(
                      'Ghi chú: ${p.note}',
                      style: AppStyles.caption.copyWith(
                        color: p.status == IdentityProfileStatus.blacklisted
                            ? AppColors.danger
                            : AppColors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (action) async {
                switch (action) {
                  case 'checkin':
                    await _updateProfileStatus(
                      p,
                      IdentityProfileStatus.checkedIn,
                    );
                  case 'checkout':
                    await _updateProfileStatus(
                      p,
                      IdentityProfileStatus.checkedOut,
                    );
                  case 'vip':
                    await _updateProfileStatus(p, IdentityProfileStatus.vip);
                  case 'blacklist':
                    await _updateProfileStatus(
                      p,
                      IdentityProfileStatus.blacklisted,
                    );
                  case 'delete':
                    await IdentityStore.instance.deleteProfile(p.id);
                    await _loadData();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'checkin', child: Text('Check-in / Đã vào')),
                PopupMenuItem(
                    value: 'checkout', child: Text('Check-out / Đã rời đi')),
                PopupMenuItem(
                    value: 'vip', child: Text('Đánh dấu VIP / Người quen')),
                PopupMenuItem(
                  value: 'blacklist',
                  child: Text(
                    'Đưa vào Danh sách đen',
                    style: TextStyle(color: AppColors.danger),
                  ),
                ),
                PopupMenuDivider(),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Xóa hồ sơ',
                    style: TextStyle(color: AppColors.danger),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickVerifyTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      children: [
        const Text(
          'Kiểm tra & Xác minh CCCD / VNeID / Hộ chiếu',
          style: AppStyles.cardTitle,
        ),
        const SizedBox(height: 6),
        const Text(
          'Dán chuỗi QR quét từ CCCD/VNeID hoặc 2 dòng MRZ hộ chiếu để kiểm tra hợp lệ (tuổi, hạn dùng, checksum, danh sách đen, trùng lưu trú). Bạn cũng có thể bấm nạp mẫu để test ngay:',
          style: AppStyles.caption,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.qr_code_2_rounded, size: 16),
              label: const Text('Mẫu QR CCCD'),
              onPressed: () {
                _quickVerifyController.text =
                    '001099012345|012345678|NGUYEN VAN AN|15051999|Nam|Phuong Dich Vong, Cau Giay, Ha Noi|10012022';
                _runQuickVerify();
              },
            ),
            ActionChip(
              avatar: const Icon(Icons.menu_book_rounded, size: 16),
              label: const Text('Mẫu MRZ Hộ chiếu'),
              onPressed: () {
                _quickVerifyController.text =
                    'P<VNMTRAN<<THI<BINH<<<<<<<<<<<<<<<<<<<<<<<<<\n'
                    'C123456789VNM9508206F3008204<<<<<<<<<<<<<<00';
                _runQuickVerify();
              },
            ),
            ActionChip(
              avatar: const Icon(Icons.warning_amber_rounded, size: 16),
              label: const Text('Mẫu dưới 18 tuổi'),
              onPressed: () {
                _quickVerifyController.text =
                    '079211005678||LE MINH KHOI|20102011|Nam|Quan 1, TP Ho Chi Minh|15052025';
                _runQuickVerify();
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _quickVerifyController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Chuỗi QR CCCD / VNeID hoặc MRZ Hộ chiếu',
            hintText: '001099012345||NGUYEN VAN A|15051999|Nam|Ha Noi|10012022',
          ),
        ),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          onPressed: _runQuickVerify,
          icon: const Icon(Icons.verified_user_outlined, size: 18),
          label: const Text('Kiểm tra ngay'),
        ),
        if (_quickError != null) ...[
          const SizedBox(height: 10),
          Text(
            _quickError!,
            style: AppStyles.caption.copyWith(color: AppColors.danger),
          ),
        ],
        if (_quickReport != null) ...[
          const SizedBox(height: 12),
          IdentityReportCardView(
            report: _quickReport!,
            onCheckInOrSave: () => _saveFromDocument(
              _quickReport!.document,
              targetStatus: IdentityProfileStatus.checkedIn,
            ),
            onCheckOut: () => _saveFromDocument(
              _quickReport!.document,
              targetStatus: IdentityProfileStatus.checkedOut,
            ),
            onMarkVip: () => _saveFromDocument(
              _quickReport!.document,
              targetStatus: IdentityProfileStatus.vip,
            ),
            onMarkBlacklist: () => _saveFromDocument(
              _quickReport!.document,
              targetStatus: IdentityProfileStatus.blacklisted,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLogsTab() {
    if (_logs.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppDimens.paddingLg),
          child: Text(
            'Chưa có nhật ký kiểm tra hoặc ra vào nào.',
            style: AppStyles.caption,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
      itemCount: _logs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (_, idx) {
        final e = _logs[idx];
        final color = switch (e.level) {
          VerificationLevel.passed => AppColors.success,
          VerificationLevel.warning => AppColors.warning,
          VerificationLevel.blocked => AppColors.danger,
        };
        final timeStr =
            '${e.timestamp.hour.toString().padLeft(2, '0')}:${e.timestamp.minute.toString().padLeft(2, '0')}:${e.timestamp.second.toString().padLeft(2, '0')} '
            '${e.timestamp.day.toString().padLeft(2, '0')}/${e.timestamp.month.toString().padLeft(2, '0')}';

        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.14),
              child: Icon(Icons.fact_check_outlined, color: color, size: 20),
            ),
            title: Text(
              '${e.action}${e.fullName.isNotEmpty ? ' • ${e.fullName}' : ''}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
            subtitle: Text(
              '$timeStr${e.cameraName.isNotEmpty ? ' • ${e.cameraName}' : ''}\n${e.summary}',
              style: AppStyles.caption.copyWith(fontSize: 12),
            ),
            isThreeLine: true,
          ),
        );
      },
    );
  }
}
