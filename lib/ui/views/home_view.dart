import 'package:flutter/material.dart';

import '../../api/model/camera_model.dart';
import '../resources/app_resources.dart';
import 'camera_card_view.dart';

class HomeView extends StatelessWidget {
  const HomeView({
    super.key,
    required this.cameras,
    required this.totalCount,
    required this.onlineCount,
    required this.isLoading,
    required this.isGridView,
    required this.selectedFilter,
    required this.searchController,
    required this.onSearchChanged,
    required this.onFilterChanged,
    required this.onToggleViewMode,
    required this.onRefresh,
    required this.onOpenLanScanner,
    required this.onOpenIdentityHub,
    required this.onOpenAiSettings,
    required this.onOpenEventHistory,
    required this.onOpenServerSettings,
    required this.onCheckUpdate,
    required this.onAddCamera,
    required this.onLoadDemoCameras,
    required this.onCameraTap,
    required this.onCameraEdit,
    required this.onCameraDelete,
    required this.gridTileBuilder,
    this.errorMessage,
    this.accountEmail,
    this.onLogout,
  });

  final List<CameraModel> cameras;
  final int totalCount;
  final int onlineCount;
  final bool isLoading;
  final bool isGridView;
  final String selectedFilter;
  final TextEditingController searchController;
  final String? errorMessage;
  final String? accountEmail;
  final VoidCallback? onLogout;

  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onToggleViewMode;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenLanScanner;
  final VoidCallback onOpenIdentityHub;
  final VoidCallback onOpenAiSettings;
  final VoidCallback onOpenEventHistory;
  final VoidCallback onOpenServerSettings;
  final VoidCallback onCheckUpdate;
  final VoidCallback onAddCamera;
  final VoidCallback onLoadDemoCameras;
  final ValueChanged<CameraModel> onCameraTap;
  final ValueChanged<CameraModel> onCameraEdit;
  final ValueChanged<CameraModel> onCameraDelete;
  final Widget Function(CameraModel camera) gridTileBuilder;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(AppStrings.homeTitle),
            Text(
              totalCount > 0
                  ? '$onlineCount/$totalCount camera trực tuyến${accountEmail != null ? ' • $accountEmail' : ''}'
                  : (accountEmail != null
                      ? 'Chủ khách sạn • $accountEmail'
                      : AppStrings.homeSubtitle),
              style: const TextStyle(fontSize: 12, color: Colors.white70),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Hồ sơ CCCD / VNeID / Hộ chiếu',
            onPressed: onOpenIdentityHub,
            icon: const Icon(Icons.badge_outlined),
          ),
          IconButton(
            tooltip: AppStrings.actionScanLan,
            onPressed: onOpenLanScanner,
            icon: const Icon(AppIcons.radar),
          ),
          IconButton(
            tooltip: isGridView
                ? AppStrings.viewModeList
                : AppStrings.viewModeGrid,
            onPressed: onToggleViewMode,
            icon: Icon(isGridView ? AppIcons.listView : AppIcons.gridView),
          ),
          PopupMenuButton<String>(
            tooltip: 'Thêm tùy chọn',
            onSelected: (value) {
              switch (value) {
                case 'identity_hub':
                  onOpenIdentityHub();
                case 'events':
                  onOpenEventHistory();
                case 'ai_settings':
                  onOpenAiSettings();
                case 'server_settings':
                  onOpenServerSettings();
                case 'sync_server':
                  if (!isLoading) onRefresh();
                case 'demo':
                  onLoadDemoCameras();
                case 'check_update':
                  onCheckUpdate();
                case 'logout':
                  onLogout?.call();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'identity_hub',
                child: Row(
                  children: [
                    Icon(Icons.badge_outlined, size: 18, color: AppColors.brand),
                    SizedBox(width: 10),
                    Text('Hồ sơ CCCD / VNeID / Hộ chiếu'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'events',
                child: Row(
                  children: [
                    Icon(AppIcons.history, size: 18),
                    SizedBox(width: 10),
                    Text(AppStrings.actionEventHistory),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'ai_settings',
                child: Row(
                  children: [
                    Icon(AppIcons.aiSpark, size: 18, color: AppColors.brand),
                    SizedBox(width: 10),
                    Text('Cài đặt AI & Khuôn mặt'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'server_settings',
                child: Row(
                  children: [
                    Icon(AppIcons.settings, size: 18),
                    SizedBox(width: 10),
                    Text(AppStrings.actionServerSettings),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'sync_server',
                child: Row(
                  children: [
                    Icon(AppIcons.cloudSync, size: 18),
                    SizedBox(width: 10),
                    Text(AppStrings.actionSyncServer),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'demo',
                child: Row(
                  children: [
                    Icon(AppIcons.demo, size: 18),
                    SizedBox(width: 10),
                    Text(AppStrings.actionLoadDemo),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'check_update',
                child: Row(
                  children: [
                    Icon(Icons.system_update_rounded, size: 18, color: AppColors.brand),
                    SizedBox(width: 10),
                    Text('Kiểm tra cập nhật'),
                  ],
                ),
              ),
              if (onLogout != null) ...[
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'logout',
                  child: Row(
                    children: [
                      Icon(Icons.logout_rounded, size: 18, color: AppColors.danger),
                      SizedBox(width: 10),
                      Text(
                        'Đăng xuất / Đổi tài khoản',
                        style: TextStyle(color: AppColors.danger),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.brand,
        foregroundColor: Colors.white,
        onPressed: onAddCamera,
        icon: const Icon(AppIcons.add),
        label: const Text(AppStrings.actionAddCamera),
      ),
      body: Column(
        children: [
          _buildToolbar(),
          if (errorMessage != null && cameras.isNotEmpty)
            Container(
              width: double.infinity,
              color: AppColors.warningLight,
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.paddingMd,
                vertical: AppDimens.paddingXs,
              ),
              child: Text(
                errorMessage!,
                style: AppStyles.caption.copyWith(color: AppColors.warning),
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brand,
              onRefresh: onRefresh,
              child: _buildBody(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar() {
    return Container(
      color: AppColors.cardBg,
      padding: const EdgeInsets.fromLTRB(
        AppDimens.paddingMd,
        AppDimens.paddingSm,
        AppDimens.paddingMd,
        AppDimens.paddingSm,
      ),
      child: Column(
        children: [
          TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            decoration: InputDecoration(
              hintText: AppStrings.searchHint,
              prefixIcon: const Icon(AppIcons.search, size: 20),
              suffixIcon: searchController.text.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        searchController.clear();
                        onSearchChanged('');
                      },
                      icon: const Icon(AppIcons.clear, size: 18),
                    )
                  : null,
              isDense: true,
            ),
          ),
          const SizedBox(height: AppDimens.paddingSm),
          Row(
            children: [
              _FilterChip(
                label: AppStrings.filterAll,
                selected: selectedFilter == 'ALL',
                onTap: () => onFilterChanged('ALL'),
              ),
              const SizedBox(width: AppDimens.paddingXs),
              _FilterChip(
                label: AppStrings.filterOnline,
                selected: selectedFilter == 'ONLINE',
                onTap: () => onFilterChanged('ONLINE'),
              ),
              const SizedBox(width: AppDimens.paddingXs),
              _FilterChip(
                label: AppStrings.filterOffline,
                selected: selectedFilter == 'OFFLINE',
                onTap: () => onFilterChanged('OFFLINE'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (isLoading && cameras.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.brand),
      );
    }

    if (cameras.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppDimens.paddingLg),
        children: [
          const SizedBox(height: 36),
          const Icon(
            AppIcons.cameraOff,
            size: AppDimens.iconLg,
            color: AppColors.textLight,
          ),
          const SizedBox(height: AppDimens.paddingSm),
          const Text(
            AppStrings.emptyCameraTitle,
            textAlign: TextAlign.center,
            style: AppStyles.titleBold,
          ),
          const SizedBox(height: AppDimens.paddingXs),
          Text(
            errorMessage ??
                (isGridView
                    ? AppStrings.gridEmptySubtitle
                    : 'Quét camera gia đình trong cùng Wi-Fi (ONVIF/RTSP), thêm theo hãng (EZVIZ, Imou, Tapo, Hikvision...) hoặc nạp cam demo để test AI nhận diện ngay.'),
            textAlign: TextAlign.center,
            style: AppStyles.caption,
          ),
          const SizedBox(height: AppDimens.paddingLg),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppDimens.paddingSm,
            runSpacing: AppDimens.paddingSm,
            children: [
              ElevatedButton.icon(
                onPressed: onOpenLanScanner,
                icon: const Icon(AppIcons.radar, size: AppDimens.iconSm),
                label: const Text(AppStrings.actionScanLan),
              ),
              OutlinedButton.icon(
                onPressed: onOpenIdentityHub,
                icon: const Icon(Icons.badge_outlined, size: AppDimens.iconSm),
                label: const Text('Hồ sơ CCCD / Hộ chiếu'),
              ),
              OutlinedButton.icon(
                onPressed: onAddCamera,
                icon: const Icon(AppIcons.add, size: AppDimens.iconSm),
                label: const Text(AppStrings.actionAddCamera),
              ),
              OutlinedButton.icon(
                onPressed: onLoadDemoCameras,
                icon: const Icon(AppIcons.demo, size: AppDimens.iconSm),
                label: const Text(AppStrings.actionLoadDemo),
              ),
            ],
          ),
        ],
      );
    }

    if (isGridView) {
      final onlineCameras = cameras.where((c) => c.isOnline).toList();
      final displayList = onlineCameras.isNotEmpty ? onlineCameras : cameras;

      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(
          AppDimens.paddingSm,
          AppDimens.paddingSm,
          AppDimens.paddingSm,
          88,
        ),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: AppDimens.paddingSm,
          mainAxisSpacing: AppDimens.paddingSm,
          childAspectRatio: 16 / 11,
        ),
        itemCount: displayList.length,
        itemBuilder: (context, index) => gridTileBuilder(displayList[index]),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppDimens.paddingMd,
        AppDimens.paddingMd,
        AppDimens.paddingMd,
        88,
      ),
      itemCount: cameras.length,
      itemBuilder: (context, index) {
        final camera = cameras[index];
        return CameraCardView(
          camera: camera,
          onTap: () => onCameraTap(camera),
          onEdit: camera.isLocal ? () => onCameraEdit(camera) : null,
          onDelete: camera.isLocal ? () => onCameraDelete(camera) : null,
        );
      },
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.brandLight,
      labelStyle: TextStyle(
        color: selected ? AppColors.brandDark : AppColors.textMuted,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        fontSize: 12.5,
      ),
      onSelected: (_) => onTap(),
      visualDensity: VisualDensity.compact,
    );
  }
}
