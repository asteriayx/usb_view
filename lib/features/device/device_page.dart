import 'package:flutter/material.dart';
import '../provisioning/ble_provisioner.dart';
import '../provisioning/provisioning_page.dart';
import '../settings/settings_page.dart';
import 'device_controller.dart';
import '../ota/ota_controller.dart';
import '../ota/ota_page.dart';

class DevicePage extends StatelessWidget {
  const DevicePage({
    super.key,
    required this.controller,
    required this.ble,
    required this.ota,
  });
  final DeviceController controller;
  final BleProvisioner ble;
  final OtaController ota;
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TabBar(
            tabs: [
              Tab(text: '设备状态'),
              Tab(text: 'BLE 配网'),
              Tab(text: '固件升级'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            children: [
              SettingsPage(controller: controller),
              ProvisioningPage(controller: controller, ble: ble),
              OtaPage(controller: ota),
            ],
          ),
        ),
      ],
    ),
  );
}
