/// What the practice-data screen needs to finish a registration. Carried in the route's
/// `extra`, never in the path (paths carry no names).
class RegisterArgs {
  const RegisterArgs({required this.memberId, required this.branchId, required this.name});

  final String memberId;
  final String branchId;
  final String name;
}
