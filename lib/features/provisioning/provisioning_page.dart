import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import '../device/device_controller.dart';
import '../../core/network/hybrid_device_link.dart';
import 'ble_provisioner.dart';
import 'wifi_credentials.dart';
import 'wifi_password_field.dart';
import 'transport_bootstrap_policy.dart';

class ProvisioningPage extends StatefulWidget {
  const ProvisioningPage({
    super.key,
    required this.controller,
    required this.ble,
  });
  final DeviceController controller;
  final BleProvisioner ble;
  @override
  State<ProvisioningPage> createState() => _ProvisioningPageState();
}

class _ProvisioningPageState extends State<ProvisioningPage> {
  final ssid = TextEditingController(),
      password = TextEditingController(),
      ip = TextEditingController();
  final storage = const FlutterSecureStorage();
  StreamSubscription? scanSub, wifiSub;
  List<ScanResult> devices = [];
  BluetoothDevice? selected;
  bool scanning = false, savePassword = false;
  int wifiState = 0;
  TransportPreference preference = TransportPreference.wifiPreferred;
  String? message;

  @override
  void initState() {
    super.initState();
    _loadWifi();
    _loadTransportPreference();
    wifiSub = widget.ble.wifiStates.listen((value) {
      if (!mounted) {
        return;
      }
      setState(() {
        wifiState = value;
        message = [
          '未配置',
          'ESP32 正在连接 Wi-Fi',
          'ESP32 已接入 Wi-Fi',
          'Wi-Fi 连接失败',
        ][value.clamp(0, 3)];
      });
    });
  }

  Future<void> _loadTransportPreference() async {
    final saved = await storage.read(key: transportPreferenceStorageKey);
    final value = TransportPreference.values.where(
      (item) => item.name == saved,
    );
    if (!mounted) return;
    setState(
      () => preference = value.isEmpty
          ? TransportPreference.wifiPreferred
          : value.first,
    );
  }

