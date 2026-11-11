/// Who is acting, on which device. Slice 002 replaces the implementation;
/// callers never change.
abstract class CurrentIdentity {
  String get orgId;
  String get branchId;
  String get branchCode;
  String get memberId;
  String get deviceId;
  String get deviceCode;
}
