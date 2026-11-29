import 'data/api/netfuse_api_client.dart';
import 'data/bridge/bridge_providers.dart';
import 'data/bridge/real_bond_host_api.dart';
import 'main.dart';

/// Production device-flavour entrypoint wiring [RealBondHostApi] (Kotlin BondVpnService)
/// and [RealServerRepository] (Go control-plane API).
void main() {
  const apiBaseUrl = String.fromEnvironment(
    'NF_API_BASE_URL',
    defaultValue: 'https://api.netfuse.example',
  );
  final realBridge = RealBondHostApi();
  final apiClient = NetFuseApiClient(baseUrl: apiBaseUrl, port: realBridge);

  runNetFuseApp(
    overrides: [
      bondHostPortProvider.overrideWithValue(realBridge),
      serverRepositoryProvider.overrideWithValue(RealServerRepository(apiClient)),
    ],
  );
}