  Future<void> _setTransportPreference(TransportPreference value) async {
    setState(() => preference = value);
    await storage.write(key: transportPreferenceStorageKey, value: value.name);
    try {
      if ((value == TransportPreference.blePreferred ||
              value == TransportPreference.bleOnly) &&
          !widget.ble.dataReady) {
        final remoteId = await storage.read(key: lastBleDeviceStorageKey);
        if (remoteId != null && remoteId.isNotEmpty) {
          try {
            await widget.ble.connect(BluetoothDevice.fromId(remoteId));
          } catch (_) {}
        }
      }
      await widget.controller.applyTransportPreference(
        value,
        reconnectWifiIfNeeded: value != TransportPreference.bleOnly,
      );
      if (!mounted) return;
      setState(() {
        message = switch (value) {
          TransportPreference.wifiPreferred => '已切换为 Wi-Fi 优先，BLE 回退',
          TransportPreference.blePreferred => '已切换为 BLE 优先，Wi-Fi 回退',
          TransportPreference.wifiOnly => '已切换为仅 Wi-Fi 通信',
          TransportPreference.bleOnly =>
            widget.ble.dataReady ? '已切换为仅 BLE 通信' : '仅 BLE 模式已启用，请先连接 ESP32 蓝牙',
        };
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => message = '切换通信方式失败：$error');
    }
  }

  Future<void> _useBleData() async {
    setState(() => message = '正在切换到 BLE 数据通信…');
    try {
      await widget.controller.activateBleTransport();
      if (mounted) setState(() => message = 'BLE 数据通信已连接');
    } catch (error) {
      if (mounted) setState(() => message = 'BLE 数据通信失败：$error');
    }
  }

  Future<void> _loadWifi() async {
    final permission = await Permission.locationWhenInUse.request();
    if (!permission.isGranted) {
      if (mounted) {
        setState(() => message = '无法自动读取当前 Wi-Fi 名称：请允许定位权限，或手动输入 SSID');
      }
      return;
    }
    try {
      final current = (await NetworkInfo().getWifiName())
          ?.replaceAll('"', '')
          .trim();
      if (!mounted) return;
      if (current == null || current.isEmpty || current == '<unknown ssid>') {
        setState(() => message = '未读取到当前 Wi-Fi 名称，请开启手机定位服务或手动输入 SSID');
      } else {
        setState(() {
          ssid.text = current;
          message = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => message = '读取 Wi-Fi 名称失败，请手动输入 SSID');
    }
  }

  Future<void> _scan() async {
    setState(() {
      scanning = true;
      message = null;
    });
    try {
      final stream = await widget.ble.scan();
      await scanSub?.cancel();
      scanSub = stream.listen((list) {
        if (mounted) {
          setState(() => devices = list);
        }
      });
      await Future<void>.delayed(const Duration(seconds: 8));
    } catch (error) {
      message = error.toString();
    } finally {
      if (mounted) {
        setState(() => scanning = false);
      }
    }
  }

  Future<void> _connectBle(ScanResult result) async {
    setState(() {
      selected = result.device;
      message = '正在建立加密蓝牙连接…';
    });
    try {
      await widget.ble.connect(result.device);
      await storage.write(
        key: lastBleDeviceStorageKey,
        value: result.device.remoteId.str,
      );
      if (preference == TransportPreference.blePreferred ||
          preference == TransportPreference.bleOnly) {
        await widget.controller.activateBleTransport();
        setState(() => message = '蓝牙已连接，BLE 数据通信已启用');
      } else {
        setState(() => message = '蓝牙已连接，可以发送 Wi-Fi 信息或启用 BLE 通信');
      }
    } catch (error) {
      setState(() => message = '蓝牙连接失败：$error');
    }
  }

  Future<void> _provision() async {
    FocusScope.of(context).unfocus();
    final validationError = validateWifiCredentials(ssid.text, password.text);
    if (validationError != null) {
      setState(() => message = validationError);
      return;
    }
    setState(() {
      wifiState = 1;
      message = '凭据发送中，等待 ESP32 连接 Wi-Fi…';
    });
    try {
      await widget.ble.sendCredentials(ssid.text.trim(), password.text);
      if (savePassword) {
        await storage.write(
          key: 'wifi:${ssid.text.trim()}',
          value: password.text,
        );
      }
    } catch (error) {
      final text = error.toString().replaceFirst('FormatException: ', '');
      setState(() => message = '发送失败：$text');
    }
  }

  Future<void> _discover() async {
    setState(() => message = '正在局域网内查找 ESP32…');
    try {
      final found = await widget.controller.discover();
      if (found.isEmpty) {
        setState(() => message = '未发现设备，可使用手动 IP');
        return;
      }
      ip.text = found.first.address.address;
      await widget.controller.connectDiscoveredManually(found.first);
      setState(() => message = '已连接 ${ip.text}');
    } catch (error) {
      setState(() => message = '发现或连接失败：$error');
    }
  }

  Future<void> _manualConnect() async {
    final value = ip.text.trim();
    if (InternetAddress.tryParse(value) == null) {
      setState(() => message = '请输入有效的 IPv4 地址');
      return;
    }
    try {
      await widget.controller.connectManually(value);
      setState(() => message = '已连接 $value');
    } catch (error) {
      setState(() => message = '连接失败：$error');
    }
  }

  @override
  void dispose() {
    scanSub?.cancel();
    wifiSub?.cancel();
    ssid.dispose();
    password.dispose();
    ip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 112),
    children: [
      _Panel(
        title: '1 · 选择 ESP32',
        icon: Icons.bluetooth_searching_rounded,
        child: Column(
          children: [
            if (devices.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  scanning ? '正在扫描附近设备…' : '点击扫描附近的 USBMON-ESP32S3',
                  textAlign: TextAlign.center,
                ),
              )
            else
              ...devices.map(
                (result) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(child: Icon(Icons.memory)),
                  title: Text(
                    result.advertisementData.advName.isEmpty
                        ? result.device.platformName
                        : result.advertisementData.advName,
                  ),
                  subtitle: Text(result.device.remoteId.str),
                  trailing: selected == result.device
                      ? const Icon(Icons.check_circle)
                      : Text('${result.rssi} dBm'),
                  onTap: () => _connectBle(result),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: scanning ? null : _scan,
              icon: scanning
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.radar),
              label: Text(scanning ? '扫描中' : '扫描附近设备'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _Panel(
        title: '2 · 发送 Wi-Fi',
        icon: Icons.wifi_rounded,
        child: Column(
          children: [
            TextField(
              controller: ssid,
              decoration: InputDecoration(
                labelText: 'Wi-Fi 名称（SSID）',
                prefixIcon: const Icon(Icons.router_outlined),
                suffixIcon: IconButton(
                  tooltip: '读取当前 Wi-Fi',
                  onPressed: _loadWifi,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ),
            ),
            const SizedBox(height: 12),
            WifiPasswordField(controller: password),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: savePassword,
              onChanged: (value) =>
                  setState(() => savePassword = value ?? false),
              title: const Text('加密保存在本机'),
              subtitle: const Text('Android 无法自动读取当前 Wi-Fi 密码'),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: selected == null ? null : _provision,
                icon: const Icon(Icons.send_rounded),
                label: const Text('通过 BLE 发送并连接'),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _Panel(
        title: '3 · 连接设备',
        icon: Icons.hub_outlined,
        child: Column(
          children: [
            DropdownButtonFormField<TransportPreference>(
              initialValue: preference,
              decoration: const InputDecoration(
                labelText: '通信方式',
                prefixIcon: Icon(Icons.swap_horiz_rounded),
              ),
              items: const [
                DropdownMenuItem(
                  value: TransportPreference.wifiPreferred,
                  child: Text('Wi-Fi 优先，BLE 回退'),
                ),
                DropdownMenuItem(
                  value: TransportPreference.blePreferred,
                  child: Text('BLE 优先，Wi-Fi 回退'),
                ),
                DropdownMenuItem(
                  value: TransportPreference.wifiOnly,
                  child: Text('仅 Wi-Fi'),
                ),
                DropdownMenuItem(
                  value: TransportPreference.bleOnly,
                  child: Text('仅 BLE'),
                ),
              ],
              onChanged: (value) {
                if (value != null) _setTransportPreference(value);
              },
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: selected == null ? null : _useBleData,
                icon: const Icon(Icons.bluetooth_connected_rounded),
                label: const Text('使用 BLE 数据通信'),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text('或使用局域网'),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: _discover,
                icon: const Icon(Icons.travel_explore),
                label: const Text('UDP 自动发现并连接'),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text('或'),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: ip,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'ESP32 IP',
                      hintText: '192.168.1.86',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: _manualConnect,
                  child: const Text('连接'),
                ),
              ],
            ),
          ],
        ),
      ),
      if (message != null)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: Card(
              key: ValueKey(message),
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(
                      wifiState == 2 ? Icons.check_circle : Icons.info_outline,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(message!)),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.icon, required this.child});
  final String title;
  final IconData icon;
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Text(title, style: Theme.of(context).textTheme.titleLarge),
            ],
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    ),
  );
}
