import 'dart:io' show Directory, SocketException;

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:http/http.dart' show BaseClient, BaseRequest, Client, StreamedResponse;
import 'package:lichess_mobile/src/network/http.dart';
import 'package:lichess_mobile/src/network/socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Provider overrides that keep the app off the network.
///
/// The game controller opens a lichess socket and asks for cloud evaluations on its own. With these
/// overrides every attempt fails right away with a [SocketException], which the app already handles
/// as a device without network, and no native network client is ever created.
final offlineNetworkOverrides = List<Override>.unmodifiable([
  httpClientFactoryProvider.overrideWithValue(const OfflineHttpClientFactory()),
  webSocketChannelFactoryProvider.overrideWithValue(const OfflineWebSocketChannelFactory()),
]);

const _offlineException = SocketException('This app does not use the network');

/// An [HttpClientFactory] whose clients fail every request.
class const OfflineHttpClientFactory() extends HttpClientFactory {
  @override
  Client call({Directory? diskCacheDirectory}) => _OfflineClient();
}

/// A [WebSocketChannelFactory] that fails every connection.
class const OfflineWebSocketChannelFactory() extends WebSocketChannelFactory {
  @override
  Future<WebSocketChannel> create(
    String url, {
    Map<String, String> headers = const {},
    Duration timeout = const Duration(seconds: 10),
  }) async => throw _offlineException;
}

class _OfflineClient() extends BaseClient {
  @override
  Future<StreamedResponse> send(BaseRequest request) async => throw _offlineException;
}
