import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/expenses/domain/rules/expense_rules.dart';

/// Who decides a "To review" entry (readiness D2, the server's `decide_review_flag`).
abstract class ReviewRules {
  /// An open entry older than this many days is highlighted (QA fix B, F31).
  static const int agedAfterDays = 3;

  /// Nobody decides an entry they made themselves; the owner may (nobody is above the owner). No
  /// session (plain tests), or an entry whose author is not known: yes, the server checks again.
  static bool mayDecide(CurrentMember? member, ReviewFlagEntity f) {
    if (member == null || f.authorId == null || f.authorId != member.memberId) {
      return true;
    }
    return ExpenseRules.isOwner(member);
  }
}
