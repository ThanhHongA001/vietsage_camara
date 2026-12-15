import 'package:flutter/material.dart';

import '../../rtsp/onvif_ptz_service.dart';

/// Bang dieu khien PTZ (Pan / Tilt / Zoom) Dark Mode cho camera xoay 360.
class PtzControlPanel extends StatelessWidget {
  const PtzControlPanel({
    super.key,
    required this.onMoveStart,
    required this.onMoveStop,
    required this.onHome,
    required this.speed,
    required this.onSpeedChanged,
    this.statusMessage,
  });

  final ValueChanged<PtzDirection> onMoveStart;
  final VoidCallback onMoveStop;
  final VoidCallback onHome;
  final double speed;
  final ValueChanged<double> onSpeedChanged;
  final String? statusMessage;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF171B24),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF283040)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.control_camera_rounded,
                color: Color(0xFF4F8CF7),
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Điều khiển PTZ (ONVIF)',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
              ),
              Text(
                'Tốc độ ${(speed * 100).round()}%',
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // D-Pad tron 4 huong + Home
              Container(
                width: 168,
                height: 168,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF222836),
                  border: Border.all(color: const Color(0xFF343D52)),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      top: 6,
                      child: _HoldDirectionButton(
                        icon: Icons.keyboard_arrow_up_rounded,
                        onStart: () => onMoveStart(PtzDirection.up),
                        onStop: onMoveStop,
                      ),
                    ),
                    Positioned(
                      bottom: 6,
                      child: _HoldDirectionButton(
                        icon: Icons.keyboard_arrow_down_rounded,
                        onStart: () => onMoveStart(PtzDirection.down),
                        onStop: onMoveStop,
                      ),
                    ),
                    Positioned(
                      left: 6,
                      child: _HoldDirectionButton(
                        icon: Icons.keyboard_arrow_left_rounded,
                        onStart: () => onMoveStart(PtzDirection.left),
                        onStop: onMoveStop,
                      ),
                    ),
                    Positioned(
                      right: 6,
                      child: _HoldDirectionButton(
                        icon: Icons.keyboard_arrow_right_rounded,
                        onStart: () => onMoveStart(PtzDirection.right),
                        onStop: onMoveStop,
                      ),
                    ),
                    Material(
                      color: const Color(0xFF2F384D),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onHome,
                        child: const Padding(
                          padding: EdgeInsets.all(14),
                          child: Icon(
                            Icons.home_outlined,
                            color: Color(0xFF60A5FA),
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Cot Zoom + / Zoom -
              Column(
                children: [
                  _ZoomActionButton(
                    icon: Icons.add_rounded,
                    label: 'Zoom +',
                    onStart: () => onMoveStart(PtzDirection.zoomIn),
                    onStop: onMoveStop,
                  ),
                  const SizedBox(height: 14),
                  _ZoomActionButton(
                    icon: Icons.remove_rounded,
                    label: 'Zoom -',
                    onStart: () => onMoveStart(PtzDirection.zoomOut),
                    onStop: onMoveStop,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Slider(
            value: speed,
            min: 0.2,
            max: 1.0,
            divisions: 4,
            activeColor: const Color(0xFF4F8CF7),
            inactiveColor: const Color(0xFF2D3546),
            onChanged: onSpeedChanged,
          ),
          if (statusMessage != null && statusMessage!.isNotEmpty)
            Text(
              statusMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            )
          else
            const Text(
              'Nhấn giữ mũi tên để xoay camera, thả tay để dừng.',
              style: TextStyle(color: Colors.white38, fontSize: 11.5),
            ),
        ],
      ),
    );
  }
}

class _HoldDirectionButton extends StatelessWidget {
  const _HoldDirectionButton({
    required this.icon,
    required this.onStart,
    required this.onStop,
  });

  final IconData icon;
  final VoidCallback onStart;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => onStart(),
      onTapUp: (_) => onStop(),
      onTapCancel: onStop,
      child: Container(
        width: 48,
        height: 48,
        decoration: const BoxDecoration(shape: BoxShape.circle),
        child: Icon(icon, color: Colors.white, size: 32),
      ),
    );
  }
}

class _ZoomActionButton extends StatelessWidget {
  const _ZoomActionButton({
    required this.icon,
    required this.label,
    required this.onStart,
    required this.onStop,
  });

  final IconData icon;
  final String label;
  final VoidCallback onStart;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => onStart(),
      onTapUp: (_) => onStop(),
      onTapCancel: onStop,
      child: Container(
        width: 84,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF222836),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF343D52)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 22),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}
