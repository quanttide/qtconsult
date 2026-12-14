import 'package:flutter/foundation.dart';

import '../models/engagement.dart';

/// Engagement 内存台账：provider 还没有 engagement 资源，先用样例跑通主线。
class EngagementStore extends ChangeNotifier {
  /// 构造台账；不传时装载样例数据。
  EngagementStore({List<Engagement>? engagements})
    : _engagements = engagements ?? seedEngagements(DateTime.now());

  final List<Engagement> _engagements;
  int _seq = 100;

  /// 全部 Engagement。
  List<Engagement> get engagements => List.unmodifiable(_engagements);

  /// 按标识找一条 Engagement。
  Engagement? byId(String id) {
    for (final engagement in _engagements) {
      if (engagement.id == id) return engagement;
    }
    return null;
  }

  /// 勾选或取消一条步骤。
  void toggleStep(String engagementId, String stepId) {
    final engagement = byId(engagementId);
    if (engagement == null) return;
    for (final step in engagement.steps) {
      if (step.id == stepId) {
        step.done = !step.done;
        notifyListeners();
        return;
      }
    }
  }

  /// 挂载一份交付物。
  void addDeliverable(
    String engagementId, {
    required String name,
    required String type,
    required String url,
  }) {
    final engagement = byId(engagementId);
    if (engagement == null) return;
    engagement.deliverables.add(
      Deliverable(id: 'd${_seq++}', name: name, type: type, url: url),
    );
    notifyListeners();
  }

  /// 追加一条验收结论。
  void submitAcceptance(
    String engagementId, {
    required bool passed,
    required String conclusion,
  }) {
    final engagement = byId(engagementId);
    if (engagement == null || conclusion.trim().isEmpty) return;
    engagement.acceptances.add(
      Acceptance(passed: passed, conclusion: conclusion.trim()),
    );
    notifyListeners();
  }

  /// 追加一条实施反馈。
  void submitFeedback(
    String engagementId, {
    required String effect,
    required String issues,
  }) {
    final engagement = byId(engagementId);
    if (engagement == null || effect.trim().isEmpty) return;
    engagement.feedbacks.add(
      EngagementFeedback(effect: effect.trim(), issues: issues.trim()),
    );
    notifyListeners();
  }

  /// 推进到下一阶段；必须填推进说明且不被硬门槛阻断。
  void advance(String engagementId, {required String note}) {
    final engagement = byId(engagementId);
    if (engagement == null || note.trim().isEmpty) return;
    final next = engagement.stage.next;
    if (next == null || engagement.advanceBlock != null) return;
    engagement.stage = next;
    notifyListeners();
  }
}

/// 样例数据：覆盖实施、验收、反馈与未指派几个情形。
List<Engagement> seedEngagements(DateTime now) => [
  Engagement(
    id: 'EG-01',
    solution: 'AI 办公平台选择',
    client: 'CEO 办公室',
    owner: '林实施',
    dueAt: now.add(const Duration(days: 8)),
    stage: EngagementStage.delivery,
    steps: [
      EngagementStep(id: 's1', text: '盘点现有文档与工具存量', done: true),
      EngagementStep(id: 's2', text: '确定存储单元与计算单元分工', done: true),
      EngagementStep(id: 's3', text: '试点团队迁移存量文档'),
      EngagementStep(id: 's4', text: '制定使用规范与培训安排'),
    ],
    deliverables: [
      const Deliverable(
        id: 'd1',
        name: '报价单',
        type: '报价单',
        url: 'https://example.test/quote',
      ),
      const Deliverable(
        id: 'd2',
        name: '现状盘点文档',
        type: '文档',
        url: 'https://example.test/inventory',
      ),
    ],
  ),
  Engagement(
    id: 'EG-02',
    solution: '工程生命周期交付',
    client: '实训基地',
    owner: null,
    dueAt: now.add(const Duration(days: 21)),
    stage: EngagementStage.matching,
    steps: [
      EngagementStep(id: 's21', text: '规划：需求与任务管理'),
      EngagementStep(id: 's22', text: '开发：子模块化开发管理'),
      EngagementStep(id: 's23', text: '构建与发布：状态管理与版本发布'),
      EngagementStep(id: 's24', text: '部署与运维：持续部署与运行监控'),
    ],
  ),
  Engagement(
    id: 'EG-03',
    solution: '商务调研：从识别客户到项目启动',
    client: '示例销售企业',
    owner: '周顾问',
    dueAt: now.subtract(const Duration(days: 2)),
    stage: EngagementStage.acceptance,
    steps: [
      EngagementStep(id: 's31', text: '识别客户与定义服务', done: true),
      EngagementStep(id: 's32', text: '获取销售线索', done: true),
      EngagementStep(id: 's33', text: '评估项目需求', done: true),
      EngagementStep(id: 's34', text: '售前清单验收'),
    ],
    deliverables: [
      const Deliverable(
        id: 'd31',
        name: '售前清单',
        type: '文档',
        url: 'https://example.test/precheck',
      ),
      const Deliverable(
        id: 'd32',
        name: '项目需求评估表',
        type: '文档',
        url: 'https://example.test/assessment',
      ),
    ],
  ),
  Engagement(
    id: 'EG-04',
    solution: '人才培养体系',
    client: '实训基地',
    owner: '林实施',
    dueAt: now.add(const Duration(days: 3)),
    stage: EngagementStage.feedback,
    steps: [
      EngagementStep(id: 's41', text: '以真实业务为教材', done: true),
      EngagementStep(id: 's42', text: '渐进式授权，管理者兜底', done: true),
      EngagementStep(id: 's43', text: '沉淀为带教手册', done: true),
    ],
    deliverables: [
      const Deliverable(
        id: 'd41',
        name: '带教手册',
        type: '文档',
        url: 'https://example.test/handbook',
      ),
    ],
    acceptances: const [
      Acceptance(passed: true, conclusion: '交付物逐项通过，基地对接人已确认。'),
    ],
  ),
];
