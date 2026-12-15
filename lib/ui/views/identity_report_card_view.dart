import 'package:flutter/material.dart';

import '../../identity/identity_models.dart';
import '../resources/app_resources.dart';

/// The hien thi ket qua boc tach & kiem tra hop le CCCD / VNeID / Ho chieu.
class IdentityReportCardView extends StatelessWidget {
  const IdentityReportCardView({
    super.key,
    required this.report,
    required this.onCheckInOrSave,
    this.onCheckOut,
    this.onMarkVip,
    this.onMarkBlacklist,
    this.onDismiss,
    this.hasLiveFaceAttached = false,
  });

  final IdentityVerificationReport report;
  final VoidCallback onCheckInOrSave;
  final VoidCallback? onCheckOut;
  final VoidCallback? onMarkVip;
  final VoidCallback? onMarkBlacklist;
  final VoidCallback? onDismiss;
  final bool hasLiveFaceAttached;

  @override
  Widget build(BuildContext context) {
    final doc = report.document;
    final (accentColor, bgColor, iconData) = switch (report.overallLevel) {
      VerificationLevel.passed => (
          AppColors.success,
          AppColors.successLight,
          Icons.verified_user_rounded,
        ),
      VerificationLevel.warning => (
          AppColors.warning,
          AppColors.warningLight,
          Icons.warning_amber_rounded,
        ),
      VerificationLevel.blocked => (
          AppColors.danger,
          AppColors.dangerLight,
          Icons.gpp_bad_rounded,
        ),
    };

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDimens.radiusMd),
        side: BorderSide(color: accentColor, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppDimens.paddingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(iconData, color: accentColor, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${doc.documentType.displayLabel} • ${report.overallLevel.displayLabel}',
                        style: AppStyles.cardTitle.copyWith(color: accentColor),
                      ),
                      Text(
                        'Nguồn: ${doc.sourceMethod}${hasLiveFaceAttached ? ' • Kèm ảnh khuôn mặt trực tiếp' : ''}',
                        style: AppStyles.caption.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                if (onDismiss != null)
                  IconButton(
                    icon: const Icon(AppIcons.clear, size: 18),
                    onPressed: onDismiss,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: bgColor.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(AppDimens.radiusSm),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _infoRow('Họ và tên', doc.fullName, bold: true),
                  _infoRow('Số giấy tờ', doc.documentNumber, bold: true),
                  if (doc.oldIdNumber.isNotEmpty)
                    _infoRow('CMND cũ', doc.oldIdNumber),
                  if (doc.formattedDob.isNotEmpty)
                    _infoRow(
                      'Ngày sinh',
                      report.age != null
                          ? '${doc.formattedDob} (${report.age} tuổi)'
                          : doc.formattedDob,
                    ),
                  if (doc.gender.isNotEmpty || doc.nationality.isNotEmpty)
                    _infoRow(
                      'Giới tính / Q.tịch',
                      [
                        if (doc.gender.isNotEmpty) doc.gender,
                        if (doc.nationality.isNotEmpty) doc.nationality,
                      ].join(' • '),
                    ),
                  if (doc.formattedExpiryDate.isNotEmpty)
                    _infoRow('Hạn sử dụng', doc.formattedExpiryDate),
                  if (doc.address.isNotEmpty)
                    _infoRow('Địa chỉ', doc.address),
                  if (report.matchedProfile != null)
                    _infoRow(
                      'Hồ sơ hiện có',
                      '${report.matchedProfile!.status.displayLabel}${report.matchedProfile!.roomOrGroup.isNotEmpty ? ' • ${report.matchedProfile!.roomOrGroup}' : ''}',
                      bold: true,
                    ),
                ],
              ),
            ),
            if (report.issues.isNotEmpty) ...[
              const SizedBox(height: 10),
              ...report.issues.map((issue) {
                final issueColor = switch (issue.level) {
                  VerificationLevel.passed => AppColors.success,
                  VerificationLevel.warning => AppColors.warning,
                  VerificationLevel.blocked => AppColors.danger,
                };
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        issue.level == VerificationLevel.passed
                            ? Icons.check_circle_outline_rounded
                            : Icons.info_outline_rounded,
                        size: 16,
                        color: issueColor,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              issue.title,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: issueColor,
                              ),
                            ),
                            Text(
                              issue.detail,
                              style: AppStyles.caption.copyWith(fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: onCheckInOrSave,
                  icon: const Icon(Icons.login_rounded, size: 17),
                  label: const Text('Check-in / Lưu hồ sơ'),
                ),
                if (onCheckOut != null &&
                    report.matchedProfile?.status ==
                        IdentityProfileStatus.checkedIn)
                  OutlinedButton.icon(
                    onPressed: onCheckOut,
                    icon: const Icon(Icons.logout_rounded, size: 17),
                    label: const Text('Check-out'),
                  ),
                if (onMarkVip != null)
                  OutlinedButton.icon(
                    onPressed: onMarkVip,
                    icon: const Icon(Icons.star_outline_rounded, size: 17),
                    label: const Text('Lưu VIP'),
                  ),
                if (onMarkBlacklist != null)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                    ),
                    onPressed: onMarkBlacklist,
                    icon: const Icon(Icons.block_rounded, size: 17),
                    label: const Text('Danh sách đen'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              '$label:',
              style: AppStyles.caption.copyWith(fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppStyles.body.copyWith(
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
