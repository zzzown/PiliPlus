import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/sponsor_block_api.dart';
import 'package:PiliPlus/models/common/sponsor_block/post_segment_model.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/server_node.dart';
import 'package:PiliPlus/models_new/sponsor_block/segment_item.dart';
import 'package:PiliPlus/models_new/sponsor_block/user_info.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/accounts/account_manager/account_mgr.dart';
import 'package:PiliPlus/utils/sponsor_block_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart' show kDebugMode;

/// https://github.com/BilibiliSponsorBlock/server/tree/master/doc
abstract final class SponsorBlock {
  static const Duration _cooldownDuration = Duration(minutes: 5);
  static const int _maxFallbackAttempts = 4;

  static final Map<String, DateTime> _failedUntil = <String, DateTime>{};
  static String? _activeFallbackServer;

  static Dio? _sbDio;
  static String? _sbDioProxyKey;

  static String get blockServer {
    final raw = Pref.blockServer;
    final resolved = SponsorBlockUtils.resolveServer(raw);
    if (resolved != raw) {
      GStorage.setting.put(SettingBoxKey.blockServer, resolved);
      AccountManager.blockServer = resolved;
    }
    return resolved;
  }

  static bool get autoFallback =>
      (GStorage.setting.get(SponsorBlockUtils.autoFallbackStorageKey)
          as bool?) ??
      true;

  static Future<void> setAutoFallback(bool value) async {
    await GStorage.setting.put(
      SponsorBlockUtils.autoFallbackStorageKey,
      value,
    );
    if (!value) {
      _activeFallbackServer = null;
    }
  }

  static List<String> get backupServers {
    final raw = GStorage.setting.get(SponsorBlockUtils.backupServersStorageKey);
    if (raw is! List) return const [];
    return SponsorBlockUtils.sanitizeServerList(raw, exclude: blockServer);
  }

  static Future<void> setBackupServers(List<String> servers) async {
    final sanitized = SponsorBlockUtils.sanitizeServerList(
      servers,
      exclude: blockServer,
    );
    await GStorage.setting.put(
      SponsorBlockUtils.backupServersStorageKey,
      sanitized,
    );
    _failedUntil.clear();
  }

  static Future<void> setPrimaryServer(String server) async {
    final resolved = SponsorBlockUtils.resolveServer(server);
    await GStorage.setting.put(SettingBoxKey.blockServer, resolved);
    AccountManager.blockServer = resolved;
    final rawBackups = GStorage.setting.get(
      SponsorBlockUtils.backupServersStorageKey,
    );
    if (rawBackups is List) {
      final filtered = SponsorBlockUtils.sanitizeServerList(
        rawBackups,
        exclude: resolved,
      );
      await GStorage.setting.put(
        SponsorBlockUtils.backupServersStorageKey,
        filtered,
      );
    }
    resetFallbackState();
  }

  static String? get activeFallbackServer => _activeFallbackServer;

  static void resetFallbackState() {
    _failedUntil.clear();
    _activeFallbackServer = null;
  }

  static final options = Options(
    followRedirects: true,
    extra: {'account': const NoAccount()},
    headers: kDebugMode
        ? null
        : {
            'origin': Constants.appName,
            'x-ext-version': BuildConfig.versionName,
          },
    validateStatus: (status) => true,
  );

  static String _proxyFingerprint() {
    if (!Pref.enableSystemProxy) {
      return 'direct:${Pref.badCertificateCallback}';
    }
    return 'proxy:${Pref.systemProxyHost}:${Pref.systemProxyPort}:${Pref.badCertificateCallback}';
  }

  static String _responseDecoder(
    List<int> responseBytes,
    RequestOptions options,
    ResponseBody responseBody,
  ) => utf8.decode(
    Request.responseBytesDecoder(responseBytes, responseBody.headers),
    allowMalformed: true,
  );

