import 'package:equatable/equatable.dart';

class TaskRole extends Equatable {
  const TaskRole({required this.id, required this.name, this.key});

  final String id;

  /// `receptionist`, `branch_manager`… for the built-in roles; null for the clinic's own.
  final String? key;
  final String name;

  @override
  List<Object?> get props => <Object?>[id, key, name];
}

class TaskMember extends Equatable {
  const TaskMember({required this.id, required this.name, this.roleId, this.isSystem = false});

  final String id;
  final String name;
  final String? roleId;

  /// The hidden "Synapse team" member (specs/016 US7): named in history, never offered as a choice.
  final bool isSystem;

  @override
  List<Object?> get props => <Object?>[id, name, roleId, isSystem];
}

/// A branch a task can be kept to.
class TaskBranch extends Equatable {
  const TaskBranch({required this.id, required this.name});

  final String id;
  final String name;

  @override
  List<Object?> get props => <Object?>[id, name];
}

/// The roles and people a task can be given to, and the branches it can be kept to.
class TaskPeople extends Equatable {
  const TaskPeople({
    this.roles = const <TaskRole>[],
    this.members = const <TaskMember>[],
    this.branches = const <TaskBranch>[],
  });

  final List<TaskRole> roles;
  final List<TaskMember> members;

  /// The clinic's active branches.
  final List<TaskBranch> branches;

  String? branchName(String? id) {
    for (final TaskBranch b in branches) {
      if (b.id == id) {
        return b.name;
      }
    }
    return null;
  }

  /// The receptionists' role: the default "assign to".
  TaskRole? get reception {
    for (final TaskRole r in roles) {
      if (r.key == 'receptionist') {
        return r;
      }
    }
    return null;
  }

  String? memberName(String? id) {
    for (final TaskMember m in members) {
      if (m.id == id) {
        return m.name;
      }
    }
    return null;
  }

  TaskRole? role(String? id) {
    for (final TaskRole r in roles) {
      if (r.id == id) {
        return r;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => <Object?>[roles, members, branches];
}
