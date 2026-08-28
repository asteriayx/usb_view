import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'ota_controller.dart';
import 'ota_package_parser.dart';
import 'ota_progress.dart';

class OtaPage extends StatefulWidget {
  const OtaPage({super.key, required this.controller});
  final OtaController controller;
  @override
  State<OtaPage> createState() => _OtaPageState();
}

class _OtaPageState extends State<OtaPage> {
  String? localError;

  Future<void> _pick() async {
    setState(() => localError = null);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['bin'],
        allowMultiple: false,
        withData: false,
      );
      final path = result?.files.single.path;
      if (path == null) return;
      widget.controller.selectPackage(await OtaPackageParser.parse(path));
    } catch (error) {
      setState(() => localError = error.toString());
    }
  }

  Future<void> _start() async {
    final package = widget.controller.package;
    if (package == null) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认无线升级'),
        content: Text(
          '升级到 ${package.version}？\n\n升级期间四个 USB 端口会断电，'
          '请保持手机与设备在同一 Wi-Fi，并不要切断 ESP32 电源。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('开始升级'),
          ),
        ],
      ),
    );
    if (accepted != true) return;
    try {
      await widget.controller.start();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      final package = controller.package;
      final progress = controller.progress;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.primaryContainer.withValues(alpha: .55),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.system_update_alt_rounded, size: 32),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '局域网安全升级',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: controller.running ? null : _pick,
                    icon: const Icon(Icons.folder_open_rounded),
                    label: Text(package == null ? '选择本地签名固件' : '重新选择固件'),
                  ),
                  if (package != null) ...[
                    const SizedBox(height: 16),
                    _Detail(label: '目标型号', value: package.model),
                    _Detail(label: '固件版本', value: package.version),
                    _Detail(label: '镜像大小', value: _size(package.imageSize)),
                    _Detail(
                      label: 'SHA-256',
                      value: package.sha256Hex,
                      mono: true,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (progress.phase != OtaTransferPhase.idle &&
              progress.phase != OtaTransferPhase.ready) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _phase(progress.phase),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '${(progress.fraction * 100).clamp(0, 100).toStringAsFixed(1)}%',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value:
                          progress.phase == OtaTransferPhase.verifying ||
                              progress.phase == OtaTransferPhase.rebooting
                          ? null
                          : progress.fraction.clamp(0, 1),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${_size(progress.confirmedBytes)} / ${_size(progress.totalBytes)}'
                      '${progress.bytesPerSecond > 0 ? '  ·  ${_size(progress.bytesPerSecond.round())}/s' : ''}',
                    ),
                    if (progress.message != null) ...[
                      const SizedBox(height: 8),
                      Text(progress.message!),
                    ],
                  ],
                ),
              ),
            ),
          ],
          if (localError != null) ...[
            const SizedBox(height: 12),
            Text(
              localError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 18),
          if (controller.running)
            OutlinedButton.icon(
              onPressed: controller.cancel,
              icon: const Icon(Icons.stop_circle_outlined),
              label: const Text('安全取消升级'),
            )
          else
            FilledButton.icon(
              onPressed: package == null ? null : _start,
              icon: const Icon(Icons.rocket_launch_outlined),
              label: const Text('校验并开始升级'),
            ),
        ],
      );
    },
  );

  static String _size(int bytes) => bytes >= 1024 * 1024
      ? '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB'
      : '${(bytes / 1024).toStringAsFixed(1)} KB';
  static String _phase(OtaTransferPhase value) => switch (value) {
    OtaTransferPhase.uploading => '正在传输固件',
    OtaTransferPhase.verifying => '设备正在校验签名',
    OtaTransferPhase.rebooting => '等待设备重启',
    OtaTransferPhase.success => '上传成功',
    OtaTransferPhase.cancelled => '升级已取消',
    OtaTransferPhase.failed => '升级失败',
    _ => '准备升级',
  };
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value, this.mono = false});
  final String label, value;
  final bool mono;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontFamily: mono ? 'monospace' : null,
              fontSize: mono ? 11 : null,
            ),
          ),
        ),
      ],
    ),
  );
}
