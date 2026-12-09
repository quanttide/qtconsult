import 'dart:convert';

import 'package:http/http.dart' as http;

import '../environment_config.dart';
import '../models/claim.dart';

/// provider 的读写入口：Studio 以写令牌接入，只走管理面接口。
///
/// 台账读 `GET /claims/all`，契约读 `GET /solutions`，复核改判走
/// `PUT /admin/claims/{owner}/{solution}/acceptance`（判定留痕追加，不覆盖）。
class ProviderService {
  /// 构造服务；默认取构建时注入的地址与令牌。
  ProviderService({
    this.baseUrl = EnvironmentConfig.providerUrl,
    this.token = EnvironmentConfig.apiToken,
    http.Client? client,
  }) : _client = client ?? http.Client();

  /// provider 基址。
  final String baseUrl;

  /// 写令牌（管理面接口用）。
  final String token;

  final http.Client _client;

  /// 是否已配置 provider 地址。
  bool get configured => baseUrl.isNotEmpty;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  /// 拉全部认领（台账）。
  Future<List<Claim>> fetchClaims() async {
    final body = await _get('/claims/all');
    final rows = body['claims'];
    if (rows is! List) {
      throw ProviderException('认领数据格式不对');
    }
    return [
      for (final row in rows)
        if (row is Map) Claim.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  /// 拉方案契约（台账要显示方案名与验收条数）。
  Future<List<Solution>> fetchSolutions() async {
    final body = await _get('/solutions');
    final rows = body['solutions'];
    if (rows is! List) {
      throw ProviderException('方案数据格式不对');
    }
    return [
      for (final row in rows)
        if (row is Map) Solution.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  /// 复核改判：by 是复核人（写令牌形态下由 Studio 带上）。
  Future<Claim> review({
    required String owner,
    required String solution,
    required String criterion,
    required bool passed,
    required String by,
  }) async {
    final resp = await _client.put(
      _uri('/admin/claims/$owner/$solution/acceptance'),
      headers: _headers,
      body: jsonEncode({'criterion': criterion, 'passed': passed, 'by': by}),
    );
    final body = _decode(resp);
    final claim = body['claim'];
    if (claim is! Map) {
      throw ProviderException('判定数据格式不对');
    }
    return Claim.fromJson(Map<String, dynamic>.from(claim));
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final resp = await _client.get(_uri(path), headers: _headers);
    return _decode(resp);
  }

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Map<String, dynamic> _decode(http.Response resp) {
    if (resp.statusCode >= 400) {
      throw ProviderException(_messageOf(resp.statusCode), resp.statusCode);
    }
    final body = jsonDecode(resp.body);
    if (body is! Map) {
      throw ProviderException('响应不是对象');
    }
    return Map<String, dynamic>.from(body);
  }

  String _messageOf(int status) {
    switch (status) {
      case 401:
        return '令牌无效，检查 QTCONSULT_API_TOKEN';
      case 404:
        return '记录不存在了，刷新看看';
      case 503:
      case 502:
      case 504:
        return 'provider 正在唤醒，稍后再试';
      default:
        return '请求没成功（$status）';
    }
  }
}

/// provider 请求异常；message 可直接展示。
class ProviderException implements Exception {
  /// 构造异常。
  ProviderException(this.message, [this.status]);

  /// 展示文案。
  final String message;

  /// 对上响应状态码。
  final int? status;

  @override
  String toString() => message;
}
