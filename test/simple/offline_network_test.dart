import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lichess_mobile/src/network/connectivity.dart';
import 'package:lichess_mobile/src/network/http.dart';
import 'package:lichess_mobile/src/network/socket.dart';
import 'package:lichess_mobile/src/simple/offline_network.dart';

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(overrides: offlineNetworkOverrides);
    addTearDown(container.dispose);
  });

  test('HTTP requests fail as they do without network', () async {
    final client = container.read(httpClientFactoryProvider)();
    addTearDown(client.close);

    await expectLater(client.get(lichessUri('/')), throwsA(isA<SocketException>()));
    expect(await isOnline(client), isFalse);
  });

  test('WebSocket connections fail as they do without network', () async {
    final factory = container.read(webSocketChannelFactoryProvider);

    await expectLater(
      factory.create('wss://socket.lichess.org/analysis/socket/v5'),
      throwsA(isA<SocketException>()),
    );
  });
}