  static Dio _createDio({Duration timeout = const Duration(seconds: 5)}) {
    final bool enableSystemProxy;
    late final String systemProxyHost;
    late final int? systemProxyPort;
    if (Pref.enableSystemProxy) {
      systemProxyHost = Pref.systemProxyHost;
      systemProxyPort = int.tryParse(Pref.systemProxyPort);
      enableSystemProxy = systemProxyPort != null && systemProxyHost.isNotEmpty;
    } else {
      enableSystemProxy = false;
    }

    return Dio(
        BaseOptions(
          connectTimeout: timeout,
          receiveTimeout: timeout,
          sendTimeout: timeout,
          followRedirects: true,
          validateStatus: (_) => true,
          headers: {
            'accept-encoding': 'br,gzip',
            if (!kDebugMode) ...{
              'origin': Constants.appName,
              'x-ext-version': BuildConfig.versionName,
            },
          },
          responseDecoder: _responseDecoder,
        ),
      )
      ..transformer = BackgroundTransformer()
      ..httpClientAdapter = IOHttpClientAdapter(
        createHttpClient: enableSystemProxy
            ? () => HttpClient()
                ..idleTimeout = const Duration(seconds: 15)
                ..autoUncompress = false
                ..findProxy = ((_) => 'PROXY $systemProxyHost:$systemProxyPort')
                ..badCertificateCallback = (cert, host, port) => true
            : Pref.badCertificateCallback
            ? () => HttpClient()
                ..idleTimeout = const Duration(seconds: 15)
                ..autoUncompress = false
                ..badCertificateCallback = (cert, host, port) => true
            : () => HttpClient()
                ..idleTimeout = const Duration(seconds: 15)
                ..autoUncompress = false,
      );
  }

  static Dio get _client {
    final key = _proxyFingerprint();
    if (_sbDio == null || _sbDioProxyKey != key) {
      _sbDio?.close();
      _sbDio = _createDio();
      _sbDioProxyKey = key;
    }
    return _sbDio!;
  }

  static String _apiFor(String server, String path) =>
      '${SponsorBlockUtils.normalizeServer(server)}/api/$path';

  static dynamic _tryDecodeJson(dynamic data) {
    if (data is String) {
      try {
        return jsonDecode(data);
      } catch (_) {
        return data;
      }
    }
    return data;
  }

  static Future<Response<dynamic>> _safeRequest(
    Dio client,
    String url, {
    String method = 'GET',
    Map<String, dynamic>? queryParameters,
    Object? data,
    Options? options,
  }) async {
    try {
      return await client.request<dynamic>(
        url,
        data: data,
        queryParameters: queryParameters,
        options: (options ?? Options()).copyWith(method: method),
      );
    } on DioException catch (e) {
      return Response<dynamic>(
        data: {'message': await AccountManager.dioError(e)},
        statusCode: e.response?.statusCode ?? -1,
        requestOptions: e.requestOptions,
      );
    } catch (e) {
      return Response<dynamic>(
        data: {'message': e.toString()},
        statusCode: -1,
        requestOptions: RequestOptions(path: url),
      );
    }
  }

  static bool _isInCooldown(String server) {
    final until = _failedUntil[server];
    if (until == null) return false;
    if (!until.isAfter(DateTime.now())) {
      _failedUntil.remove(server);
      return false;
    }
    return true;
  }

  static bool _shouldFailover(
    Response<dynamic> res, {
    bool requireList = false,
    bool requireMap = false,
  }) {
    final code = res.statusCode;
    if (code == null || code == -1) return true;
    if (code == 403 || code == 429 || (code >= 500 && code < 600)) {
      return true;
    }
    if (code == 200) {
      final decoded = _tryDecodeJson(res.data);
      if (requireList && decoded is! List) return true;
      if (requireMap && decoded is! Map) return true;
    }
    return false;
  }

