import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/automation/domain/entities/preset.dart';
import 'package:synapse/features/automation/domain/params/preset_params.dart';
import 'package:synapse/features/automation/domain/repo/presets_repo.dart';
import 'package:synapse/features/automation/domain/rules/preset_rules.dart';
import 'package:synapse/features/automation/domain/usecases/preset_usecases.dart';

class _Repo implements PresetsRepo {
  int calls = 0;

  @override
  Future<Either<Failure, List<Preset>>> list() async {
    calls++;
    return const Right<Failure, List<Preset>>(<Preset>[]);
  }

  @override
  Future<Either<Failure, PresetPreview>> preview({required String presetId}) async {
    calls++;
    return const Right<Failure, PresetPreview>(PresetPreview());
  }

  @override
  Future<Either<Failure, PresetApplied>> apply({required String presetId}) async {
    calls++;
    return const Right<Failure, PresetApplied>(PresetApplied());
  }

  @override
  Future<Either<Failure, int>> saveFromFlow({required SavePresetParams params}) async {
    calls++;
    return const Right<Failure, int>(2);
  }
}

const CurrentMember _team = CurrentMember(
  memberId: 'm-team',
  displayName: 'Synapse team',
  roleKey: RoleKey.synapseTeam,
  permissions: <Never>{},
  isSystem: true,
);
const CurrentMember _owner = CurrentMember(
  memberId: 'm-owner',
  displayName: 'Owner',
  roleKey: RoleKey.owner,
  permissions: <Never>{},
);

void main() {
  group('presets (specs/017 US7)', () {
    test('only the hidden Synapse team member uses presets', () {
      expect(PresetRules.canUse(_team), isTrue);
      expect(PresetRules.canUse(_owner), isFalse);
      expect(PresetRules.canUse(null), isFalse);
    });

    test('library keys', () {
      expect(PresetRules.validKey('race_72h'), isTrue);
      expect(PresetRules.validKey('72h'), isFalse);
      expect(PresetRules.validKey('Race'), isFalse);
      expect(PresetRules.keyFrom('crown_after_root_canal'), 'crown_after_root_canal');
      expect(PresetRules.validKey(PresetRules.keyFrom('9x')), isTrue);
    });

    test('a clinic member is refused every preset action; nothing reaches the server', () async {
      final _Repo repo = _Repo();
      CurrentMember? who() => _owner;
      expect(
        (await ListFlowPresetsUsecase(repo: repo, member: who)(params: const NoParams())).isLeft(),
        isTrue,
      );
      expect((await ApplyFlowPresetUsecase(repo: repo, member: who)(params: 'p')).isLeft(), isTrue);
      expect(
        (await SaveFlowAsPresetUsecase(repo: repo, member: who)(
          params: const SavePresetParams(flowId: 'f', key: 'race'),
        )).isLeft(),
        isTrue,
      );
      expect(repo.calls, 0);
    });

    test('save as preset checks the key before the server', () async {
      final _Repo repo = _Repo();
      CurrentMember? who() => _team;
      final SaveFlowAsPresetUsecase save = SaveFlowAsPresetUsecase(repo: repo, member: who);
      final Either<Failure, int> bad = await save(
        params: const SavePresetParams(flowId: 'f', key: 'Bad key'),
      );
      expect(bad.fold((Failure f) => f, (_) => null), isA<ValidationFailure>());
      expect(repo.calls, 0);
      expect(
        await save(
          params: const SavePresetParams(flowId: 'f', key: 'race_copy'),
        ),
        const Right<Failure, int>(2),
      );
    });

    test('the library, the preview and the result read the server answers', () {
      final Preset p = Preset.fromJson(const <String, dynamic>{
        'id': 'p1',
        'key': 'race_72h',
        'name_en': '72-hour race',
        'name_ar': 'سباق الـ ٧٢ ساعة',
        'wording_status': 'draft',
        'flows': 1,
        'rules': 1,
        'templates': 5,
        'tags': 3,
      });
      expect(p.nameIn('ar'), 'سباق الـ ٧٢ ساعة');
      expect(p.draftWording, isTrue);
      expect(p.templates, 5);

      final PresetPreview v = PresetPreview.fromJson(const <String, dynamic>{
        'content': <String, dynamic>{
          'flows': <dynamic>[
            <String, dynamic>{'key': 'race_72h', 'name_en': '72-hour race'},
          ],
          'tags': <dynamic>[
            <String, dynamic>{'key': 'from_ad', 'name_en': 'From ad'},
            <String, dynamic>{'key': 'asked_price'},
          ],
        },
        'tags_existing': <dynamic>['from_ad'],
        'items_missing': <dynamic>['Scaling'],
      });
      expect(v.flows, <String>['72-hour race']);
      expect(v.reusedTags, <String>['From ad']);
      expect(v.newTags, <String>['asked_price']);
      expect(v.itemsMissing, <String>['Scaling']);

      final PresetApplied a = PresetApplied.fromJson(const <String, dynamic>{
        'flows': <dynamic>[
          <String, dynamic>{'id': 'f1', 'key': 'race_72h'},
        ],
        'rules': <dynamic>[<String, dynamic>{}],
        'templates': <dynamic>[<String, dynamic>{}, <String, dynamic>{}],
        'unmatched': <dynamic>[],
      });
      expect(a.flowIds, <String>['f1']);
      expect(a.templates, 2);
      expect(a.unmatched, 0);
    });
  });
}
