import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:quanttide_consult/quanttide_consult.dart';

import '../models/engagement.dart';

const _currentUser = '林实施';

/// 工作台内存台账：方案与 Engagement 共用一份内存状态。
class WorkbenchStore extends ChangeNotifier {
  /// 构造台账；不传时装载样例数据。
  WorkbenchStore({
    List<Engagement>? engagements,
    List<Solution>? solutions,
    Map<String, String>? solutionAuthors,
  }) : _engagements = engagements ?? seedEngagements(DateTime.now()),
       _solutions = [...(solutions ?? seedSolutions())],
       _solutionAuthors = {...(solutionAuthors ?? seedSolutionAuthors())};

  final List<Engagement> _engagements;
  final List<Solution> _solutions;
  final Map<String, String> _solutionAuthors;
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

  /// 按方案名（`Solution.name`）找方案。
  Solution? solutionByName(String name) {
    for (final solution in _solutions) {
      if (solution.name == name) return solution;
    }
    return null;
  }

  /// 方案作者；没有显式指派时为 null。
  String? solutionAuthorOf(String name) => _solutionAuthors[name];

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

  /// 登记一份方案；id 为空时由台账生成，校验失败时抛 `ValidationError`。
  void registerSolution(Solution solution) {
    solution.validateForCreate();
    if (solutionByName(solution.name) != null) return;
    final stored = Solution(
      id: solution.id.isEmpty ? _newId() : solution.id,
      name: solution.name,
      parent: solution.parent,
      title: solution.title,
      description: solution.description,
      content: solution.content,
    );
    _solutions.insert(0, stored);
    _solutionAuthors[stored.name] = _currentUser;
    notifyListeners();
  }
}

String _newId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// 样例方案作者：显式责任指派，不随方案正文下发。
Map<String, String> seedSolutionAuthors() => const {
  'devops-engineering-delivery': '林实施',
  'business-research': '周顾问',
  'talent-development': '林实施',
  'vibe-working-platform': '林实施',
  'requirement-clarification': '周顾问',
  'vibe-coding-workflow': '林实施',
};

