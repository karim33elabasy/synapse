import 'package:easy_localization/easy_localization.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

/// «الحساب»: how the doctor is paid lives on its own tab (review B item 3), not under the details.
class DoctorPayTab extends StatelessWidget {
  const DoctorPayTab({required this.doctor, super.key});

  final DoctorEntity doctor;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(DoctorsStrings.payTabTitle.tr(), style: context.type.subtitle),
          Text(
            DoctorsStrings.payTabBody.tr(args: <String>[doctor.displayName]),
            style: context.type.body.copyWith(color: context.colors.textSecondary),
          ),
          AppButton(
            key: const ValueKey<String>('doctor_pay'),
            label: DoctorPayStrings.tabPlan.tr(),
            icon: AppIcons.wallet,
            onPressed: () => context.go(AppRoutes.doctorPayOf(doctor.id)),
          ),
        ],
      ),
    );
  }
}
