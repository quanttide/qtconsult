import 'package:flutter/foundation.dart';

import '../models/engagement.dart';
import '../models/solution.dart';

const _currentUser = '林实施';
const _defaultReviewer = '周顾问';

/// 工作台内存台账：方案、版本与 Engagement 共用一份内存状态。
class WorkbenchStore extends ChangeNotifier {
  /// 构造台账；不传时装载样例数据。
  WorkbenchStore({List<Engagement>? engagements, List<Solution>? solutions})
    : _engagements = engagements ?? seedEngagements(DateTime.now()),
      _solutions = solutions ?? seedSolutions(DateTime.now());

  final List<Engagement> _engagements;
  final List<Solution> _solutions;
  int _seq = 100;

  /// 全部 Engagement。
  List<Engagement> get engagements => List.unmodifiable(_engagements);

  /// 全部方案。
  List<Solution> get solutions => List.unmodifiable(_solutions);

  /// 按标识找一条 Engagement。
  Engagement? byId(String id) {
    for (final engagement in _engagements) {
      if (engagement.id == id) return engagement;
    }
    return null;
  }

  /// 按名称找方案。
  Solution? solutionByName(String name) {
    for (final solution in _solutions) {
      if (solution.name == name) return solution;
    }
    return null;
  }

  /// 引用某方案的 Engagement。
  List<Engagement> engagementsForSolution(String name) => [
    for (final engagement in _engagements)
      if (engagement.solution == name) engagement,
  ];

