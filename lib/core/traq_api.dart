import 'package:dio/dio.dart';

import 'models.dart';

class TraqApiException implements Exception {
  const TraqApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

List<String> speakingPermissionErrors(Object? body) {
  final results = body is Map ? body['results'] : body;
  if (results is! List) return const [];
  return [
    for (final r in results)
      if (r is Map && r['status'] != 'success')
        '${r['errorMessage'] ?? r['error'] ?? r['status']}',
  ];
}

/// traQ API v3 のクライアント。OAuth2 のアクセストークンで認証する。
class TraqApi {
  TraqApi({
    required this.origin,
    required this.accessToken,
    this.onUnauthorized,
  }) : _dio = Dio(
         BaseOptions(
           baseUrl: '$origin/api/v3',
           connectTimeout: const Duration(seconds: 15),
           receiveTimeout: const Duration(seconds: 30),
           followRedirects: false,
         ),
       ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.headers.addAll(authHeaders);
          handler.next(options);
        },
        onError: (error, handler) {
          if (error.response?.statusCode == 401) onUnauthorized?.call();
          handler.next(error);
        },
      ),
    );
  }

  /// 例: `https://q.trap.jp`
  final String origin;
  final Dio _dio;
  final String accessToken;

  /// リクエストが 401 になった (トークンが失効した) ときに呼ばれる。
  void Function()? onUnauthorized;

  /// WebSocket や画像取得など Dio 以外の通信にも付ける認証ヘッダー。
  Map<String, String> get authHeaders => {
    'Authorization': 'Bearer $accessToken',
  };

  Uri get webSocketUri {
    final base = Uri.parse(origin);
    return base.replace(scheme: 'wss', path: '/api/v3/ws');
  }

  String userIconUrl(String userName) =>
      '$origin/api/v3/public/icon/${Uri.encodeComponent(userName)}';

  // ID はサーバーや他のユーザーから来るので、`../` などでパスを変えられないようエンコードする
  String fileThumbnailUrl(String fileId) =>
      '$origin/api/v3/files/${Uri.encodeComponent(fileId)}/thumbnail';

  String fileUrl(String fileId) =>
      '$origin/files/${Uri.encodeComponent(fileId)}';

  String stampImageUrl(String stampId) =>
      '$origin/api/v3/stamps/${Uri.encodeComponent(stampId)}/image';

  Future<T> _call<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;
      final serverMessage = data is Map ? data['message'] as String? : null;
      throw TraqApiException(
        serverMessage ??
            switch (status) {
              null => 'サーバーに接続できませんでした',
              401 => 'ログインが必要です',
              403 => '権限がありません',
              404 => '見つかりません',
              _ => 'エラーが発生しました ($status)',
            },
        statusCode: status,
      );
    }
  }

  // ---- 認証 ----

  /// アクセストークンを無効にする。
  Future<void> revokeToken() => _call(
    () => _dio.post<void>(
      '/oauth2/revoke',
      data: {'token': accessToken},
      options: Options(contentType: Headers.formUrlEncodedContentType),
    ),
  );

  // ---- ユーザー ----

  Future<Me> getMe() => _call(() async {
    final res = await _dio.get<Map<String, dynamic>>('/users/me');
    return Me.fromJson(res.data!);
  });

  Future<List<User>> getUsers() => _call(() async {
    final res = await _dio.get<List<dynamic>>('/users');
    return res.data!
        .map((u) => User.fromJson(u as Map<String, dynamic>))
        .toList();
  });

  // ---- チャンネル ----

  Future<List<Channel>> getChannels() => _call(() async {
    final res = await _dio.get<Map<String, dynamic>>('/channels');
    return (res.data!['public'] as List<dynamic>)
        .map((c) => Channel.fromJson(c as Map<String, dynamic>))
        .toList();
  });

  /// 購読しているチャンネルIDと購読レベル。
  Future<Map<String, SubscriptionLevel>> getSubscriptions() => _call(() async {
    final res = await _dio.get<List<dynamic>>('/users/me/subscriptions');
    return {
      for (final s in res.data!.cast<Map<String, dynamic>>())
        s['channelId'] as String: SubscriptionLevel.fromInt(
          s['level'] as int? ?? 0,
        ),
    };
  });

  Future<List<UnreadChannel>> getUnreadChannels() => _call(() async {
    final res = await _dio.get<List<dynamic>>('/users/me/unread');
    return res.data!
        .map((u) => UnreadChannel.fromJson(u as Map<String, dynamic>))
        .toList();
  });

  Future<void> markChannelRead(String channelId) =>
      _call(() => _dio.delete<void>('/users/me/unread/$channelId'));

  // ---- メッセージ ----

  /// 新しい順に [limit] 件取得する。[until] を指定するとそれより前のものを取得する。
  Future<List<Message>> getMessages(
    String channelId, {
    int limit = 50,
    DateTime? until,
  }) => _call(() async {
    final res = await _dio.get<List<dynamic>>(
      '/channels/$channelId/messages',
      queryParameters: {
        'limit': limit,
        'order': 'desc',
        if (until != null) 'until': until.toUtc().toIso8601String(),
      },
    );
    return res.data!
        .map((m) => Message.fromJson(m as Map<String, dynamic>))
        .toList();
  });

  Future<Message> getMessage(String messageId) => _call(() async {
    final res = await _dio.get<Map<String, dynamic>>('/messages/$messageId');
    return Message.fromJson(res.data!);
  });

  Future<Message> postMessage(String channelId, String content) =>
      _call(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/channels/$channelId/messages',
          // embed: メンションやチャンネルリンクをサーバー側で埋め込み形式に変換する
          data: {'content': content, 'embed': true},
        );
        return Message.fromJson(res.data!);
      });

  // ---- Qall ----

  /// LiveKit サーバーの URL。
  Future<String> getQallEndpoint() => _call(() async {
    final res = await _dio.get<Map<String, dynamic>>('/qall/endpoints');
    return res.data!['endpoint'] as String;
  });

  /// ルーム (= チャンネル) に参加するための LiveKit トークン。
  Future<String> getQallToken(String roomId, {bool isWebinar = false}) =>
      _call(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/qall/token',
          queryParameters: {'roomId': roomId, 'isWebinar': isWebinar},
        );
        return res.data!['token'] as String;
      });

  Future<List<String>> changeSpeakingPermission({
    required String roomId,
    required String userId,
    required bool canPublish,
  }) => _call(() async {
    final res = await _dio.patch<dynamic>(
      '/qall/rooms/${Uri.encodeComponent(roomId)}/participants',
      data: {
        'users': [
          {'userId': userId, 'canPublish': canPublish},
        ],
      },
    );
    return speakingPermissionErrors(res.data);
  });

  Future<List<QallRoom>> getQallRooms() => _call(() async {
    final res = await _dio.get<List<dynamic>?>('/qall/rooms');
    return (res.data ?? const [])
        .map((r) => QallRoom.fromJson(r as Map<String, dynamic>))
        .toList();
  });

  // ---- スタンプ ----

  /// 全スタンプ (絵文字スタンプを含む)。
  Future<List<Stamp>> getStamps() => _call(() async {
    final res = await _dio.get<List<dynamic>>(
      '/stamps',
      queryParameters: {'include-unicode': true},
    );
    return res.data!
        .map((s) => Stamp.fromJson(s as Map<String, dynamic>))
        .toList();
  });

  /// 最近使ったスタンプのID (新しい順)。
  Future<List<String>> getStampHistory({int limit = 50}) => _call(() async {
    final res = await _dio.get<List<dynamic>>(
      '/users/me/stamp-history',
      queryParameters: {'limit': limit},
    );
    return [
      for (final e in res.data!.cast<Map<String, dynamic>>())
        e['stampId'] as String,
    ];
  });

  // ---- サウンドボード ----

  Future<List<SoundboardItem>> getSoundboard() => _call(() async {
    final res = await _dio.get<List<dynamic>?>('/qall/soundboard');
    return [
      for (final s in res.data ?? const [])
        if (s is Map<String, dynamic>) ?SoundboardItem.tryFromJson(s),
    ];
  });

  /// サウンドボードの音を通話中のルームに流す。ルームに参加している必要がある。
  Future<void> playSoundboard({
    required String soundId,
    required String roomId,
  }) => _call(
    () => _dio.post<void>(
      '/qall/soundboard/play',
      data: {'soundId': soundId, 'roomId': roomId},
    ),
  );

  /// 短い音声ファイル (20秒程度まで) をサウンドボードに登録する。
  Future<void> uploadSoundboard({
    required List<int> bytes,
    required String fileName,
    required String name,
    required String creatorId,
    String? stampId,
  }) => _call(() async {
    MultipartFile file() => MultipartFile.fromBytes(bytes, filename: fileName);
    // API 定義 (audio / soundName) とサーバー実装 (file / name) でフィールド名が
    // 食い違っているため、どちらでも受け付けられるよう両方送る。
    final form = FormData.fromMap({
      'file': file(),
      'audio': file(),
      'name': name,
      'soundName': name,
      'creatorId': creatorId,
      'stampId': ?stampId,
    });
    await _dio.post<void>('/qall/soundboard', data: form);
  });
}
