import 'package:flutter/material.dart';

import '../../api/camera_local_store.dart';
import '../resources/app_resources.dart';

class ServerSettingsDialogView extends StatefulWidget {
  const ServerSettingsDialogView({
    super.key,
    required this.initialSettings,
  });

  final ServerSettings initialSettings;

  @override
  State<ServerSettingsDialogView> createState() =>
      _ServerSettingsDialogViewState();
}

class _ServerSettingsDialogViewState extends State<ServerSettingsDialogView> {
  late final TextEditingController _urlController;
  late final TextEditingController _tokenController;
  late final TextEditingController _hotelIdController;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.initialSettings.baseUrl);
    _tokenController =
        TextEditingController(text: widget.initialSettings.accessToken);
    _hotelIdController =
        TextEditingController(text: widget.initialSettings.hotelId);
  }

  @override
  void dispose() {
    _urlController.dispose();
    _tokenController.dispose();
    _hotelIdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(AppStrings.serverDialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _urlController,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: AppStrings.serverUrlLabel,
                hintText: AppStrings.serverUrlHint,
              ),
            ),
            const SizedBox(height: AppDimens.paddingSm),
            TextField(
              controller: _tokenController,
              decoration: const InputDecoration(
                labelText: AppStrings.serverTokenLabel,
                hintText: AppStrings.serverTokenHint,
              ),
            ),
            const SizedBox(height: AppDimens.paddingSm),
            TextField(
              controller: _hotelIdController,
              decoration: const InputDecoration(
                labelText: AppStrings.serverHotelIdLabel,
                hintText: AppStrings.serverHotelIdHint,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.actionCancel),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.of(context).pop(
              ServerSettings(
                baseUrl: _urlController.text.trim(),
                accessToken: _tokenController.text.trim(),
                hotelId: _hotelIdController.text.trim(),
              ),
            );
          },
          child: const Text(AppStrings.actionSave),
        ),
      ],
    );
  }
}
