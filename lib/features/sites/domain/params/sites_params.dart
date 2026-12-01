import 'package:equatable/equatable.dart';

class CreateSiteParams extends Equatable {
  const CreateSiteParams({required this.subdomain, required this.template});

  final String subdomain;
  final String template;

  @override
  List<Object?> get props => <Object?>[subdomain, template];
}

class SetSiteLanguagesParams extends Equatable {
  const SetSiteLanguagesParams({required this.defaultLang, required this.extra});

  final String defaultLang;
  final List<String> extra;

  @override
  List<Object?> get props => <Object?>[defaultLang, extra];
}
