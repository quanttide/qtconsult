import 'dart:convert';

import 'package:http/http.dart' as http;

/// 身份云登录：账号密码换 access_token。
///
/// 走身份云既有的 OAuth 口令模式（`POST /oauth/token`，表单 `grant_type=password`），
/// 不自造登录协议。拿到 token 后由 provider 侧回查 `/userinfo` 认人。
class AuthService {
  /// 构造服务；baseUrl 形如 `https://api.quanttide.com/qtcloud-auth`。
  AuthService({required this.baseUrl, http.Client? client})
      : _client = client ?? http.Client();

  /// 身份云基址。
  final String baseUrl;

  final http.Client _client;

  /// 用账号密码登录，返回 access_token。
  Future<String> login(String username, String password) async {
    final resp = await _client.post(
      Uri.parse('$baseUrl/oauth/token'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'grant_type': 'password',
        'username': username,
        'password': password,
      },
    );
    if (resp.statusCode >= 400) {
      throw AuthException(_messageOf(resp));
    }
    final body = jsonDecode(resp.body);
    final token = body is Map ? body['access_token'] : null;
    if (token is! String || token.isEmpty) {
      throw AuthException('登录返回里没有 access_token');
    }
    return token;
  }

  String _messageOf(http.Response resp) {
    try {
      final body = jsonDecode(resp.body);
      if (body is Map) {
        final desc = body['error_description'] ?? body['error'];
        if (desc is String && desc.isNotEmpty) return desc;
      }
    } catch (_) {
      // 响应不是 JSON 时退回状态码文案
    }
    switch (resp.statusCode) {
      case 400:
      case 401:
        return '账号或密码不对';
      case 502:
      case 503:
      case 504:
        return '身份云正在唤醒，稍后再试';
      default:
        return '登录没成功（${resp.statusCode}）';
    }
  }
}

/// 登录异常；message 可直接展示。
class AuthException implements Exception {
  /// 构造异常。
  AuthException(this.message);

  /// 可直接展示的提示。
  final String message;

  @override
  String toString() => message;
}
