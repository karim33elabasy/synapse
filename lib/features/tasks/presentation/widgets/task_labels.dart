import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';
import 'package:synapse/features/tasks/domain/task_people.dart';

/// "Reception (all receptionists)", "All doctors"… or the clinic's own role name.
String taskRoleLabel(TaskRole r) => switch (r.key) {
  'receptionist' => TaskStrings.roleReception.tr(),
  'branch_manager' => TaskStrings.roleBranchManager.tr(),
  'doctor' => TaskStrings.roleDoctor.tr(),
  'accountant' => TaskStrings.roleAccountant.tr(),
  'owner' => TaskStrings.roleOwner.tr(),
  _ => TaskStrings.roleOther.tr(args: <String>[r.name]),
};

/// Who a task or routine is for, in words, with its branch when the clinic has more than one.
String taskForLabel(TaskBase t, TaskPeople people) {
  final String who = switch (t.assignTo) {
    TaskAssign.member => memberNameLabelOrNull(people.memberName(t.memberId)) ?? '—',
    TaskAssign.role => people.role(t.roleId) == null ? '—' : taskRoleLabel(people.role(t.roleId)!),
    TaskAssign.branch => TaskStrings.forEveryone.tr(),
  };
  final String? branch = people.branches.length > 1 ? people.branchName(t.branchId) : null;
  return branch == null ? who : '$who · $branch';
}

/// One choice of "For": a person, a role, or everyone at the branch.
class TaskFor {
  const TaskFor(this.assign, this.id, this.label);

  final TaskAssign assign;

  /// The member or role id; null for everyone.
  final String? id;
  final String label;

  static List<TaskFor> options(TaskPeople p) => <TaskFor>[
    if (p.reception != null) TaskFor(TaskAssign.role, p.reception!.id, taskRoleLabel(p.reception!)),
    const TaskFor(TaskAssign.branch, null, ''),
    for (final TaskRole r in p.roles)
      if (r.id != p.reception?.id) TaskFor(TaskAssign.role, r.id, taskRoleLabel(r)),
    for (final TaskMember m in p.members)
      if (!m.isSystem) TaskFor(TaskAssign.member, m.id, m.name),
  ];

  String get text => assign == TaskAssign.branch ? TaskStrings.forEveryone.tr() : label;

  bool matches(TaskBase t) =>
      t.assignTo == assign &&
      switch (assign) {
        TaskAssign.member => t.memberId == id,
        TaskAssign.role => t.roleId == id,
        TaskAssign.branch => true,
      };

  @override
  bool operator ==(Object other) => other is TaskFor && other.assign == assign && other.id == id;

  @override
  int get hashCode => Object.hash(assign, id);
}
