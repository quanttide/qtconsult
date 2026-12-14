import 'dart:convert';

import 'package:http/http.dart' as http;

import '../environment_config.dart';
import '../models/claim.dart';
import '../models/feedback.dart';
import '../models/workspace.dart';

/// provider 的读入口：Studio 以登录用户的身份接入。
///
/// 认领读 `GET /claims`（自己的，服务端按身份云回填的 owner 过滤）、
/// 写 `POST /claims`，咨询团队读 `GET /workspaces` 与
/// `GET /workspaces/{workspace_id}/projects`，实施反馈读 `GET /feedbacks`、
/// 写 `POST /feedbacks`；方案契约读 qtcloud-consult 数据面的 `GET /solutions`
/// （裸数组，走独立基址）。判定归认领人自己，Studio 不提供复核。
class ProviderService {
  /// 构造服务；默认取构建时注入的地址与令牌。
  ProviderService({
    String? baseUrl,
    String? solutionsBaseUrl,
    this.token = '',
    http.Client? client,
  }) : baseUrl = baseUrl ?? EnvironmentConfig.providerUrl,
       solutionsBaseUrl =
           solutionsBaseUrl ??
           (EnvironmentConfig.solutionsUrl.isNotEmpty
               ? EnvironmentConfig.solutionsUrl
               : (baseUrl ?? EnvironmentConfig.providerUrl)),
       _client = client ?? http.Client();

  /// 原 provider 基址（认领、反馈、看板）。
  final String baseUrl;

  /// qtcloud-consult 数据面基址（方案契约）。
  final String solutionsBaseUrl;

  /// 登录用户的 access_token（身份云签发）。
  final String token;

  final http.Client _client;

  /// 是否已配置原 provider 与数据面地址。
  bool get configured => baseUrl.isNotEmpty && solutionsBaseUrl.isNotEmpty;

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (token.isNotEmpty) 'Authorization': 'Bearer $token',
  };

  /// 拉自己认领的方案。
  Future<List<Claim>> fetchClaims() async {
    final body = await _get('/claims');
    final rows = body['claims'];
    if (rows is! List) {
      throw ProviderException('认领数据格式不对');
    }
    return [
      for (final row in rows)
        if (row is Map) Claim.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  /// 登记一条认领，返回服务端盖章后的记录与本次是否新建。
  ///
  /// `created` 为 false 表示这个方案此前就登记过，服务端把既有记录原样返回、
  /// 本次不覆盖。认领人与认领时间由服务端按身份云盖章，请求体不填。
  Future<({Claim claim, bool created})> submitClaim({
    required String solution,
    required String org,
    required String storage,
    required String compute,
    required String connector,
  }) async {
    final resp = await _client.post(
      _uri('/claims'),
      headers: _headers,
      body: jsonEncode({
        'solution': solution,
        'org': org,
        'storage': storage,
        'compute': compute,
        'connector': connector,
      }),
    );
    final body = _decode(resp);
    final row = body['claim'];
    if (row is! Map) {
      throw ProviderException('认领登记结果格式不对');
    }
    return (
      claim: Claim.fromJson(Map<String, dynamic>.from(row)),
      created: body['created'] == true,
    );
  }

  /// 拉方案契约（台账要显示方案名与验收条数）；数据面下发裸数组。
  Future<List<Solution>> fetchSolutions() async {
    final resp = await _client.get(
      _solutionsUri('/solutions'),
      headers: _headers,
    );
    if (resp.statusCode >= 400) {
      throw ProviderException(_messageOf(resp.statusCode), resp.statusCode);
    }
    final body = jsonDecode(resp.body);
    if (body is! List) {
      throw ProviderException('方案数据格式不对');
    }
    return [
      for (final row in body)
        if (row is Map) Solution.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  /// 拉咨询团队的工作区清单。
  Future<List<Workspace>> fetchWorkspaces() async {
    final rows = await _getList('/workspaces');
    return [
      for (final row in rows)
        if (row is Map) Workspace.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  /// 拉一个工作区下的项目清单。
  Future<List<Project>> fetchProjects(String workspaceId) async {
    final path = '/workspaces/${Uri.encodeComponent(workspaceId)}/projects';
    final rows = await _getList(path);
    return [
      for (final row in rows)
        if (row is Map) Project.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  /// 拉实施反馈清单；传 solution 只看该方案的反馈，不传为全部。
  Future<List<Feedback>> fetchFeedbacks({String? solution}) async {
    final filter = solution == null || solution.isEmpty
        ? ''
        : '?solution=${Uri.encodeQueryComponent(solution)}';
    final body = await _get('/feedbacks$filter');
    final rows = body['feedbacks'];
    if (rows is! List) {
      throw ProviderException('反馈数据格式不对');
    }
    return [
      for (final row in rows)
        if (row is Map) Feedback.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  /// 提交一条实施反馈；提交人与提交时间由服务端按身份云盖章，请求体只填内容。
  ///
  /// 成果链接由调用方拆好逐条传入，空行不留。
  Future<Feedback> submitFeedback({
    required String solution,
    required String enterprise,
    required String effect,
    required List<String> artifacts,
    required String issues,
  }) async {
    final resp = await _client.post(
      _uri('/feedbacks'),
      headers: _headers,
      body: jsonEncode({
        'solution': solution,
        'enterprise': enterprise,
        'effect': effect,
        'artifacts': artifacts,
        'issues': issues,
      }),
    );
    final body = _decode(resp);
    final row = body['feedback'];
    if (row is! Map) {
      throw ProviderException('反馈提交结果格式不对');
    }
    return Feedback.fromJson(Map<String, dynamic>.from(row));
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final resp = await _client.get(_uri(path), headers: _headers);
    return _decode(resp);
  }

  /// 这两条接口下发的是裸数组（不是一个带键的对象），单独走一条读法。
  Future<List<dynamic>> _getList(String path) async {
    final resp = await _client.get(_uri(path), headers: _headers);
    if (resp.statusCode >= 400) {
      throw ProviderException(_messageOf(resp.statusCode), resp.statusCode);
    }
    final body = jsonDecode(resp.body);
    if (body is! List) {
      throw ProviderException('清单数据格式不对');
    }
    return body;
  }

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Uri _solutionsUri(String path) => Uri.parse('$solutionsBaseUrl$path');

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
        return '登录已失效，请重新登录';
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
