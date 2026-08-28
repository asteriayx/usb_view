#include "usb_topology_channel.h"

#include <windows.h>
#include <setupapi.h>
#include <usbioctl.h>
#include <devioctl.h>
#include <ntdddisk.h>
#include <cfgmgr32.h>

#include <algorithm>
#include <cctype>
#include <iomanip>
#include <memory>
#include <sstream>
#include <string>
#include <vector>

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

namespace {

constexpr GUID kUsbHubInterface = {
    0xf18a0e88,
    0xc30c,
    0x11d0,
    {0x88, 0x15, 0x00, 0xa0, 0xc9, 0x06, 0xbe, 0xd8}};

std::string Utf8(const std::wstring& value) {
  if (value.empty()) return {};
  const int size = WideCharToMultiByte(CP_UTF8, 0, value.data(),
                                       static_cast<int>(value.size()), nullptr,
                                       0, nullptr, nullptr);
  if (size <= 0) return {};
  std::string output(static_cast<size_t>(size), '\0');
  WideCharToMultiByte(CP_UTF8, 0, value.data(),
                      static_cast<int>(value.size()), output.data(), size,
                      nullptr, nullptr);
  return output;
}

std::wstring DeviceProperty(HDEVINFO devices, SP_DEVINFO_DATA* device,
                            DWORD property) {
  DWORD type = 0;
  DWORD needed = 0;
  SetupDiGetDeviceRegistryPropertyW(devices, device, property, &type, nullptr,
                                    0, &needed);
  if (needed == 0) return {};
  std::vector<BYTE> data(needed + sizeof(wchar_t), 0);
  if (!SetupDiGetDeviceRegistryPropertyW(devices, device, property, &type,
                                         data.data(), needed, nullptr)) {
    return {};
  }
  return reinterpret_cast<const wchar_t*>(data.data());
}

int ParseHexId(const std::wstring& hardware_id, const wchar_t* marker) {
  std::wstring upper = hardware_id;
  std::transform(upper.begin(), upper.end(), upper.begin(), towupper);
  const std::wstring key(marker);
  const size_t position = upper.find(key);
  if (position == std::wstring::npos || position + key.size() + 4 > upper.size()) {
    return 0;
  }
  try {
    return std::stoi(upper.substr(position + key.size(), 4), nullptr, 16);
  } catch (...) {
    return 0;
  }
}

std::string SpeedName(UCHAR speed, HANDLE hub, ULONG port) {
  USB_NODE_CONNECTION_INFORMATION_EX_V2 v2{};
  v2.ConnectionIndex = port;
  v2.Length = sizeof(v2);
  v2.SupportedUsbProtocols.Usb110 = 1;
  v2.SupportedUsbProtocols.Usb200 = 1;
  v2.SupportedUsbProtocols.Usb300 = 1;
  DWORD returned = 0;
  if (DeviceIoControl(hub, IOCTL_USB_GET_NODE_CONNECTION_INFORMATION_EX_V2,
                      &v2, sizeof(v2), &v2, sizeof(v2), &returned, nullptr)) {
    if (v2.Flags.DeviceIsOperatingAtSuperSpeedPlusOrHigher) {
      return "superSpeedPlus";
    }
    if (v2.Flags.DeviceIsOperatingAtSuperSpeedOrHigher) {
      return "superSpeed";
    }
  }
  switch (speed) {
    case UsbLowSpeed:
      return "low";
    case UsbFullSpeed:
      return "full";
    case UsbHighSpeed:
      return "high";
    case UsbSuperSpeed:
      return "superSpeed";
    default:
      return "unknown";
  }
}

std::string DeviceLabel(USHORT vendor_id, USHORT product_id) {
  if (vendor_id == 0 && product_id == 0) return {};
  std::ostringstream label;
  label << "VID " << std::uppercase << std::hex << std::setw(4)
        << std::setfill('0') << vendor_id << " · PID " << std::setw(4)
        << product_id;
  return label.str();
}

flutter::EncodableList ReadHubPorts(const std::wstring& path,
                                    ULONG port_count) {
  flutter::EncodableList ports;
  HANDLE hub = CreateFileW(path.c_str(), GENERIC_WRITE, FILE_SHARE_WRITE,
                           nullptr, OPEN_EXISTING, 0, nullptr);
  if (hub == INVALID_HANDLE_VALUE) {
    hub = CreateFileW(path.c_str(), 0, FILE_SHARE_READ | FILE_SHARE_WRITE,
                      nullptr, OPEN_EXISTING, 0, nullptr);
  }
  if (hub == INVALID_HANDLE_VALUE) return ports;

  for (ULONG port = 1; port <= port_count; ++port) {
    std::vector<BYTE> connection_buffer(
        sizeof(USB_NODE_CONNECTION_INFORMATION_EX) +
            30 * sizeof(USB_PIPE_INFO),
        0);
    auto* connection = reinterpret_cast<USB_NODE_CONNECTION_INFORMATION_EX*>(
        connection_buffer.data());
    connection->ConnectionIndex = port;
    DWORD returned = 0;
    const bool queried = DeviceIoControl(
                             hub,
                             IOCTL_USB_GET_NODE_CONNECTION_INFORMATION_EX,
                             connection, static_cast<DWORD>(connection_buffer.size()),
                             connection, static_cast<DWORD>(connection_buffer.size()),
                             &returned, nullptr) != FALSE;
    const bool connected =
        queried && connection->ConnectionStatus == DeviceConnected;
    flutter::EncodableMap item;
    item[flutter::EncodableValue("port")] =
        flutter::EncodableValue(static_cast<int>(port));
    item[flutter::EncodableValue("connected")] =
        flutter::EncodableValue(connected);
    item[flutter::EncodableValue("speed")] = flutter::EncodableValue(
        connected ? SpeedName(connection->Speed, hub, port) : "disconnected");
    const int vendor_id = connected ? connection->DeviceDescriptor.idVendor : 0;
    const int product_id = connected ? connection->DeviceDescriptor.idProduct : 0;
    item[flutter::EncodableValue("vendorId")] = flutter::EncodableValue(vendor_id);
    item[flutter::EncodableValue("productId")] = flutter::EncodableValue(product_id);
    item[flutter::EncodableValue("deviceName")] = flutter::EncodableValue(
        DeviceLabel(static_cast<USHORT>(vendor_id),
                    static_cast<USHORT>(product_id)));
    ports.emplace_back(item);
  }
  CloseHandle(hub);
  return ports;
}

flutter::EncodableList ScanUsbHubs() {
  flutter::EncodableList hubs;
  HDEVINFO devices = SetupDiGetClassDevsW(
      &kUsbHubInterface, nullptr, nullptr,
      DIGCF_PRESENT | DIGCF_DEVICEINTERFACE);
  if (devices == INVALID_HANDLE_VALUE) return hubs;

  for (DWORD index = 0;; ++index) {
    SP_DEVICE_INTERFACE_DATA interface_data{};
    interface_data.cbSize = sizeof(interface_data);
    if (!SetupDiEnumDeviceInterfaces(devices, nullptr, &kUsbHubInterface,
                                     index, &interface_data)) {
      if (GetLastError() == ERROR_NO_MORE_ITEMS) break;
      continue;
    }
    DWORD needed = 0;
    SetupDiGetDeviceInterfaceDetailW(devices, &interface_data, nullptr, 0,
                                     &needed, nullptr);
    if (needed == 0) continue;
    std::vector<BYTE> detail_buffer(needed, 0);
    auto* detail = reinterpret_cast<SP_DEVICE_INTERFACE_DETAIL_DATA_W*>(
        detail_buffer.data());
    detail->cbSize = sizeof(SP_DEVICE_INTERFACE_DETAIL_DATA_W);
    SP_DEVINFO_DATA device_data{};
    device_data.cbSize = sizeof(device_data);
    if (!SetupDiGetDeviceInterfaceDetailW(devices, &interface_data, detail,
                                          needed, nullptr, &device_data)) {
      continue;
    }
    const std::wstring path(detail->DevicePath);
    HANDLE hub_handle =
        CreateFileW(path.c_str(), GENERIC_WRITE, FILE_SHARE_WRITE, nullptr,
                    OPEN_EXISTING, 0, nullptr);
    if (hub_handle == INVALID_HANDLE_VALUE) {
      hub_handle = CreateFileW(path.c_str(), 0,
                               FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr,
                               OPEN_EXISTING, 0, nullptr);
    }
    if (hub_handle == INVALID_HANDLE_VALUE) continue;
    USB_NODE_INFORMATION node{};
    node.NodeType = UsbHub;
    DWORD returned = 0;
    const bool node_ok =
        DeviceIoControl(hub_handle, IOCTL_USB_GET_NODE_INFORMATION, &node,
                        sizeof(node), &node, sizeof(node), &returned, nullptr) != FALSE;
    CloseHandle(hub_handle);
    if (!node_ok) continue;

    const std::wstring hardware_id =
        DeviceProperty(devices, &device_data, SPDRP_HARDWAREID);
    std::wstring name = DeviceProperty(devices, &device_data, SPDRP_FRIENDLYNAME);
    if (name.empty()) name = DeviceProperty(devices, &device_data, SPDRP_DEVICEDESC);
    flutter::EncodableMap item;
    item[flutter::EncodableValue("id")] = flutter::EncodableValue(Utf8(path));
    item[flutter::EncodableValue("name")] = flutter::EncodableValue(Utf8(name));
    item[flutter::EncodableValue("vendorId")] =
        flutter::EncodableValue(ParseHexId(hardware_id, L"VID_"));
    item[flutter::EncodableValue("productId")] =
        flutter::EncodableValue(ParseHexId(hardware_id, L"PID_"));
    const ULONG count = node.u.HubInformation.HubDescriptor.bNumberOfPorts;
    item[flutter::EncodableValue("ports")] =
        flutter::EncodableValue(ReadHubPorts(path, count));
    hubs.emplace_back(item);
  }
  SetupDiDestroyDeviceInfoList(devices);
  return hubs;
}

// ---- Disk I/O Stats ----

constexpr GUID kDiskClassGuid = {
    0x4d36e967, 0xe325, 0x11ce,
    {0xbf, 0xc1, 0x08, 0x00, 0x2b, 0xe1, 0x03, 0x18}};

struct DiskIoInfo {
  int disk_number;
  uint64_t read_bytes;
  uint64_t write_bytes;
  std::wstring device_instance_id;
  std::string vid_pid;  // e.g. "VID_0951&PID_1666" from parent USB device
};

// Walk up device tree to find a USB parent with VID/PID
std::string FindUsbVidPid(DEVINST devInst) {
  DEVINST current = devInst;
  for (int depth = 0; depth < 10; ++depth) {
    DEVINST parent = 0;
    if (CM_Get_Parent(&parent, current, 0) != CR_SUCCESS) break;
    current = parent;
    wchar_t id[MAX_PATH] = {};
    if (CM_Get_Device_IDW(current, id, MAX_PATH, 0) != CR_SUCCESS) continue;
    std::wstring idStr(id);
    // Look for VID_XXXX&PID_XXXX pattern (USB devices)
    auto vidPos = idStr.find(L"VID_");
    auto pidPos = idStr.find(L"PID_");
    if (vidPos != std::wstring::npos && pidPos != std::wstring::npos) {
      // Extract VID
      auto vidEnd = idStr.find(L'&', vidPos);
      std::wstring vid = idStr.substr(vidPos, vidEnd - vidPos);
      // Extract PID
      auto pidEnd = idStr.find(L'\\', pidPos);
      if (pidEnd == std::wstring::npos) pidEnd = idStr.find(L'&', pidPos);
      if (pidEnd == std::wstring::npos) pidEnd = idStr.length();
      std::wstring pid = idStr.substr(pidPos, pidEnd - pidPos);
      // Convert to narrow string (ASCII-safe: VID/PID are hex digits)
      auto widen = [](const std::wstring& ws) -> std::string {
        std::string s;
        s.reserve(ws.size());
        for (wchar_t c : ws) s.push_back(static_cast<char>(c));
        return s;
      };
      return widen(vid) + "&" + widen(pid);
    }
  }
  return {};
}

std::vector<DiskIoInfo> ReadAllDiskIo() {
  std::vector<DiskIoInfo> result;
  HDEVINFO devices = SetupDiGetClassDevsW(
      &kDiskClassGuid, nullptr, nullptr, DIGCF_PRESENT);
  if (devices == INVALID_HANDLE_VALUE) return result;

  for (DWORD i = 0;; ++i) {
    SP_DEVINFO_DATA dev{};
    dev.cbSize = sizeof(dev);
    if (!SetupDiEnumDeviceInfo(devices, i, &dev)) {
      if (GetLastError() == ERROR_NO_MORE_ITEMS) break;
      continue;
    }
    // Extract device instance ID
    DWORD inst_len = 0;
    CM_Get_Device_ID_Size(&inst_len, dev.DevInst, 0);
    if (inst_len == 0) continue;
    std::wstring inst_id(inst_len, L'\0');
    CM_Get_Device_IDW(dev.DevInst, inst_id.data(), inst_len, 0);
    inst_id.resize(wcslen(inst_id.c_str()));

    // Find disk number by matching device number
    int disk_num = -1;
    std::wstring hw_id = DeviceProperty(devices, &dev, SPDRP_HARDWAREID);
    if (hw_id.empty()) continue;
    // Enumerate PhysicalDriveN to find matching device
    for (int n = 0; n < 64; ++n) {
      std::wstring drive_path = L"\\\\.\\PhysicalDrive" + std::to_wstring(n);
      HANDLE h = CreateFileW(drive_path.c_str(), 0,
                             FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr,
                             OPEN_EXISTING, 0, nullptr);
      if (h == INVALID_HANDLE_VALUE) continue;
      STORAGE_DEVICE_NUMBER dev_num{};
      DWORD ret = 0;
      bool ok = DeviceIoControl(h, IOCTL_STORAGE_GET_DEVICE_NUMBER,
                                nullptr, 0, &dev_num, sizeof(dev_num),
                                &ret, nullptr) != FALSE;
      CloseHandle(h);
      if (ok && static_cast<int>(dev_num.DeviceNumber) == i) {
        disk_num = n;
        break;
      }
    }
    if (disk_num < 0) continue;

    // Find parent USB device's VID/PID (may be empty for non-USB disks)
    std::string vid_pid = FindUsbVidPid(dev.DevInst);

    // Read I/O performance counters
    std::wstring drive_path = L"\\\\.\\PhysicalDrive" + std::to_wstring(disk_num);
    HANDLE h = CreateFileW(drive_path.c_str(), 0,
                           FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr,
                           OPEN_EXISTING, 0, nullptr);
    if (h == INVALID_HANDLE_VALUE) continue;
    DISK_PERFORMANCE perf{};
    DWORD ret = 0;
    bool ok = DeviceIoControl(h, IOCTL_DISK_PERFORMANCE,
                              nullptr, 0, &perf, sizeof(perf),
                              &ret, nullptr) != FALSE;
    CloseHandle(h);
    if (ok) {
      DiskIoInfo info;
      info.disk_number = disk_num;
      info.read_bytes = static_cast<uint64_t>(perf.BytesRead.QuadPart);
      info.write_bytes = static_cast<uint64_t>(perf.BytesWritten.QuadPart);
      info.device_instance_id = inst_id;
      info.vid_pid = vid_pid;
      result.push_back(info);
    }
  }
  SetupDiDestroyDeviceInfoList(devices);
  return result;
}

flutter::EncodableList ScanDiskIo() {
  auto disks = ReadAllDiskIo();
  flutter::EncodableList list;
  for (const auto& d : disks) {
    flutter::EncodableMap item;
    item[flutter::EncodableValue("disk")] = d.disk_number;
    item[flutter::EncodableValue("readBytes")] =
        static_cast<int64_t>(d.read_bytes);
    item[flutter::EncodableValue("writeBytes")] =
        static_cast<int64_t>(d.write_bytes);
    item[flutter::EncodableValue("instanceId")] =
        flutter::EncodableValue(Utf8(d.device_instance_id));
    item[flutter::EncodableValue("vidPid")] =
        flutter::EncodableValue(d.vid_pid);
    list.push_back(item);
  }
  return list;
}

}  // namespace

void RegisterUsbTopologyChannel(flutter::BinaryMessenger* messenger) {
  auto channel = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "usb_monitor/windows_usb",
      &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() == "scanUsbHubs") {
          result->Success(flutter::EncodableValue(ScanUsbHubs()));
          return;
        }
        if (call.method_name() == "getDiskIo") {
          result->Success(flutter::EncodableValue(ScanDiskIo()));
          return;
        }
        result->NotImplemented();
      });
  channel.release();
}
