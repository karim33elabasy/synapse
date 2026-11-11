import 'package:get_it/get_it.dart';

final GetIt getIt = GetIt.instance;

/// Registers every dependency once, in the order set by docs/ARCHITECTURE.md section 5.
Future<void> setupLocator() async {
  // ========================= Core =========================
  // ===================== Secure storage ===================
  // ====================== Database ========================
  // ======================== Auth ==========================
  // ===================== Data sources =====================
  // ====================== Repositories ====================
  // ======================= Use cases ======================
}
