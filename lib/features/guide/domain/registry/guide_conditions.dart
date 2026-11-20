import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/guide/domain/guide_card.dart';
import 'package:synapse/features/guide/domain/guide_facts.dart';
import 'package:synapse/features/guide/domain/registry/guide_triggers.dart';
import 'package:synapse/features/guide/domain/today_entities.dart';

/// Condition key → done, and applies-when key → shown, for one subject (specs/013 R1). Every body
/// reads facts that already exist on the desk; nothing here queries.
abstract class GuideConditions {
  static bool done(String key, GuideFacts f, GuideSubject s) {
    final TodayTicket? t = _ticket(f, s);
    final GuidePracticeFacts? p = f.practice;
    switch (key) {
      case 'ticket_fee_paid':
      case 'visit_collected':
        return t != null && t.owedMinor <= 0;
      case 'ticket_in_room':
        return t != null && (t.status == 'in_room' || t.status == 'done');
      case 'profile_complete':
        return s.contactId == null || !f.needsCompletion.contains(s.contactId);
      case 'visit_recorded':
        return t != null && t.hasVisit;
      case 'next_visit_booked':
        return t != null && t.nextBooked;
      case 'absence_all_decided':
        return s.itemOf(DoNowKind.absenceDecide) == null;
      case 'absence_all_called':
        return s.itemOf(DoNowKind.absenceCalls) == null;
      case 'cash_day_open':
        return f.cash.open;
      case 'calls_done':
        return !f.attention.any(
          (DoNowItem i) => i.kind == DoNowKind.reminderCall || i.kind == DoNowKind.changeCall,
        );
      case 'no_patients_waiting':
        return f.today.waitingTotal == 0;
      case 'all_visits_collected':
        return !f.attention.any((DoNowItem i) => i.kind == DoNowKind.toPay);
      case 'cash_day_closed':
        return !f.cash.open;
      case 'attention_cleared':
        return s.items.isEmpty || !f.attention.any((DoNowItem i) => i.id == s.items.first.id);
      case 'pc_online':
        final DateTime? last = f.lastContactAt;
        return last == null ||
            f.now.toUtc().difference(last.toUtc()).inHours < f.settings.offlineWarnH;
      case 'licence_renewed':
        return f.licenceDaysLeft == null || f.licenceDaysLeft! > 7;
      case 'sync_issue_resolved':
        return f.openSyncIssues == 0;
      case 'doctor_in':
        return !f.lateDoctors.any((GuideLateDoctor d) => d.id == s.id);
      case 'practice_registered':
        return p != null && p.now.patients > p.start.patients;
      case 'practice_booked':
        return p != null && p.now.bookings > p.start.bookings;
      case 'practice_checked_in':
        return p != null && p.now.tickets > p.start.tickets;
      case 'practice_called':
        return p != null && p.now.called > p.start.called;
      case 'practice_visit':
        return p != null && p.now.visits > p.start.visits;
      case 'practice_paid':
        return p != null && p.now.payments > p.start.payments;
      case 'practice_ended':
        return p == null || p.ended;
      case 'doctors_paid':
        return f.doctorsDue == 0;
      case 'expense_recorded_this_month':
        final String template = GuideTriggers.expenseTemplateOf(s);
        return !f.dueExpenses.any(
          (({String id, String name, int amountMinor}) e) => e.id == template,
        );
      case 'every_doctor_has_plan':
        return f.doctorsWithoutPlan.isEmpty;
    }
    return false;
  }

  static bool applies(String key, GuideFacts f, GuideSubject s) {
    final String? doctor = s.doctorId;
    switch (key) {
      case 'fee_on_arrival':
        return f.feeOnArrival;
      case 'follow_up_offered':
        return doctor != null && (f.followUps[doctor] ?? false);
      case 'reception_records':
        return doctor == null || (f.workModes[doctor] ?? 'reception_all') != 'doctor_records';
      case 'needs_completion':
        return s.contactId != null && f.needsCompletion.contains(s.contactId);
      case 'has_calls':
        return f.attention.any(
          (DoNowItem i) => i.kind == DoNowKind.reminderCall || i.kind == DoNowKind.changeCall,
        );
      case 'patients_waiting':
        return f.today.waitingTotal > 0;
      case 'visits_unpaid':
        return f.attention.any((DoNowItem i) => i.kind == DoNowKind.toPay);
      case 'doctor_pay_used':
        return f.doctorPayUsed;
    }
    return true;
  }

  static TodayTicket? _ticket(GuideFacts f, GuideSubject s) {
    final String? id = s.ticketId;
    if (id == null) {
      return null;
    }
    for (final TodayTicket t in f.today.tickets) {
      if (t.id == id) {
        return t;
      }
    }
    return null;
  }
}
