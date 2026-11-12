/// Route paths (contracts/ui-contract.md). Paths carry ids only, never names or phones.
abstract class AppRoutes {
  static const String root = '/';
  static const String patients = '/patients';
  static const String patientsNew = '/patients/new';
  static const String patientProfile = '/patients/:id';
  static const String comingSoon = '/coming-soon/:section';
  static const String gallery = '/dev/gallery';
  static const String welcome = '/welcome';
  static const String registerPc = '/welcome/register-pc';
  static const String practiceData = '/welcome/practice-data';
  static const String settings = '/settings';
  static const String thisPc = '/settings/this-pc';
  static const String staff = '/settings/staff';
  static const String clinicSettings = '/settings/clinic';
  static const String syncAttention = '/sync/attention';

  static String patient(String id) => '/patients/$id';
  static String soon(String section) => '/coming-soon/$section';

  static const List<String> soonSections = <String>[
    'today',
    'calendar',
    'queue',
    'money',
    'reports',
  ];
}
