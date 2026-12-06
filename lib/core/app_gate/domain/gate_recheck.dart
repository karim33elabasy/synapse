import 'package:synapse/core/licence/domain/licence_recheck.dart';

/// Asks the gate to decide again now (a lease was kept, a server contact). The same pulse as the licence's.
class GateRecheck extends LicenceRecheck {}
