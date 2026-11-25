import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/router/app_routes.dart';

/// Who may open each Growth screen (specs/019 FR-003, FR-004). The routes themselves are added with their screens
/// (T018 and later), listed before `/reports/:id`; everyone else gets "not found", and their PC holds none of the
/// money rows anyway (streams and RLS, research R13).
abstract final class GrowthRoutes {
  /// The Growth section, the dashboard, the funnel and the flows page: reports.growth.
  static bool canOpenGrowth(bool Function(Permission p) can) => can(Permission.reportsGrowth);

  /// "Synapse earned you" detail and the weekly reports: reports.money_ads as well.
  static bool canOpenMoney(bool Function(Permission p) can) =>
      can(Permission.reportsGrowth) && can(Permission.reportsMoneyAds);

  /// Whether [location] is a Growth page and [can] lets the member open it.
  static bool allowed(String location, bool Function(Permission p) can) {
    final String path = Uri.parse(location).path;
    if (path == AppRoutes.growthEarned || path.startsWith(AppRoutes.growthWeekly)) {
      return canOpenMoney(can);
    }
    return canOpenGrowth(can);
  }
}
