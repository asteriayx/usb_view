# BLE Online Control Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Keep the App online and controls enabled whenever BLE is the active, usable data transport, without Wi-Fi retry state overriding it.

**Architecture:** `HybridDeviceLink` remains the source of transport connectivity and publishes a connected state whenever it activates a usable fallback. `DeviceController` reconciles its business phase from valid BLE traffic and refuses to schedule Wi-Fi recovery while BLE is usable. UI continues to consume the single `isOnline` property.

**Tech Stack:** Flutter, Dart, flutter_blue_plus, flutter_test

---

### Task 1: Define BLE online reconciliation policy

**Files:**
- Create: `lib/features/device/transport_online_policy.dart`
- Create: `test/features/device/transport_online_policy_test.dart`

- [ ] **Step 1: Write the failing policy tests**

Test that an active and connected BLE transport restores online state and suppresses network recovery, while disconnected BLE and Wi-Fi behavior remain unchanged.

- [ ] **Step 2: Verify the tests fail**

Run: `D:\flutter\bin\flutter.bat test test\features\device\transport_online_policy_test.dart`

Expected: compilation failure because `transport_online_policy.dart` does not exist.

- [ ] **Step 3: Implement the policy**

Expose pure functions that accept `ActiveTransport?` and `linkConnected`, returning true only for a usable active BLE transport.

- [ ] **Step 4: Verify the focused tests pass**

Run the focused test command again and expect all tests to pass.

### Task 2: Publish correct fallback connectivity

**Files:**
- Modify: `lib/core/network/hybrid_device_link.dart`
- Test: `test/core/network/hybrid_transport_state_policy_test.dart`

- [ ] **Step 1: Write failing fallback-state tests**

Test a pure fallback decision helper: Wi-Fi disconnect plus available BLE chooses BLE and remains connected; BLE disconnect plus available Wi-Fi chooses Wi-Fi and remains connected; neither available becomes disconnected.

- [ ] **Step 2: Verify the tests fail**

Run: `D:\flutter\bin\flutter.bat test test\core\network\hybrid_transport_state_policy_test.dart`

Expected: failure because the fallback decision helper is absent.

- [ ] **Step 3: Implement and apply the fallback decision**

When either listener switches to a usable fallback, publish `DeviceLinkState.connected` after `activeTransportChanges`. Publish disconnected only when no permitted fallback exists.

- [ ] **Step 4: Verify focused tests pass**

Run the focused test command and expect all tests to pass.

### Task 3: Reconcile controller phase from BLE traffic

**Files:**
- Modify: `lib/features/device/device_controller.dart`
- Test: `test/features/device/transport_online_policy_test.dart`

- [ ] **Step 1: Add failing policy cases**

Test that usable BLE suppresses `_scheduleRetry` semantics and permits a waiting controller phase to restore online when valid traffic arrives.

- [ ] **Step 2: Verify new cases fail**

Run the focused policy test and expect the new assertions to fail.

- [ ] **Step 3: Apply reconciliation at state boundaries**

Before automatic recovery and retry scheduling, restore `online` when the active BLE link is usable. In `_acceptSnapshot`, cancel the retry timer, invalidate an in-flight Wi-Fi recovery generation, and restore `online` for valid BLE traffic. Change the online status copy to use `activeTransportLabel` instead of the fixed TCP label.

- [ ] **Step 4: Verify focused tests pass**

Run the focused policy test and expect all tests to pass.

### Task 4: Full verification and release APK

**Files:**
- Output: `build/app/outputs/flutter-apk/app-release.apk`

- [ ] **Step 1: Run all tests**

Run: `D:\flutter\bin\flutter.bat test`

Expected: all tests pass.

- [ ] **Step 2: Run static analysis**

Run: `D:\flutter\bin\flutter.bat analyze`

Expected: `No issues found!`

- [ ] **Step 3: Build Android release APK**

Run: `D:\flutter\bin\flutter.bat build apk --release`

Expected: release APK generated successfully.

- [ ] **Step 4: Report device verification steps**

Install the new APK, select BLE-only or BLE-preferred, connect BLE, keep phone Wi-Fi disabled, confirm live telemetry, port/LED controls, online label, and BLE disconnect fallback behavior.
