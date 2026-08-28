bool shouldRefreshBleGattCache({
  required bool isAndroid,
  required bool hasCommandRx,
  required bool hasDataTx,
}) =>
    isAndroid && (!hasCommandRx || !hasDataTx);