/// 样例方案：标准库 `Solution` 六字段契约。
List<Solution> seedSolutions() => const [
  Solution(
    id: '6f1c2a9e-3b4d-4c8a-9e2f-7a5b1d3c6e01',
    name: 'devops-engineering-delivery',
    title: '工程生命周期交付',
    description: '把一个工程从规划到监控按阶段逐项交付，每阶段有明确动作与验收。',
    content:
        '## 困境\n\n'
        '工程从规划到运维各阶段各自为政，交付缺口没有统一对照。\n\n'
        '## 原因\n\n'
        '缺少按阶段划分的共同动作与验收口径，问题只能靠个人经验补。\n\n'
        '## 处方\n\n'
        '按阶段逐项交付，每阶段有明确动作与验收。\n\n'
        '1. 规划：需求与任务管理\n'
        '2. 开发：子模块化开发管理\n'
        '3. 构建与发布：状态管理、版本发布与回滚预案\n'
        '4. 部署与运维：持续部署与运行监控告警\n\n'
        '方法本体见 [咨询档案](https://github.com/quanttide/quanttide-devops/blob/main/docs/handbook/stage/index.md)。\n\n'
        '## 反馈\n\n'
        '- [ ] 每个阶段都有明确交付物与验收记录。\n'
        '- [ ] 换人接手能只照手册跑通一次发布。\n',
  ),
  Solution(
    id: '6f1c2a9e-3b4d-4c8a-9e2f-7a5b1d3c6e02',
    name: 'business-research',
    title: '商务调研：从识别客户到项目启动',
    description: '售前阶段的完整走法，任何一项基石不明确都不进入报价。',
    content:
        '## 困境\n\n'
        '售前阶段跳步报价，项目启动后才发现需求、预算或边界没对齐。\n\n'
        '## 原因\n\n'
        '缺少统一的售前检查点，线索到报价之间没有可核对的基石。\n\n'
        '## 处方\n\n'
        '按售前流程逐项确认，基石不明确不进入报价。\n\n'
        '1. 识别客户与定义服务\n'
        '2. 获取销售线索\n'
        '3. 评估项目需求\n'
        '4. 售前清单验收\n\n'
        '方法本体见 [咨询档案](https://github.com/quanttide/quanttide-business/blob/main/docs/handbook/intro/clarify.md)。\n\n'
        '## 反馈\n\n'
        '- [ ] 报价前售前清单逐项有结论。\n'
        '- [ ] 项目启动后无需回头补售前确认。\n',
  ),
  Solution(
    id: '6f1c2a9e-3b4d-4c8a-9e2f-7a5b1d3c6e03',
    name: 'talent-development',
    title: '人才培养体系',
    description: '以真实业务为教材，在容错空间中完成从执行到思考再到带人的角色跃迁。',
    content:
        '## 困境\n\n'
        '新人只能跟着老同事边做边学，带不过来，教过的东西也留不下来。\n\n'
        '## 原因\n\n'
        '培养依赖在场的人，缺少以真实业务为教材的固定走法。\n\n'
        '## 处方\n\n'
        '以真实业务为教材，渐进授权，把经验沉淀成手册。\n\n'
        '1. 以真实业务为教材\n'
        '2. 渐进式授权，管理者兜底\n'
        '3. 沉淀为带教手册\n'
        '4. 晋升通道：把晋升标准写进手册第三章\n\n'
        '方法本体见 [咨询档案](https://github.com/quanttide/quanttide-human/blob/main/docs/handbook/training/index.md)。\n\n'
        '## 反馈\n\n'
        '- [ ] 新人能只照带教手册完成一项真实任务。\n'
        '- [ ] 带教过程沉淀出可复用的手册章节。\n',
  ),
  Solution(
    id: '6f1c2a9e-3b4d-4c8a-9e2f-7a5b1d3c6e04',
    name: 'vibe-working-platform',
    title: 'AI 办公平台选择',
    description: '企业 AI 办公升级改造的平台选型：WorkBuddy 是计算单元，腾讯文档是存储单元。',
    content:
        '## 困境\n\n'
        '公司想把 AI 装进日常办公，可选平台很多，说不清先选哪个、怎么配。\n\n'
        '## 原因\n\n'
        '计算、存储与连接器没有分开选型，买完账号却没人用。\n\n'
        '## 处方\n\n'
        '先选平台再把接进日常工作的走法做成方案。\n\n'
        '1. 选平台：WorkBuddy 作计算单元、腾讯文档作存储单元\n'
        '2. 做流程：把 AI 接进日常工作的具体走法做成可交付方案\n\n'
        '方法本体见 [咨询档案](https://github.com/quanttide/quanttide-profile-of-consulting-management/blob/main/vibe-working/platform-decision/index.md)。\n\n'
        '## 反馈\n\n'
        '- [ ] 员工能让 AI 读写本人有权限的文档。\n'
        '- [ ] 换人复核能只照方案跑通一次。\n',
  ),
  Solution(
    id: '6f1c2a9e-3b4d-4c8a-9e2f-7a5b1d3c6e05',
    name: 'requirement-clarification',
    title: '需求梳理五步',
    description: '自下而上从素材归纳出用户故事地图，结构从素材浮现，不预设骨架再填内容。',
    content:
        '## 困境\n\n'
        '需求讨论靠拍脑袋列功能，结构预设后再填内容，遗漏真实诉求。\n\n'
        '## 原因\n\n'
        '素材没有被完整收集与归纳，视角与颗粒度没有对齐。\n\n'
        '## 处方\n\n'
        '自下而上从素材归纳用户故事地图。\n\n'
        '1. 确定用户画像：一行定视角，不自行假设\n'
        '2. 收集素材：捕捉「用户要…」句式，保留来源\n'
        '3. 归纳层级：活动、任务、故事细节三层\n'
        '4. 人工调整：人调层级与颗粒度，反馈给 AI\n'
        '5. 评审确认：主线清晰、视角一致、素材无遗漏\n\n'
        '方法本体见 [咨询档案](https://github.com/quanttide/quanttide-product/blob/main/docs/handbook/stage/clarify.md)。\n\n'
        '## 反馈\n\n'
        '- [ ] 故事地图每一条都能追到原始素材。\n'
        '- [ ] 评审时无需回头追问用户画像。\n',
  ),
  Solution(
    id: '6f1c2a9e-3b4d-4c8a-9e2f-7a5b1d3c6e06',
    name: 'vibe-coding-workflow',
    title: 'AI 编程工作流',
    description: '把 AI 编程工作流落到团队日常开发里：选工具、定边界、跑试点。',
    content:
        '## 困境\n\n'
        '团队想把 AI 编程用起来，但选工具、权限边界与试点没有统一走法。\n\n'
        '## 原因\n\n'
        '把工具采购当成起点，缺少从研发流程到试点的落地步骤。\n\n'
        '## 处方\n\n'
        '按团队研发流程落 AI 编程工作流。\n\n'
        '1. 梳理团队研发流程与 AI 可介入点\n'
        '2. 选定代码助手与权限边界\n'
        '3. 试点团队落地并收集问题\n\n'
        '## 反馈\n\n'
        '- [ ] 试点团队能只照手册完成一次改动并上线。\n'
        '- [ ] 权限边界经复核不会越权读仓库。\n',
  ),
];

/// 样例 Engagement：覆盖实施、验收、反馈与未指派几个情形。
List<Engagement> seedEngagements(DateTime now) => [
  Engagement(
    id: 'EG-01',
    solution: 'vibe-working-platform',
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
    solution: 'devops-engineering-delivery',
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
    solution: 'business-research',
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
    solution: 'talent-development',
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
