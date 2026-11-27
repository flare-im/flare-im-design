part of 'plugin_view.dart';

/// A resolved form input (UiInput).
@immutable
class FlarePluginInput {
  const FlarePluginInput({
    required this.id,
    required this.kind,
    required this.label,
    this.required = false,
    this.placeholder,
    this.maxLength,
    this.min,
    this.max,
    this.defaultValue,
    this.choices = const [],
    this.file,
    this.showWhen,
    this.money,
    this.side,
    this.precision,
    this.help,
  });
  static FlarePluginInput? fromJson(Map<String, Object?> json) {
    final kind = _enum(FlarePluginInputKind.values, json['kind']);
    if (kind == null) return null;
    return FlarePluginInput(
      id: _string(json['id']),
      kind: kind,
      label: _string(json['label']),
      required: _bool(json['required']),
      placeholder: _optString(json['placeholder']),
      maxLength: _optInt(json['maxLength']),
      min: json['min'] is num ? json['min'] as num : null,
      max: json['max'] is num ? json['max'] as num : null,
      defaultValue: json['default'],
      choices: [
        for (final c in _maps(json['choices']))
          (value: _string(c['value']), label: _string(c['label'])),
      ],
      file: json['file'] is Map
          ? FlarePluginFilePolicy.fromJson(
              (json['file'] as Map).cast<String, Object?>(),
            )
          : null,
      showWhen: json['showWhen'] is Map
          ? FlarePluginInputCondition.fromJson(
              (json['showWhen'] as Map).cast<String, Object?>(),
            )
          : null,
      money: json['money'] is Map
          ? FlarePluginMoneyRules.fromJson(
              (json['money'] as Map).cast<String, Object?>(),
            )
          : null,
      side: _enum(FlarePluginDocumentSide.values, json['side']),
      precision: _enum(FlarePluginLocationPrecision.values, json['precision']),
      help: _optString(json['help'])?.trim().isNotEmpty == true
          ? json['help'] as String
          : null,
    );
  }

  final String id;
  final FlarePluginInputKind kind;
  final String label;
  final bool required;
  final String? placeholder;
  final int? maxLength;

  /// number: the range; options, members: item counts.
  final num? min;
  final num? max;

  /// The initial value (`default` in the JSON).
  final Object? defaultValue;

  /// select only.
  final List<({String value, String label})> choices;

  /// file, image and document: what may be uploaded and how.
  final FlarePluginFilePolicy? file;
  final FlarePluginInputCondition? showWhen;

  /// money only.
  final FlarePluginMoneyRules? money;

  /// document only.
  final FlarePluginDocumentSide? side;

  /// location only: how precise a fix it takes.
  final FlarePluginLocationPrecision? precision;

  /// Help under the input (R6: caption, text.secondary), already translated.
  final String? help;
}

@immutable
class FlarePluginInputCondition {
  const FlarePluginInputCondition({required this.field, required this.anyOf});
  factory FlarePluginInputCondition.fromJson(Map<String, Object?> json) =>
      FlarePluginInputCondition(
        field: _string(json['field']),
        anyOf: (json['anyOf'] as List? ?? const [])
            .whereType<String>()
            .toList(),
      );
  final String field;
  final List<String> anyOf;
}

@immutable
class FlarePluginFileUploadPolicy {
  const FlarePluginFileUploadPolicy({
    required this.prepareOperation,
    required this.completeOperation,
    required this.purpose,
  });
  final String prepareOperation, completeOperation, purpose;
}

@immutable
class FlarePluginFilePolicy {
  const FlarePluginFilePolicy({
    required this.accept,
    required this.maxBytes,
    required this.upload,
  });
  factory FlarePluginFilePolicy.fromJson(Map<String, Object?> json) {
    final upload = json['upload'] is Map ? (json['upload'] as Map) : const {};
    return FlarePluginFilePolicy(
      accept: (json['accept'] as List? ?? const [])
          .whereType<String>()
          .toList(),
      maxBytes: _optInt(json['maxBytes']) ?? 0,
      upload: FlarePluginFileUploadPolicy(
        prepareOperation: _string(upload['prepareOperation']),
        completeOperation: _string(upload['completeOperation']),
        purpose: _string(upload['purpose']),
      ),
    );
  }
  final List<String> accept;
  final int maxBytes;
  final FlarePluginFileUploadPolicy upload;
}

/// Opaque protected material identity. No bytes, URL, or read grant is a form value.
@immutable
class FlarePluginFileValue {
  const FlarePluginFileValue({required this.fileId});
  final String fileId;
  Map<String, Object?> toJson() => {'fileId': fileId};
  static FlarePluginFileValue? fromValue(Object? value) {
    if (value is FlarePluginFileValue) value = value.toJson();
    if (value is! Map || value.length != 1 || value['fileId'] is! String)
      return null;
    final id = value['fileId'] as String;
    return RegExp(r'^[A-Za-z0-9_:-]{1,128}$').hasMatch(id) && id == id.trim()
        ? FlarePluginFileValue(fileId: id)
        : null;
  }
}

