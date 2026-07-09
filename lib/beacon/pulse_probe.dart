import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Connectivity helper with a real DNS probe on top of the adapter
/// state. Captive portals / VPNs bringing an interface up before the
/// tunnel resolves DNS otherwise look "online" but every fetch fails.
///
/// Notes vs. the raw connectivity_plus API:
///   * Treats `vpn`, `bluetooth` and `other` as valid interfaces —
///     otherwise VPN users flicker offline on every reconnect.
///   * Uses a 7 s DNS timeout — real "no route" errors return
///     `SocketException` instantly, so the higher ceiling only kicks
///     in on genuinely slow tunnels.
class PulseProbe {
  PulseProbe({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  static const Set<ConnectivityResult> _liveInterfaces = <ConnectivityResult>{
    ConnectivityResult.wifi,
    ConnectivityResult.mobile,
    ConnectivityResult.ethernet,
    ConnectivityResult.vpn,
    ConnectivityResult.bluetooth,
    ConnectivityResult.other,
  };

  /// Combined adapter + DNS check. Returns `false` when the device
  /// says it has an interface but DNS cannot reach the public net.
  Future<bool> hasReach() async {
    final List<ConnectivityResult> states =
        await _connectivity.checkConnectivity();
    final bool anyLive = states.any(_liveInterfaces.contains);
    if (!anyLive) return false;

    try {
      final List<InternetAddress> answer = await InternetAddress
          .lookup('cloudflare.com')
          .timeout(const Duration(seconds: 7));
      return answer.isNotEmpty && answer.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Stream<List<ConnectivityResult>> get pulse =>
      _connectivity.onConnectivityChanged;
}
