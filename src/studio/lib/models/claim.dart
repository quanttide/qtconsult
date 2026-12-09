/// 方案认领与验收判定：provider `/claims` 下发的形状。
/// 一条认领记录（登录用户自己的）。
class Claim {
  /// 构造一条认领记录。
  const Claim({
    required this.solution,
    required this.org,
    required this.storage,
    required this.compute,
    required this.connector,
    required this.owner,
    required this.username,
    required this.createdAt,
    required this.marks,
    required this.history,
  });

  /// 方案 slug。
  final String solution;

  /// 认领企业名。
  final String org;

  /// 存储单元产品。
  final String storage;

  /// 计算单元产品。
  final String compute;

  /// 连接器产品。
  final String connector;

  /// 认领人身份云 sub。
  final String owner;

  /// 认领人显示名。
  final String username;

  /// 认领时间（RFC3339）。
  final String createdAt;

  /// 当前结论：验收标准 id → 判定
  final Map<String, Mark> marks;

  /// 判定留痕：每次判定一条，改判不覆盖
  final List<MarkEntry> history;

  /// 从 provider 下发的 JSON 解析。
  factory Claim.fromJson(Map<String, dynamic> json) {
    final marks = <String, Mark>{};
    final rawMarks = json['marks'];
    if (rawMarks is Map) {
      rawMarks.forEach((key, value) {
        if (value is Map<String, dynamic>) {
          marks['$key'] = Mark.fromJson(value);
        } else if (value is Map) {
          marks['$key'] = Mark.fromJson(Map<String, dynamic>.from(value));
        }
      });
    }
    final history = <MarkEntry>[];
    final rawHistory = json['history'];
    if (rawHistory is List) {
      for (final row in rawHistory) {
        if (row is Map) {
          history.add(MarkEntry.fromJson(Map<String, dynamic>.from(row)));
        }
      }
    }
    return Claim(
      solution: '${json['solution'] ?? ''}',
      org: '${json['org'] ?? ''}',
      storage: '${json['storage'] ?? ''}',
      compute: '${json['compute'] ?? ''}',
      connector: '${json['connector'] ?? ''}',
      owner: '${json['owner'] ?? ''}',
      username: '${json['username'] ?? ''}',
      createdAt: '${json['created_at'] ?? ''}',
      marks: marks,
      history: history,
    );
  }

  /// 已判定的条数（当前结论有记录的）
  int get judged => marks.length;

  /// 验收是否达成：判满且全部通过才算——判了一条通过不等于可交付。
  bool passedFor(int total) => total > 0 && marks.length >= total && marks.values.every((m) => m.passed);

  /// 验收结论文案：判满且全通过即可交付，否则给进度。
  String verdict(int total) => passedFor(total) ? '可交付' : '待验 $judged/$total';
}

/// 一条验收标准的当前结论。
class Mark {
  /// 构造一条当前结论。
  const Mark({required this.passed, required this.by, required this.at});

  /// 是否通过。
  final bool passed;

  /// 判定人。
  final String by;

  /// 判定时间。
  final String at;

  /// 从 provider 下发的 JSON 解析。
  factory Mark.fromJson(Map<String, dynamic> json) => Mark(
        passed: json['passed'] == true,
        by: '${json['by'] ?? ''}',
        at: '${json['at'] ?? ''}',
      );
}

/// 一次判定的留痕（追加式，不覆盖）。
class MarkEntry extends Mark {
  /// 构造一条留痕。
  const MarkEntry({
    required this.criterion,
    required super.passed,
    required super.by,
    required super.at,
  });

  /// 对应的验收标准 id。
  final String criterion;

  /// 从 provider 下发的 JSON 解析。
  factory MarkEntry.fromJson(Map<String, dynamic> json) => MarkEntry(
        criterion: '${json['criterion'] ?? ''}',
        passed: json['passed'] == true,
        by: '${json['by'] ?? ''}',
        at: '${json['at'] ?? ''}',
      );
}

/// 方案契约：provider `/solutions` 下发的形状（Studio 只用到槽位与验收标准）
class Solution {
  /// 构造一份方案契约。
  const Solution({
    required this.slug,
    required this.name,
    required this.slots,
    required this.acceptance,
  });

  /// 方案 slug。
  final String slug;

  /// 方案名。
  final String name;

  /// 三个槽位名（storage / compute / connector）。
  final Map<String, String> slots;

  /// 验收标准。
  final List<Criterion> acceptance;

  /// 从 provider 下发的 JSON 解析。
  factory Solution.fromJson(Map<String, dynamic> json) {
    final slots = <String, String>{};
    final rawSlots = json['slots'];
    if (rawSlots is Map) {
      rawSlots.forEach((key, value) => slots['$key'] = '$value');
    }
    final acceptance = <Criterion>[];
    final rawAcceptance = json['acceptance'];
    if (rawAcceptance is List) {
      for (final row in rawAcceptance) {
        if (row is Map) {
          acceptance.add(Criterion.fromJson(Map<String, dynamic>.from(row)));
        }
      }
    }
    return Solution(
      slug: '${json['slug'] ?? ''}',
      name: '${json['name'] ?? ''}',
      slots: slots,
      acceptance: acceptance,
    );
  }
}

/// 一条验收标准。
class Criterion {
  /// 构造一条验收标准。
  const Criterion({required this.id, required this.standard});

  /// 标准 id，判定记录按它落 key。
  final String id;

  /// 标准正文。
  final String standard;

  /// 从 provider 下发的 JSON 解析。
  factory Criterion.fromJson(Map<String, dynamic> json) => Criterion(
        id: '${json['id'] ?? ''}',
        standard: '${json['standard'] ?? ''}',
      );
}