enum FlarePluginFilePhase { empty, selected, uploading, uploaded, failed }

enum FlarePluginFileActionKind {
  choose,
  retry,
  cancel,
  replace,
  remove,
  preview,
  invalidate,
}

/// Host-only transfer state. Both tickets must match the mounted form field.
@immutable
class FlarePluginFileState {
  const FlarePluginFileState({
    required this.scope,
    required this.generation,
    required this.phase,
    this.value,
    this.fileName,
    this.progress,
    this.error,
    this.preview = false,
    this.previewLoading = false,
    this.image,
  });
  final String scope;
  final int generation;
  final FlarePluginFilePhase phase;
  final FlarePluginFileValue? value;
  final String? fileName, error;
  final double? progress;
  final bool preview, previewLoading;

  /// The picture the viewer picked or captured, held in memory by the host
  /// so a document slot can show it (§6.3); never uploaded from here.
  final Uint8List? image;
}

@immutable
class FlarePluginFileAction {
  const FlarePluginFileAction({
    required this.action,
    required this.inputId,
    required this.input,
    required this.scope,
    required this.generation,
    required this.formValues,
  });
  final FlarePluginFileActionKind action;
  final String inputId, scope;
  final FlarePluginInput input;
  final int generation;
  final Map<String, Object?> formValues;
}

int _pluginFileScope = 0;
String flarePluginNewFileScope() =>
    'plugin-form-${DateTime.now().microsecondsSinceEpoch}-${++_pluginFileScope}';
bool flarePluginInputVisible(
  FlarePluginInput input,
  List<FlarePluginInput> inputs,
  Map<String, Object?> draft,
) {
  final condition = input.showWhen;
  if (condition == null) return true;
  final index = inputs.indexOf(input);
  final controller = inputs.indexWhere((item) => item.id == condition.field);
  return controller >= 0 &&
      controller < index &&
      inputs[controller].kind == FlarePluginInputKind.select &&
      inputs[controller].showWhen == null &&
      draft[condition.field] is String &&
      condition.anyOf.contains(draft[condition.field]);
}

List<FlarePluginInput> flarePluginVisibleInputs(
  List<FlarePluginInput> inputs,
  Map<String, Object?> draft,
) => inputs
    .where((input) => flarePluginInputVisible(input, inputs, draft))
    .toList();

/// One problem with a submitted value (UiFormError).
@immutable
class FlarePluginFormError {
  const FlarePluginFormError({required this.input, required this.issue});
  static FlarePluginFormError? fromJson(Map<String, Object?> json) {
    final issue = _enum(FlarePluginFormIssue.values, json['issue']);
    return issue == null
        ? null
        : FlarePluginFormError(input: _string(json['input']), issue: issue);
  }

  final String input;
  final FlarePluginFormIssue issue;

  @override
  bool operator ==(Object other) =>
      other is FlarePluginFormError &&
      other.input == input &&
      other.issue == issue;

  @override
  int get hashCode => Object.hash(input, issue);

  @override
  String toString() => 'FlarePluginFormError($input, ${issue.name})';
}

/// What the host's resolveUser answers for a user id.
@immutable
class FlarePluginUser {
  const FlarePluginUser({required this.name, this.avatarUrl});
  final String name;
  final String? avatarUrl;
}

/// A candidate for a members input.
@immutable
class FlarePluginMember {
  const FlarePluginMember({
    required this.userId,
    required this.name,
    this.avatarUrl,
  });
  final String userId;
  final String name;
  final String? avatarUrl;
}

/// What `onAction` carries.
@immutable
class FlarePluginActionPayload {
  const FlarePluginActionPayload({this.selection, this.formValues, this.row});

  /// Chosen option indices of a choices block, ascending.
  final List<int>? selection;

  /// Submitted form values by input id.
  final Map<String, Object?>? formValues;

  /// The row of a rows action.
  final FlarePluginRowInput? row;

  Map<String, Object?> toJson() => {
    if (row != null) 'row': {'key': row!.key, 'input': row!.input},
    if (selection != null) 'selection': selection,
    if (formValues != null) 'formValues': formValues,
  };

  @override
  bool operator ==(Object other) =>
      other is FlarePluginActionPayload &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  @override
  String toString() => 'FlarePluginActionPayload(${jsonEncode(toJson())})';
}

/// Name and avatar of a user id; may answer from a cache or later.
typedef FlarePluginResolveUser =
    FutureOr<FlarePluginUser?> Function(String userId);

/// An action of the card, with the viewer's selection or form values.
typedef FlarePluginActionCallback =
    void Function(String actionId, FlarePluginActionPayload payload);