  static List<String> _buildAttemptQueue(String primary) {
    final catalog = getCachedCatalog();
    final allCandidates = SponsorBlockUtils.buildCandidateServers(
      primaryServer: primary,
      customBackups: backupServers,
      catalogNodes: catalog.servers,
    );

    final now = DateTime.now();
    _failedUntil.removeWhere((_, until) => !until.isAfter(now));

    var active = allCandidates
        .where((server) => !_failedUntil.containsKey(server))
        .toList();

    if (active.isEmpty) {
      _failedUntil.clear();
      active = List<String>.of(allCandidates);
    }

    final sticky = _activeFallbackServer;
    if (sticky != null &&
        sticky != primary &&
        _failedUntil.containsKey(primary) &&
        active.contains(sticky)) {
      active
        ..remove(sticky)
        ..insert(0, sticky);
    }

    if (active.length > _maxFallbackAttempts) {
      return active.sublist(0, _maxFallbackAttempts);
    }
    return active;
  }

  static Future<Response<dynamic>> _requestWithFailover({
    required String path,
    Map<String, dynamic>? queryParameters,
    bool requireList = false,
    bool requireMap = false,
  }) async {
    final primary = blockServer;
    if (!autoFallback) {
      final res = await _safeRequest(
        _client,
        _apiFor(primary, path),
        queryParameters: queryParameters,
      );
      if (!_shouldFailover(
        res,
        requireList: requireList,
        requireMap: requireMap,
      )) {
        _activeFallbackServer = null;
      }
      return res;
    }

    final attempts = _buildAttemptQueue(primary);
    Response<dynamic>? lastResponse;

    for (final server in attempts) {
      final res = await _safeRequest(
        _client,
        _apiFor(server, path),
        queryParameters: queryParameters,
      );
      lastResponse = res;
      if (!_shouldFailover(
        res,
        requireList: requireList,
        requireMap: requireMap,
      )) {
        _failedUntil.remove(server);
        _activeFallbackServer = server == primary ? null : server;
        return res;
      }
      _failedUntil[server] = DateTime.now().add(_cooldownDuration);
    }

    return lastResponse!;
  }

  static String _resolveWriteServer({required bool allowFallback}) {
    final primary = blockServer;
    if (!allowFallback || !autoFallback) return primary;
    final active = _activeFallbackServer;
    if (active == null || active == primary || !_isInCooldown(primary)) {
      return primary;
    }
    final catalog = getCachedCatalog();
    for (final node in catalog.servers) {
      if (node.url == active && node.isReadOnly) {
        return primary;
      }
    }
    return active;
  }

  static Error getErrMsg(Response res) {
    String statusMessage = switch (res.statusCode) {
      200 => '意料之外的响应',
      400 => '参数错误',
      403 => '被自动审核机制拒绝',
      404 => '未找到数据',
      409 => '重复提交',
      429 => '提交太快（触发速率控制）',
      500 => '服务器无法获取信息',
      -1 => res.data['message'].toString(), // DioException
      _ => res.statusMessage ?? res.statusCode.toString(),
    };
    if (res.statusCode != null && res.statusCode != -1) {
      final data = res.data;
      if (res.statusCode == 200 ||
          (data is String && data.isNotEmpty && data.length < 200)) {
        statusMessage = '$statusMessage：$data';
      }
    }
    return Error(statusMessage, code: res.statusCode);
  }

  static SponsorBlockServerCatalog getCachedCatalog() {
    final raw = GStorage.localCache.get(
      SponsorBlockUtils.catalogCacheStorageKey,
    );
    if (raw != null) {
      final cached = SponsorBlockServerCatalog.tryParseJson(
        raw,
        source: 'cache',
      );
      if (cached != null) return cached;
    }
    return const SponsorBlockServerCatalog(
      servers: SponsorBlockUtils.builtinServers,
      updatedAt: SponsorBlockUtils.builtinCatalogUpdatedAt,
      source: 'builtin',
    );
  }

