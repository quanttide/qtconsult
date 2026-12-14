import 'package:flutter/material.dart';

import '../interaction/work_item.dart';
import '../models/engagement.dart';
import '../stores/workbench_store.dart';
import 'work_item_dialogs.dart';

/// 执行 Engagement 工作项的领域命令，弹窗收集必要输入。
Future<void> runEngagementWorkAction(
  BuildContext context, {
  required WorkbenchStore store,
  required Engagement engagement,
  required WorkItem item,
}) async {
  if (!item.action.available) return;
  final actionType = item.action.type;
  if (actionType == 'advance_stage') {
    final next = engagement.stage.next;
    if (next == null) return;
    final note = await showAdvanceDialog(context, nextStageLabel: next.label);
    if (note != null) store.advance(engagement.id, note: note);
    return;
  }
  if (actionType == 'add_quote_deliverable' ||
      actionType == 'add_deliverable') {
    final result = await showDeliverableDialog(
      context,
      initialType: actionType == 'add_quote_deliverable' ? '报价单' : '文档',
    );
    if (result == null) return;
    store.addDeliverable(
      engagement.id,
      name: result.name,
      type: result.type,
      url: result.url,
    );
    return;
  }
  if (actionType == 'fill_acceptance') {
    final result = await showAcceptanceDialog(context);
    if (result == null) return;
    store.submitAcceptance(
      engagement.id,
      passed: result.passed,
      conclusion: result.conclusion,
    );
    return;
  }
  if (actionType == 'submit_feedback') {
    final result = await showFeedbackDialog(context);
    if (result == null) return;
    store.submitFeedback(
      engagement.id,
      effect: result.effect,
      issues: result.issues,
    );
  }
}