  /// 引用某方案的实施反馈。
  List<({Engagement engagement, EngagementFeedback feedback})>
  feedbacksForSolution(String name) {
    final rows = <({Engagement engagement, EngagementFeedback feedback})>[];
    for (final engagement in _engagements) {
      if (engagement.solution != name) continue;
      for (final feedback in engagement.feedbacks) {
        rows.add((engagement: engagement, feedback: feedback));
      }
    }
    return rows;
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

  /// 登记一个新方案草稿。
  void registerSolution({
    required String name,
    required String direction,
    required String summary,
    required String source,
    required List<String> steps,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || solutionByName(trimmed) != null) return;
    _solutions.insert(
      0,
      Solution(
        name: trimmed,
        direction: direction,
        summary: summary.trim(),
        source: source.trim(),
        status: SolutionStatus.draft,
        versions: [
          SolutionVersion(
            version: 'v0.1',
            note: '初始登记',
            by: _currentUser,
            steps: steps,
          ),
        ],
      ),
    );
    notifyListeners();
  }

  /// 编辑草稿的方案说明、来源与当前版本步骤。
  void editDraft(
    String name, {
    required String source,
    required String summary,
    required List<String> steps,
  }) {
    final solution = solutionByName(name);
    if (solution == null || solution.status != SolutionStatus.draft) return;
    solution.source = source.trim();
    solution.summary = summary.trim();
    solution.currentVersion.steps
      ..clear()
      ..addAll(steps);
    notifyListeners();
  }

  /// 草稿提交评审；无来源不能提交。
  void submitReview(String name) {
    final solution = solutionByName(name);
    if (solution == null || solution.status != SolutionStatus.draft) return;
    if (!solution.hasSource) return;
    solution.status = SolutionStatus.review;
    notifyListeners();
  }

  /// 评审通过并上架当前版本。
  void approveSolution(String name, {required String reviewer}) {
    final solution = solutionByName(name);
    if (solution == null || solution.status != SolutionStatus.review) return;
    if (reviewer.trim().isEmpty) return;
    solution.currentVersion
      ..reviewer = reviewer.trim()
      ..publishedAt = DateTime.now();
    solution.status = SolutionStatus.listed;
    notifyListeners();
  }

  /// 评审打回草稿。
  void rejectSolution(String name) {
    final solution = solutionByName(name);
    if (solution == null || solution.status != SolutionStatus.review) return;
    solution.status = SolutionStatus.draft;
    notifyListeners();
  }

  /// 已上架方案发布新版本；版本只增不改。
  void publishVersion(
    String name, {
    required String note,
    required List<String> steps,
  }) {
    final solution = solutionByName(name);
    if (solution == null || solution.status != SolutionStatus.listed) return;
    if (note.trim().isEmpty) return;
    final next = solution.nextVersion;
    solution.versions.add(
      SolutionVersion(
        version: next,
        note: note.trim(),
        by: _currentUser,
        reviewer: _defaultReviewer,
        publishedAt: DateTime.now(),
        steps: steps,
      ),
    );
    notifyListeners();
  }

  /// 下架已上架方案。
  void offlineSolution(String name) {
    final solution = solutionByName(name);
    if (solution == null || solution.status != SolutionStatus.listed) return;
    solution.status = SolutionStatus.offline;
    notifyListeners();
  }

  /// 重新上架已下架方案。
  void relistSolution(String name) {
    final solution = solutionByName(name);
    if (solution == null || solution.status != SolutionStatus.offline) return;
    solution.status = SolutionStatus.listed;
    notifyListeners();
  }

  /// 废弃方案；废弃是终态。
  void deprecateSolution(String name) {
    final solution = solutionByName(name);
    if (solution == null) return;
    if (solution.status != SolutionStatus.listed &&
        solution.status != SolutionStatus.offline) {
      return;
    }
    solution.status = SolutionStatus.deprecated;
    notifyListeners();
  }
}

/// 样例方案：覆盖已上架多版本、待评审与草稿三种状态。
List<Solution> seedSolutions(DateTime now) => [
  Solution(
    name: '工程生命周期交付',
    direction: '工程交付',
    summary: '把一个工程从规划到监控按阶段逐项交付，每阶段有明确动作与验收。',
    source:
        'https://github.com/quanttide/quanttide-devops/blob/main/docs/handbook/stage/index.md',
    status: SolutionStatus.listed,
    versions: [
      SolutionVersion(
        version: 'v1.0',
        note: '初始上架',
        by: '林实施',
        reviewer: '周顾问',
        publishedAt: now.subtract(const Duration(days: 30)),
        steps: const [
          '规划：需求与任务管理',
          '开发：子模块化开发管理',
          '构建与发布：状态管理与版本发布',
          '部署与运维：持续部署与日常监控',
        ],
      ),
      SolutionVersion(
        version: 'v1.1',
        note: '发布补回滚预案、监控补告警，同步更新步骤清单',
        by: '林实施',
        reviewer: '周顾问',
        publishedAt: now.subtract(const Duration(hours: 12)),
        steps: const [
          '规划：需求与任务管理',
          '开发：子模块化开发管理',
          '构建与发布：状态管理、版本发布与回滚预案',
          '部署与运维：持续部署与运行监控告警',
        ],
      ),
    ],
  ),
  Solution(
    name: '商务调研：从识别客户到项目启动',
    direction: '商务接单',
    summary: '售前阶段的完整走法，任何一项基石不明确都不进入报价。',
    source:
        'https://github.com/quanttide/quanttide-business/blob/main/docs/handbook/intro/clarify.md',
    status: SolutionStatus.listed,
    versions: [
      SolutionVersion(
        version: 'v1.0',
        note: '初始上架',
        by: '周顾问',
        reviewer: '林实施',
        publishedAt: now.subtract(const Duration(days: 40)),
        steps: const ['识别客户与定义服务', '获取销售线索', '评估项目需求', '售前清单验收'],
      ),
    ],
  ),
  Solution(
    name: '人才培养体系',
    direction: '人才培养与雇佣',
    summary: '以真实业务为教材，在容错空间中完成从执行到思考再到带人的角色跃迁。',
    source:
        'https://github.com/quanttide/quanttide-human/blob/main/docs/handbook/training/index.md',
    status: SolutionStatus.listed,
    versions: [
      SolutionVersion(
        version: 'v1.0',
        note: '初始上架',
        by: '林实施',
        reviewer: '周顾问',
        publishedAt: now.subtract(const Duration(days: 40)),
        steps: const ['以真实业务为教材', '渐进式授权，管理者兜底', '沉淀为带教手册'],
      ),
      SolutionVersion(
        version: 'v1.1',
        note: '依据实训基地实施反馈，手册补晋升通道一章',
        by: '林实施',
        reviewer: '周顾问',
        publishedAt: now.subtract(const Duration(hours: 1)),
        steps: const [
          '以真实业务为教材',
          '渐进式授权，管理者兜底',
          '沉淀为带教手册',
          '晋升通道：把晋升标准写进手册第三章',
        ],
      ),
    ],
  ),
  Solution(
    name: 'AI 办公平台选择',
    direction: '办公工作流',
    summary: '企业 AI 办公升级改造的平台选型：WorkBuddy 是计算单元，腾讯文档是存储单元。',
    source:
        'https://github.com/quanttide/quanttide-profile-of-consulting-management/blob/main/vibe-working/platform-decision/index.md',
    status: SolutionStatus.listed,
    versions: [
      SolutionVersion(
        version: 'v0.1',
        note: '初始上架（方案已形成，步骤随实施补充）',
        by: '林实施',
        reviewer: '周顾问',
        publishedAt: now.subtract(const Duration(days: 20)),
      ),
    ],
  ),
  Solution(
    name: '需求梳理五步',
    direction: '需求与设计',
    summary: '自下而上从素材归纳出用户故事地图，结构从素材浮现，不预设骨架再填内容。',
    source:
        'https://github.com/quanttide/quanttide-product/blob/main/docs/handbook/stage/clarify.md',
    status: SolutionStatus.review,
    versions: [
      SolutionVersion(
        version: 'v1.0',
        note: '初始稿，待评审',
        by: '周顾问',
        steps: const [
          '确定用户画像：一行定视角，不自行假设',
          '收集素材：捕捉「用户要…」句式，保留来源',
          '归纳层级：活动、任务、故事细节三层',
          '人工调整：人调层级与颗粒度，反馈给 AI',
          '评审确认：主线清晰、视角一致、素材无遗漏',
        ],
      ),
    ],
  ),
  Solution(
    name: 'AI 编程工作流',
    direction: '办公工作流',
    summary: '把 AI 编程工作流落到团队日常开发里：选工具、定边界、跑试点。',
    source: '',
    status: SolutionStatus.draft,
    versions: [
      SolutionVersion(
        version: 'v0.1',
        note: '初始草稿',
        by: '林实施',
        steps: const ['梳理团队研发流程与 AI 可介入点', '选定代码助手与权限边界', '试点团队落地并收集问题'],
      ),
    ],
  ),
];

/// 样例 Engagement：覆盖实施、验收、反馈与未指派几个情形。
List<Engagement> seedEngagements(DateTime now) => [
  Engagement(
    id: 'EG-01',
    solution: 'AI 办公平台选择',
    solutionVersion: 'v0.1',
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
    solutionVersion: 'v1.0',
    client: '实训基地',
    owner: null,
    dueAt: now.add(const Duration(days: 21)),
    stage: EngagementStage.matching,
    steps: [
      EngagementStep(id: 's21', text: '规划：需求与任务管理'),
      EngagementStep(id: 's22', text: '开发：子模块化开发管理'),
      EngagementStep(id: 's23', text: '构建与发布：状态管理与版本发布'),
      EngagementStep(id: 's24', text: '部署与运维：持续部署与日常监控'),
    ],
  ),
  Engagement(
    id: 'EG-03',
    solution: '商务调研：从识别客户到项目启动',
    solutionVersion: 'v1.0',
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
    solutionVersion: 'v1.0',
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
