import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Sample NewsAPI v2 top-headlines JSON fixture with two valid articles
/// (one complete, one with nullable optional fields set to null).
const String sampleNewsResponseJson = '''
{
  "status": "ok",
  "totalResults": 2,
  "articles": [
    {
      "source": {
        "id": "tech-daily",
        "name": "Tech Daily"
      },
      "author": "Jane Doe",
      "title": "Flutter Testing Deep Dive",
      "description": "A comprehensive look at deterministic widget and unit tests.",
      "url": "https://example.com/articles/flutter-testing",
      "urlToImage": "https://example.com/images/flutter-testing.png",
      "publishedAt": "2026-12-14T15:45:00Z",
      "content": "Full article body content for testing purposes."
    },
    {
      "source": {
        "id": null,
        "name": "World Wire"
      },
      "author": null,
      "title": "Minimal Headline Without Optional Metadata",
      "description": null,
      "url": "https://example.com/articles/minimal",
      "urlToImage": null,
      "publishedAt": null,
      "content": null
    }
  ]
}
''';

/// Sample NewsAPI v2 response with zero articles.
const String emptyNewsResponseJson = '''
{
  "status": "ok",
  "totalResults": 0,
  "articles": []
}
''';

/// Sample NewsAPI v2 error envelope returned when authentication or quota fails.
const String errorEnvelopeJson = '''
{
  "status": "error",
  "code": "apiKeyMissing",
  "message": "Your API key is missing."
}
''';

/// Sample NewsAPI v2 response containing a single article with a null title.
const String malformedArticleListJson = '''
{
  "status": "ok",
  "totalResults": 1,
  "articles": [
    {
      "source": {"id": "src-1", "name": "Source One"},
      "author": "Reporter",
      "title": null,
      "description": "Desc",
      "url": "https://example.com/bad",
      "urlToImage": "https://example.com/bad.png",
      "publishedAt": "2026-12-14T00:00:00Z",
      "content": "Content"
    }
  ]
}
''';

/// Minimal valid 1x1 transparent PNG image for offline widget image tests.
final Uint8List transparent1x1Png = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

/// Fake Dio [HttpClientAdapter] that intercepts requests in-memory with zero
/// live network traffic.
class FakeDioAdapter implements HttpClientAdapter {
  FakeDioAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  final List<RequestOptions> recordedRequests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    recordedRequests.add(options);
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

/// Helper to create a JSON [ResponseBody] for [FakeDioAdapter].
ResponseBody jsonResponseBody(String jsonString, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonString,
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

/// Custom [HttpOverrides] that intercepts all `dart:io` HTTP requests
/// (including `Dio()` inside `NewsCubit` and `Image.network` in widgets) so
/// tests never touch the network.
class FakeHttpOverrides extends HttpOverrides {
  FakeHttpOverrides({
    this.newsJson = sampleNewsResponseJson,
    this.newsStatusCode = 200,
    this.failImages = false,
    this.throwOnNewsRequest = false,
  });

  String newsJson;
  int newsStatusCode;
  bool failImages;
  bool throwOnNewsRequest;
  final List<Uri> requestedUris = <Uri>[];

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _FakeHttpClient(this);
  }
}

class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this._overrides);

  final FakeHttpOverrides _overrides;

  @override
  bool autoUncompress = true;

  @override
  Duration? connectionTimeout;

  @override
  Duration idleTimeout = const Duration(seconds: 15);

  @override
  int? maxConnectionsPerHost;

  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    _overrides.requestedUris.add(url);
    if (url.host == 'newsapi.org' && _overrides.throwOnNewsRequest) {
      throw const SocketException('Simulated offline failure');
    }
    return _FakeHttpClientRequest(url, _overrides);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  _FakeHttpClientRequest(this._uri, this._overrides);

  final Uri _uri;
  final FakeHttpOverrides _overrides;
  final _FakeHttpHeaders _headers = _FakeHttpHeaders();

  @override
  HttpHeaders get headers => _headers;

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  bool persistentConnection = true;

  @override
  int contentLength = -1;

  @override
  void add(List<int> data) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async {}

  @override
  Future<HttpClientResponse> close() async {
    if (_uri.host == 'newsapi.org') {
      final bytes = Uint8List.fromList(utf8.encode(_overrides.newsJson));
      return _FakeHttpClientResponse(
        statusCode: _overrides.newsStatusCode,
        bodyBytes: bytes,
        contentType: 'application/json; charset=utf-8',
      );
    }

    if (_overrides.failImages) {
      return _FakeHttpClientResponse(
        statusCode: 404,
        bodyBytes: Uint8List(0),
        contentType: 'text/plain',
      );
    }

    return _FakeHttpClientResponse(
      statusCode: 200,
      bodyBytes: transparent1x1Png,
      contentType: 'image/png',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeHttpClientResponse({
    required this.statusCode,
    required Uint8List bodyBytes,
    required String contentType,
  })  : _bodyBytes = bodyBytes,
        _headers = _FakeHttpHeaders()..set(HttpHeaders.contentTypeHeader, contentType);

  @override
  final int statusCode;

  final Uint8List _bodyBytes;
  final _FakeHttpHeaders _headers;

  @override
  int get contentLength => _bodyBytes.length;

  @override
  HttpHeaders get headers => _headers;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => statusCode == 200 ? 'OK' : 'Error';

  @override
  List<RedirectInfo> get redirects => const <RedirectInfo>[];

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable(<List<int>>[_bodyBytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, List<String>> _map = <String, List<String>>{};

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    final key = name.toLowerCase();
    _map.putIfAbsent(key, () => <String>[]).add(value.toString());
  }

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _map[name.toLowerCase()] = <String>[value.toString()];
  }

  @override
  List<String>? operator [](String name) => _map[name.toLowerCase()];

  @override
  String? value(String name) {
    final values = _map[name.toLowerCase()];
    return (values == null || values.isEmpty) ? null : values.first;
  }

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _map.forEach(action);
  }

  @override
  void removeAll(String name) {
    _map.remove(name.toLowerCase());
  }

  @override
  ContentType? get contentType {
    final raw = value(HttpHeaders.contentTypeHeader);
    return raw == null ? null : ContentType.parse(raw);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
