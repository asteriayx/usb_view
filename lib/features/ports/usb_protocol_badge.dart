import 'package:flutter/material.dart';
import '../usb_topology/usb_connection.dart';

class UsbProtocolBadge extends StatelessWidget {
  const UsbProtocolBadge({super.key, required this.port});
  final UsbPortConnection? port;

  String _formatBytesPerSec(int bytes) {
    if (bytes <= 0) return '0 B/s';
    if (bytes >= 1073741824) return '${(bytes / 1073741824).toStringAsFixed(1)} GB/s';
    if (bytes >= 1048576) return '${(bytes / 1048576).toStringAsFixed(1)} MB/s';
    if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB/s';
    return '$bytes B/s';
  }

  @override
  Widget build(BuildContext context) {
    final connection = port;
    final connected = connection?.connected ?? false;
    final speed = connection?.speed ?? UsbLinkSpeed.unknown;
    final title = connection == null ? '协议待读取' : speed.protocolLabel;
    final hasIo = connected && connection != null;
    final detail = connection == null
        ? 'Windows USB 拓扑未匹配'
        : connected
        ? [
            speed.rateLabel,
            if (connection.deviceName.isNotEmpty) connection.deviceName,
          ].join(' · ')
        : '物理端口 ${connection.hubPortNumber}';
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: connected
            ? scheme.primaryContainer.withValues(alpha: .42)
            : scheme.surfaceContainerHighest.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            connected ? Icons.usb_rounded : Icons.usb_off_rounded,
            size: 18,
            color: connected ? scheme.primary : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (hasIo)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '↑ ${_formatBytesPerSec(connection!.writeBytesPerSec)}'
                      '  ↓ ${_formatBytesPerSec(connection.readBytesPerSec)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
