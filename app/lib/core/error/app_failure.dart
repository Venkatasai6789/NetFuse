import 'package:flutter/foundation.dart';

/// All typed failures in NetFuse. Matches FLOW §6.2 exhaustively.
/// Raw exception text NEVER crosses into AppFailure or UI.
@immutable
sealed class AppFailure {
  const AppFailure(this.code, {this.context = const {}});

  final String code;
  final Map<String, String> context;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other.runtimeType == runtimeType &&
          other is AppFailure &&
          other.code == code &&
          mapEquals(other.context, context));

  @override
  int get hashCode => Object.hash(runtimeType, code, Object.hashAll(context.entries));
}

final class NoUsableLinks extends AppFailure {
  const NoUsableLinks({super.context}) : super('NET-001');
}

final class OnlyOneLink extends AppFailure {
  const OnlyOneLink({super.context}) : super('NET-002');
}

final class LinkNoInternet extends AppFailure {
  const LinkNoInternet({this.linkId, super.context}) : super('NET-003');
  final String? linkId;
}

final class VpnPermissionDenied extends AppFailure {
  const VpnPermissionDenied({super.context}) : super('VPN-001');
}

final class VpnRevoked extends AppFailure {
  const VpnRevoked({super.context}) : super('VPN-002');
}

final class ServerUnreachable extends AppFailure {
  const ServerUnreachable({this.exhausted = false, super.context}) : super('SRV-001');
  final bool exhausted;
}

final class AuthExpired extends AppFailure {
  const AuthExpired({super.context}) : super('SRV-002');
}

final class ServerBusy extends AppFailure {
  const ServerBusy({super.context}) : super('SRV-003');
}

final class QuotaExceeded extends AppFailure {
  const QuotaExceeded({this.resetAt, super.context}) : super('SRV-004');
  final String? resetAt;
}

final class HandshakeRejected extends AppFailure {
  const HandshakeRejected({super.context}) : super('SEC-001');
}

final class ServiceKilled extends AppFailure {
  const ServiceKilled({super.context}) : super('SYS-001');
}

final class CrashRecovered extends AppFailure {
  const CrashRecovered({super.context}) : super('SYS-002');
}

final class BondingSlowerThanSingle extends AppFailure {
  const BondingSlowerThanSingle({this.reason, super.context}) : super('PERF-001');
  final String? reason;
}

final class UsbAdapterNotRecognised extends AppFailure {
  const UsbAdapterNotRecognised({super.context}) : super('USB-001');
}

final class BluetoothPanFailed extends AppFailure {
  const BluetoothPanFailed({super.context}) : super('BT-001');
}

final class BoostSourceInvalid extends AppFailure {
  const BoostSourceInvalid({super.context}) : super('BST-001');
}

final class BoostServerRejected extends AppFailure {
  const BoostServerRejected({this.statusCode, super.context}) : super('BST-002');
  final String? statusCode;
}

final class BoostTorrentMetadataFailed extends AppFailure {
  const BoostTorrentMetadataFailed({super.context}) : super('BST-003');
}

final class BoostStorageFailed extends AppFailure {
  const BoostStorageFailed({super.context}) : super('BST-004');
}

final class BoostMediaPlaybackFailed extends AppFailure {
  const BoostMediaPlaybackFailed({super.context}) : super('BST-005');
}

final class BoostInterruptedBySystem extends AppFailure {
  const BoostInterruptedBySystem({super.context}) : super('BST-006');
}

final class UnknownFailure extends AppFailure {
  const UnknownFailure({super.context}) : super('GEN-000');
}

/// Complete list of all 16 catalogued error codes from FLOW §6.2.
const List<String> allCataloguedErrorCodes = [
  'NET-001',
  'NET-002',
  'NET-003',
  'VPN-001',
  'VPN-002',
  'SRV-001',
  'SRV-002',
  'SRV-003',
  'SRV-004',
  'SEC-001',
  'SYS-001',
  'SYS-002',
  'PERF-001',
  'USB-001',
  'BT-001',
  'GEN-000',
];

const List<String> allBoostErrorCodes = [
  'BST-001',
  'BST-002',
  'BST-003',
  'BST-004',
  'BST-005',
  'BST-006',
];

/// Maps any bridge or API error code to a typed [AppFailure].
/// Never parses or forwards raw exception messages.
AppFailure failureFromCode(
  String code, {
  Map<String?, String?>? rawContext,
}) {
  final ctx = <String, String>{};
  if (rawContext != null) {
    for (final entry in rawContext.entries) {
      final k = entry.key;
      final v = entry.value;
      if (k != null && v != null) {
        ctx[k] = v;
      }
    }
  }
  return switch (code.trim().toUpperCase()) {
    'NET-001' => NoUsableLinks(context: ctx),
    'NET-002' => OnlyOneLink(context: ctx),
    'NET-003' => LinkNoInternet(linkId: ctx['linkId'], context: ctx),
    'VPN-001' => VpnPermissionDenied(context: ctx),
    'VPN-002' => VpnRevoked(context: ctx),
    'SRV-001' => ServerUnreachable(
        exhausted: ctx['exhausted'] == 'true',
        context: ctx,
      ),
    'SRV-002' => AuthExpired(context: ctx),
    'SRV-003' => ServerBusy(context: ctx),
    'SRV-004' => QuotaExceeded(resetAt: ctx['quotaResetAt'], context: ctx),
    'SEC-001' => HandshakeRejected(context: ctx),
    'SYS-001' => ServiceKilled(context: ctx),
    'SYS-002' => CrashRecovered(context: ctx),
    'PERF-001' => BondingSlowerThanSingle(reason: ctx['reason'], context: ctx),
    'USB-001' => UsbAdapterNotRecognised(context: ctx),
    'BT-001' => BluetoothPanFailed(context: ctx),
    'BST-001' => BoostSourceInvalid(context: ctx),
    'BST-002' => BoostServerRejected(statusCode: ctx['status'], context: ctx),
    'BST-003' => BoostTorrentMetadataFailed(context: ctx),
    'BST-004' => BoostStorageFailed(context: ctx),
    'BST-005' => BoostMediaPlaybackFailed(context: ctx),
    'BST-006' => BoostInterruptedBySystem(context: ctx),
    _ => UnknownFailure(context: ctx),
  };
}