  static Future<SponsorBlockServerCatalog> fetchServerCatalog() async {
    final dio = _createDio(timeout: const Duration(seconds: 6));
    try {
      for (final url in SponsorBlockUtils.serverCatalogUrls) {
        final res = await _safeRequest(dio, url);
        if (res.statusCode == 200) {
          final parsed = SponsorBlockServerCatalog.tryParseJson(
            res.data,
            source: 'online',
          );
          if (parsed != null) {
            await GStorage.localCache.put(
              SponsorBlockUtils.catalogCacheStorageKey,
              parsed.toJsonString(),
            );
            return parsed;
          }
        }
      }
    } finally {
      dio.close();
    }
    return getCachedCatalog();
  }

  static Future<({bool ok, int latencyMs, String reason})> _timedProbeGet(
    Dio dio,
    String url,
    Duration timeout, {
    bool Function(dynamic data)? validatePayload,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final res = await dio.get<dynamic>(url);
      sw.stop();
      final latencyMs = sw.elapsedMilliseconds;
      final code = res.statusCode ?? -1;
      if (code != 200) {
        return (ok: false, latencyMs: latencyMs, reason: 'HTTP $code');
      }
      if (validatePayload != null && !validatePayload(res.data)) {
        return (ok: false, latencyMs: latencyMs, reason: '响应格式异常');
      }
      return (ok: true, latencyMs: latencyMs, reason: 'OK');
    } on DioException catch (e) {
      sw.stop();
      final latencyMs = sw.elapsedMilliseconds;
      final isTimeout =
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout;
      return (
        ok: false,
        latencyMs: latencyMs,
        reason: isTimeout
            ? '超时 (>${timeout.inSeconds}s)'
            : (e.response?.statusCode != null
                  ? 'HTTP ${e.response!.statusCode}'
                  : '连接失败'),
      );
    } catch (_) {
      sw.stop();
      return (ok: false, latencyMs: sw.elapsedMilliseconds, reason: '连接失败');
    }
  }

