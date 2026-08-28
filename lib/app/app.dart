import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/network/hybrid_device_link.dart';
import '../features/device/device_controller.dart';
import '../features/device/device_page.dart';
import '../features/device/saved_device_store.dart';
import '../features/events/event_repository.dart';
import '../features/events/events_page.dart';
import '../features/ports/ports_page.dart';
import '../features/provisioning/ble_provisioner.dart';
import '../features/trends/trend_page.dart';
import '../features/ota/ota_controller.dart';
import '../features/provisioning/transport_bootstrap_policy.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'app_theme.dart';
import 'app_layout.dart';
import '../features/usb_topology/usb_topology_controller.dart';
import '../features/usb_topology/windows_usb_topology_service.dart';
import '../features/usb_topology/usb_port_mapping_codec.dart';

class UsbEnergyApp extends StatelessWidget {
  const UsbEnergyApp({super.key, required this.eventRepository});
  final EventRepository eventRepository;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'USB监测管家',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.industrial(),
    themeMode: ThemeMode.light,
    home: AppShell(eventRepository: eventRepository),
  );
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.eventRepository});
  final EventRepository eventRepository;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  late final DeviceController controller;
  late final BleProvisioner ble;
  late final OtaController ota;
  UsbTopologyController? usbTopology;
  static const _storage = FlutterSecureStorage();
  static const _usbMappingStorageKey = 'windows_vl822_port_mapping';
  static const _usbHubStorageKey = 'windows_usb_hub_id';
  bool _restoringConnection = false;
  int page = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ble = BleProvisioner();
    controller = DeviceController(
      HybridDeviceLink(ble),
      widget.eventRepository,
      const SecureSavedDeviceStore(FlutterSecureStorage()),
    );
    ota = OtaController(controller.link, controller);
    if (defaultTargetPlatform == TargetPlatform.windows) {
      const service = WindowsUsbTopologyService();
      usbTopology = UsbTopologyController(
        scan: service.scan,
        scanDiskIo: service.getDiskIo,
        loadMapping: () async => UsbPortMappingCodec.decode(
          await _storage.read(key: _usbMappingStorageKey),
        ),
        saveMapping: (mapping) => _storage.write(
          key: _usbMappingStorageKey,
          value: UsbPortMappingCodec.encode(mapping),
        ),
        loadHubId: () => _storage.read(key: _usbHubStorageKey),
        saveHubId: (hubId) =>
            _storage.write(key: _usbHubStorageKey, value: hubId),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => usbTopology?.start());
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreConnection());
  }

  Future<void> _restoreConnection() async {
    if (_restoringConnection || controller.isOnline) return;
    _restoringConnection = true;
    try {
      final savedPreference = await _storage.read(
        key: transportPreferenceStorageKey,
      );
      final matches = TransportPreference.values.where(
        (value) => value.name == savedPreference,
      );
      final preference = matches.isEmpty
          ? TransportPreference.wifiPreferred
          : matches.first;
      controller.setTransportPreference(preference);
      final plan = transportBootstrapPlan(preference);
      if (plan.tryBle) {
        final remoteId = await _storage.read(key: lastBleDeviceStorageKey);
        if (remoteId != null && remoteId.isNotEmpty) {
          try {
            await ble.connect(BluetoothDevice.fromId(remoteId));
            await controller.activateBleTransport();
            return;
          } catch (_) {}
        }
      }
      await controller.applyTransportPreference(
        preference,
        reconnectWifiIfNeeded: plan.tryWifiAfterBleFailure,
      );
    } finally {
      _restoringConnection = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _restoreConnection();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ota.dispose();
    controller.dispose();
    ble.dispose();
    usbTopology?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      PortsPage(controller: controller, usbTopology: usbTopology),
      TrendPage(controller: controller),
      EventsPage(controller: controller),
      DevicePage(controller: controller, ble: ble, ota: ota),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = AppLayout.useNavigationRail(constraints.maxWidth);
        final content = IndexedStack(index: page, children: pages);
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('USB监测管家'),
                AnimatedBuilder(
                  animation: controller,
                  builder: (_, __) => Text(
                    controller.isOnline
                        ? 'VL822 · ${controller.activeTransportLabel} · ${controller.latencyMs ?? '--'} ms'
                        : controller.connectionStatus,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ],
            ),
            actions: [
              AnimatedBuilder(
                animation: controller,
                builder: (_, __) => Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Icon(
                    controller.isOnline
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_off_outlined,
                  ),
                ),
              ),
            ],
          ),
          body: useRail
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: page,
                      onDestinationSelected: (v) => setState(() => page = v),
                      labelType: NavigationRailLabelType.all,
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(Icons.space_dashboard_outlined),
                          selectedIcon: Icon(Icons.space_dashboard_rounded),
                          label: Text('总览'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.show_chart_rounded),
                          label: Text('曲线'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.notifications_none_rounded),
                          selectedIcon: Icon(Icons.notifications_rounded),
                          label: Text('事件'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.settings_outlined),
                          selectedIcon: Icon(Icons.settings_rounded),
                          label: Text('设备'),
                        ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: content),
                  ],
                )
              : content,
          bottomNavigationBar: useRail
              ? null
              : NavigationBar(
                  selectedIndex: page,
                  onDestinationSelected: (v) => setState(() => page = v),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.space_dashboard_outlined),
                      selectedIcon: Icon(Icons.space_dashboard_rounded),
                      label: '总览',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.show_chart_rounded),
                      label: '曲线',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.notifications_none_rounded),
                      selectedIcon: Icon(Icons.notifications_rounded),
                      label: '事件',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.settings_outlined),
                      selectedIcon: Icon(Icons.settings_rounded),
                      label: '设备',
                    ),
                  ],
                ),
        );
      },
    );
  }
}
