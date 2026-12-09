import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/ad_cash/domain/entities/ads_manager.dart';

/// A refusal of an ads action with the server's short code; the screen has plain words for each
/// (`adcash.manage.error.<code>`), and falls back to a general sentence.
class AdsActionFailure extends Failure {
  const AdsActionFailure(this.code)
    : super(errorMessage: 'ads_$code', messageKey: 'adcash.manage.error.$code');

  final String code;

  /// The codes the translation files hold; any other code shows [fallbackKey].
  static const Set<String> known = <String>{
    'no_meta_connection',
    'token_expired',
    'token_revoked',
    'no_ads_read',
    'no_ads_manage',
    'account_not_assigned',
    'account_in_other_clinic',
    'unknown_currency',
    'too_many_accounts',
    'sample_mode',
    'not_connected',
    'not_found',
    'actions_limit',
    'pull_now_limit',
    'no_daily_budget',
    'budget_too_big',
    'budget_currency',
    'same_budget',
    'busy',
    'no_page',
    'no_leads_permission',
  };

  static const String fallbackKey = 'adcash.manage.error.other';

  String get shownKey => known.contains(code) ? messageKey : fallbackKey;

  /// Changes the app does not make itself: the screen offers "Open Ads Manager" beside the message.
  bool get needsAdsManager =>
      code == 'no_daily_budget' ||
      code == 'budget_too_big' ||
      code == 'budget_currency' ||
      code == 'no_ads_manage';

  @override
  List<Object?> get props => <Object?>[code];
}

/// The owner's online actions on the clinic's Meta ads (specs/029). Every call needs the internet and
/// `reports.money_ads`; the server checks again.
abstract class AdsManagerRepo {
  Future<Either<Failure, AdsOverview>> overview();

  /// The ad accounts the clinic's Meta sign-in can use.
  Future<Either<Failure, AdAccountChoices>> accounts();

  /// Makes [metaAccountIds] the clinic's connected accounts (an account left out is disconnected; history stays).
  Future<Either<Failure, Unit>> connect(List<String> metaAccountIds);

  Future<Either<Failure, Unit>> disconnect(String metaAccountId);

  /// Campaigns and ad sets with their status and daily budget, read from Meta now.
  Future<Either<Failure, AdStructure>> structure();

  Future<Either<Failure, AdChangeResult>> setStatus({
    required String level,
    required String metaId,
    required bool on,
  });

  Future<Either<Failure, AdChangeResult>> setDailyBudget({
    required String level,
    required String metaId,
    required int dailyBudgetMinor,
  });

  /// Reads the spend again now (at most 4 times an hour).
  Future<Either<Failure, Unit>> syncNow();

  /// Reads new instant-form leads now. Answers how many people were added.
  Future<Either<Failure, int>> syncLeads();
}
