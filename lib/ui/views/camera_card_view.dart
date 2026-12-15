import 'package:flutter/material.dart';

import '../../api/model/camera_model.dart';
import '../resources/app_resources.dart';

class CameraCardView extends StatelessWidget {
  const CameraCardView({
    super.key,
    required this.camera,
    required this.onTap,
    this.onEdit,
    this.onDelete,
  });

  final CameraModel camera;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final statusColor = camera.isOnline ? AppColors.success : AppColors.danger;
    final statusBg =
        camera.isOnline ? AppColors.successLight : AppColors.dangerLight;
    final statusLabel =
        camera.isOnline ? AppStrings.statusOnline : AppStrings.statusOffline;

    return Card(
      margin: const EdgeInsets.only(bottom: AppDimens.paddingSm),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppDimens.paddingMd),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: camera.isOnline
                      ? AppColors.brandLight
                      : AppColors.dangerLight,
                  borderRadius: BorderRadius.circular(AppDimens.radiusMd),
                ),
                child: Icon(
                  camera.isOnline ? AppIcons.camera : AppIcons.cameraOff,
                  color: camera.isOnline ? AppColors.brand : AppColors.danger,
                  size: AppDimens.iconMd,
                ),
              ),
              const SizedBox(width: AppDimens.paddingMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            camera.name,
                            style: AppStyles.cardTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AppDimens.paddingXs),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppDimens.paddingSm,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            statusLabel,
                            style: AppStyles.badge.copyWith(color: statusColor),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          AppIcons.location,
                          size: 15,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            camera.location.isNotEmpty
                                ? camera.location
                                : camera.streamUrl,
                            style: AppStyles.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _TagChip(
                          label: camera.streamType.displayLabel,
                          color: AppColors.brand,
                          background: AppColors.brandLight,
                        ),
                        const SizedBox(width: AppDimens.paddingXs),
                        _TagChip(
                          label: camera.isLocal
                              ? AppStrings.badgeLocal
                              : AppStrings.badgeServer,
                          color: camera.isLocal
                              ? AppColors.info
                              : AppColors.warning,
                          background: camera.isLocal
                              ? AppColors.infoLight
                              : AppColors.warningLight,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (camera.isLocal && (onEdit != null || onDelete != null))
                PopupMenuButton<String>(
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: AppColors.textMuted,
                  ),
                  onSelected: (value) {
                    if (value == 'edit') onEdit?.call();
                    if (value == 'delete') onDelete?.call();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(AppIcons.edit, size: AppDimens.iconSm),
                          SizedBox(width: 8),
                          Text(AppStrings.actionEdit),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            AppIcons.delete,
                            size: AppDimens.iconSm,
                            color: AppColors.danger,
                          ),
                          SizedBox(width: 8),
                          Text(
                            AppStrings.actionDelete,
                            style: TextStyle(color: AppColors.danger),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              else
                const Icon(
                  AppIcons.play,
                  color: AppColors.brand,
                  size: AppDimens.iconMd,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.label,
    required this.color,
    required this.background,
  });

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: AppStyles.badge.copyWith(color: color, fontSize: 10.5),
      ),
    );
  }
}
