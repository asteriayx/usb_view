# USB监测管家

Android 与 Windows Flutter 客户端，用于 ESP32-S3 四端口 USB 电源监控与控制。

## 使用流程

1. 在“配网”页允许附近设备和定位权限，扫描并选择 `USBMON-ESP32S3`。
2. 填写 Wi-Fi SSID 和密码，通过 BLE 发送给 ESP32。Android 可以读取当前 SSID，但不能读取当前 Wi-Fi 密码。
3. ESP32 联网后点击“UDP 自动发现并连接”；发现失败时手动输入 ESP32 IPv4 地址。
4. “端口”页显示四路 V/A/W、负载、传感器、输出及故障状态；“控制”页执行独立或全部端口控制。

## 固件协议

- BLE 服务：`7d610001-6d9f-4fc0-9f35-3b34f347b700`
- UDP 发现端口：9993
- TCP 控制与遥测端口：8015
- 二进制帧：`55 AA`、版本 1、小端字段、CRC16/CCITT-FALSE
- 电压、电流和功率按固件百分之一单位换算并显示为 V、A、W，两位小数。

## 构建

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter build windows --release
```

发布包位于 `build/app/outputs/flutter-apk/app-release.apk`。当前工程为方便现场测试使用 Flutter 默认调试签名生成 release 包；正式上架前应替换为私有发布签名。

## Windows 版本

- Windows 程序位于 `build/windows/x64/runner/Release/usb_monitor.exe`，发布时必须携带同目录的 DLL 和 `data` 文件夹。
- Windows 总览页通过系统 USB Hub API 读取 VL822 四个下行口的真实连接等级，显示 USB 1.x、USB 2.0、USB 3.x、USB 3.2 和当前协商速率。
- USB 协议数据来自电脑本机；V/A/W、负载、故障和端口控制仍来自 ESP32。两部分互不依赖，ESP 离线时协议仍可刷新，但控制不可用。
- 默认按 VL822 物理口 1–4 对应监测端口 1–4；如硬件布线顺序不同，可点击“校准端口映射”保存对应关系。
- 局域网 UDP/TCP、手动 IP、BLE、曲线、事件、控制和 OTA 复用 Android 版本通信协议。Windows 防火墙首次提示时需允许专用网络访问，才能使用 UDP 自动发现。
