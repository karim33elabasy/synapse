import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/sync_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';

/// A Settings list page: back arrow, title, an Add button and the five data states
/// (loading, empty, error, offline, content) in one place.
class SettingsListScaffold<T> extends StatelessWidget {
  const SettingsListScaffold({
    required this.title,
    required this.icon,
    required this.state,
    required this.emptyTitle,
    required this.addLabel,
    required this.onAdd,
    required this.onRetry,
    required this.itemsBuilder,
    this.backKey = 'back_to_settings',
    super.key,
  });

  final String title;
  final IconData icon;
  final StreamState<List<T>> state;
  final String emptyTitle;
  final String addLabel;
  final VoidCallback onAdd;
  final VoidCallback onRetry;
  final String backKey;

  /// The rows, already laid out (a plain column or a reorderable list).
  final Widget Function(BuildContext context, List<T> items, bool writable) itemsBuilder;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          leading: AppIconButton(
            key: ValueKey<String>(backKey),
            icon: AppIcons.back(context),
            tooltip: CommonStrings.back.tr(),
            onPressed: () => context.go(AppRoutes.settings),
          ),
          title: title,
        ),
        Expanded(
          child: OnlineScope(
            builder: (BuildContext context, bool online) {
              final bool writable = online && LicenceWriteScope.canWrite(context);
              final StreamState<List<T>> s = state;
              if (s is FailureStreamState<List<T>>) {
                return AppErrorState(
                  message: s.failure.messageKey.tr(),
                  retryLabel: SyncStrings.retry.tr(),
                  onRetry: onRetry,
                );
              }
              if (s is! SuccessStreamState<List<T>>) {
                return const AppSkeleton();
              }
              final List<T> items = s.data;
              return SingleChildScrollView(
                padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s16,
                  children: <Widget>[
                    if (!online)
                      Text(
                        SettingsStrings.needsInternetHint.tr(),
                        style: context.type.body.copyWith(color: c.warning),
                      ),
                    if (writable)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: AppButton(
                          key: const ValueKey<String>('list_add'),
                          label: addLabel,
                          icon: AppIcons.add,
                          onPressed: onAdd,
                        ),
                      ),
                    if (items.isEmpty)
                      AppEmptyState(icon: icon, title: emptyTitle)
                    else
                      itemsBuilder(context, items, writable),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// "{n} patients" next to a row; hidden while the count loads.
/// How many patients use a row. The count is read once per row, not on every rebuild.
class UseCount extends StatefulWidget {
  const UseCount({required this.id, required this.load, super.key});
  final String id;
  final Future<int> Function(String id) load;

  @override
  State<UseCount> createState() => _UseCountState();
}

class _UseCountState extends State<UseCount> {
  late Future<int> _future = widget.load(widget.id);

  @override
  void didUpdateWidget(UseCount old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) {
      _future = widget.load(widget.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<int> snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        return Text(
          PatientsStrings.payersUsing.counted(snap.data ?? 0),
          style: context.type.body.copyWith(color: context.colors.textMuted),
        );
      },
    );
  }
}