  static Future<SponsorBlockProbeResult> probeServer(
    String serverUrl, {
    Dio? client,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final normalized = SponsorBlockUtils.normalizeServer(serverUrl);
    if (!SponsorBlockUtils.isValidServer(normalized)) {
      return SponsorBlockProbeResult(
        url: serverUrl,
        isAvailable: false,
        isReady: false,
        errorReason: '地址无效',
      );
    }

    final ownsClient = client == null;
    final dio = client ?? _createDio(timeout: timeout);
    try {
      final readyProbe = await _timedProbeGet(
        dio,
        _apiFor(normalized, SponsorBlockApi.ready),
        timeout,
      );
      if (!readyProbe.ok) {
        return SponsorBlockProbeResult(
          url: normalized,
          isAvailable: false,
          isReady: false,
          readyLatencyMs: readyProbe.latencyMs,
          errorReason: readyProbe.reason,
        );
      }

      final segProbe = await _timedProbeGet(
        dio,
        _apiFor(normalized, SponsorBlockApi.skipSegmentsHashPrefix),
        timeout,
        validatePayload: SponsorBlockUtils.isValidSkipSegmentsProbePayload,
      );
      if (!segProbe.ok) {
        return SponsorBlockProbeResult(
          url: normalized,
          isAvailable: false,
          isReady: true,
          readyLatencyMs: readyProbe.latencyMs,
          segmentsLatencyMs: segProbe.latencyMs,
          errorReason: segProbe.reason,
        );
      }

      return SponsorBlockProbeResult(
        url: normalized,
        isAvailable: true,
        isReady: true,
        readyLatencyMs: readyProbe.latencyMs,
        segmentsLatencyMs: segProbe.latencyMs,
      );
    } finally {
      if (ownsClient) {
        dio.close();
      }
    }
  }

  static Future<Map<String, SponsorBlockProbeResult>> probeServers(
    Iterable<String> serverUrls, {
    void Function(String url, SponsorBlockProbeResult result)? onProgress,
    int maxConcurrency = 6,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final urls = SponsorBlockUtils.sanitizeServerList(serverUrls);
    final results = <String, SponsorBlockProbeResult>{};
    if (urls.isEmpty) return results;

    final dio = _createDio(timeout: timeout);
    final queue = Queue<String>.from(urls);
    final workerCount = maxConcurrency.clamp(1, urls.length);

    Future<void> worker() async {
      while (queue.isNotEmpty) {
        final url = queue.removeFirst();
        final result = await probeServer(url, client: dio, timeout: timeout);
        results[url] = result;
        onProgress?.call(url, result);
      }
    }

    try {
      await Future.wait(List.generate(workerCount, (_) => worker()));
    } finally {
      dio.close();
    }
    return results;
  }

  static Future<LoadingState<void>> _checkSingleServerHealth(
    String server,
  ) async {
    final uptimeRes = await _safeRequest(
      _client,
      _apiFor(server, SponsorBlockApi.uptimeStatus),
    );
    final uptimeBody = uptimeRes.data?.toString().trim() ?? '';
    if (uptimeRes.statusCode == 200 && Utils.isStringNumeric(uptimeBody)) {
      return const Success(null);
    }

    // 网络/超时类直接判定不可达，避免在同节点重复等待第二次超时
    if (uptimeRes.statusCode == null || uptimeRes.statusCode == -1) {
      return getErrMsg(uptimeRes);
    }

    // 部分社区镜像可能未暴露或裁剪 status/uptime，降级检查 ready + skipSegments/0000
    final probe = await probeServer(server, client: _client);
    if (probe.isAvailable) {
      return const Success(null);
    }
    return getErrMsg(uptimeRes);
  }

  static Future<LoadingState<List<SegmentItemModel>>> getSkipSegments({
    required String bvid,
    required int cid,
  }) async {
    final res = await _requestWithFailover(
      path: SponsorBlockApi.skipSegments,
      queryParameters: {
        'videoID': bvid,
        if (cid > 0) 'cid': cid,
      },
      requireList: true,
    );

    if (res.statusCode == 200) {
      final decoded = _tryDecodeJson(res.data);
      if (decoded case final List list) {
        return Success(
          list
              .whereType<Map>()
              .map((i) => SegmentItemModel.fromJson(i.cast<String, dynamic>()))
              .toList(),
        );
      }
    }
    return getErrMsg(res);
  }

  static Future<LoadingState<void>> voteOnSponsorTime({
    required String uuid,
    int? type,
    SegmentType? category,
  }) async {
    assert((type == null) != (category == null));
    final server = _resolveWriteServer(allowFallback: true);
    final res = await _safeRequest(
      _client,
      _apiFor(server, SponsorBlockApi.voteOnSponsorTime),
      method: 'POST',
      queryParameters: {
        'UUID': uuid,
        'type': ?type,
        'category': ?category?.name,
        'userID': Pref.blockUserID,
      },
    );
    return res.statusCode == 200 ? const Success(null) : getErrMsg(res);
  }

  static Future<LoadingState<void>> viewedVideoSponsorTime(String uuid) async {
    final server = _activeFallbackServer ?? blockServer;
    final res = await _safeRequest(
      _client,
      _apiFor(server, SponsorBlockApi.viewedVideoSponsorTime),
      method: 'POST',
      data: {'UUID': uuid},
    );
    return res.statusCode == 200 ? const Success(null) : getErrMsg(res);
  }

  static Future<LoadingState<void>> uptimeStatus() async {
    final primary = blockServer;
    if (!autoFallback) {
      final state = await _checkSingleServerHealth(primary);
      if (state.isSuccess) {
        _failedUntil.remove(primary);
        _activeFallbackServer = null;
      }
      return state;
    }

    final attempts = _buildAttemptQueue(primary);
    LoadingState<void>? lastState;

    for (final server in attempts) {
      final state = await _checkSingleServerHealth(server);
      lastState = state;
      if (state.isSuccess) {
        _failedUntil.remove(server);
        _activeFallbackServer = server == primary ? null : server;
        return state;
      }
      _failedUntil[server] = DateTime.now().add(_cooldownDuration);
    }

    return lastState ?? const Error('服务器不可用');
  }

  static Future<LoadingState<UserInfo>> userInfo(
    List<String> query, {
    String? userId,
  }) async {
    final res = await _requestWithFailover(
      path: SponsorBlockApi.userInfo,
      queryParameters: {
        'userID': userId ?? Pref.blockUserID,
        'values': jsonEncode(query),
      },
      requireMap: true,
    );
    if (res.statusCode == 200) {
      final decoded = _tryDecodeJson(res.data);
      if (decoded is Map) {
        return Success(UserInfo.fromJson(decoded.cast<String, dynamic>()));
      }
    }
    return getErrMsg(res);
  }

  static Future<LoadingState<List<SegmentItemModel>>> postSkipSegments({
    required String bvid,
    required int cid,
    required double videoDuration,
    required List<PostSegmentModel> segments,
  }) async {
    final server = _resolveWriteServer(allowFallback: true);
    final res = await _safeRequest(
      _client,
      _apiFor(server, SponsorBlockApi.skipSegments),
      method: 'POST',
      data: {
        'videoID': bvid,
        'cid': cid.toString(),
        'userID': Pref.blockUserID,
        'userAgent': kDebugMode
            ? Constants.userAgent
            : '${Constants.appName}/${BuildConfig.versionName}',
        'videoDuration': videoDuration,
        'segments': segments
            .map(
              (item) => {
                'segment': [item.segment.first, item.segment.second],
                'category': item.category.name,
                'actionType': item.actionType.name,
              },
            )
            .toList(),
      },
    );

    if (res.statusCode == 200) {
      final decoded = _tryDecodeJson(res.data);
      if (decoded case final List list) {
        return Success(
          list
              .whereType<Map>()
              .map((i) => SegmentItemModel.fromJson(i.cast<String, dynamic>()))
              .toList(),
        );
      }
    }
    return getErrMsg(res);
  }

  /// {
  ///   "bvID": string,     // B站视频BVID
  ///   "cid": string,      // 视频CID
  ///   "ytbID": string,    // YouTube视频ID
  ///   "UUID": string,     // 绑定记录的UUID（不是视频中片段的UUID，是绑定记录本身的UUID）
  ///   "votes": int,       // 绑定记录的投票数
  ///   "locked": int,      // 绑定记录是否锁定
  /// }
  /// TODO: show port video info dialog
  static Future<LoadingState<String>> getPortVideo({
    required String bvid,
    required int cid,
  }) async {
    final res = await _requestWithFailover(
      path: SponsorBlockApi.portVideo,
      queryParameters: {
        'videoID': bvid,
        'cid': cid.toString(),
      },
      requireMap: true,
    );

    if (res.statusCode == 200) {
      final decoded = _tryDecodeJson(res.data);
      if (decoded is Map && decoded['ytbID'] is String) {
        return Success(decoded['ytbID'] as String);
      }
    }
    return getErrMsg(res);
  }

  static Future<LoadingState<String>> postPortVideo({
    required String bvid,
    required int cid,
    required String ytbId,
    required int videoDuration,
  }) async {
    final server = _resolveWriteServer(allowFallback: true);
    final res = await _safeRequest(
      _client,
      _apiFor(server, SponsorBlockApi.portVideo),
      method: 'POST',
      data: {
        'bvID': bvid,
        'cid': cid.toString(),
        'ytbID': ytbId,
        'userID': Pref.blockUserID,
        'biliDuration': videoDuration,
      },
    );

    if (res.statusCode == 200) {
      final decoded = _tryDecodeJson(res.data);
      if (decoded is Map && decoded['UUID'] is String) {
        return Success(decoded['UUID'] as String);
      }
    }
    return getErrMsg(res);
  }
}
