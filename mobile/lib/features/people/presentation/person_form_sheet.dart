import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/surfaces.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_text.dart';
import '../../../core/widgets/feedback.dart';
import '../data/people_api.dart';
import '../domain/person.dart';

/// Add or edit a person: profile fields only (name, type, optional email / phone),
/// exactly what the backend accepts. There is no balance field anywhere.
Future<Person?> showPersonForm(
  BuildContext context, {
  Person? existing,
  PersonType initialType = PersonType.member,
}) => showModalBottomSheet<Person>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => PersonFormSheet(existing: existing, initialType: initialType),
);

class PersonFormSheet extends ConsumerStatefulWidget {
  const PersonFormSheet({
    super.key,
    this.existing,
    this.initialType = PersonType.member,
  });
  final Person? existing;
  final PersonType initialType;

  @override
  ConsumerState<PersonFormSheet> createState() => _PersonFormSheetState();
}

class _PersonFormSheetState extends ConsumerState<PersonFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.fullName);
  late final _email = TextEditingController(text: widget.existing?.email);
  late final _phone = TextEditingController(text: widget.existing?.phone);
  late PersonType _type = widget.existing?.type ?? widget.initialType;
  Object? _error;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    final input = PersonInput(
      type: _type,
      fullName: _name.text,
      email: _email.text,
      phone: _phone.text,
    );
    final api = ref.read(peopleApiProvider);
    try {
      final saved = widget.existing == null
          ? await api.create(input)
          : await api.update(widget.existing!.id, input);
      if (!mounted) return;
      AppSnackbar.success(context, context.l10n.personSaved);
      Navigator.of(context).pop(saved);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: Space.md);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        key: const Key('person-form-sheet'),
        padding: const EdgeInsets.fromLTRB(
          Space.md,
          Space.md,
          Space.md,
          Space.lg,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: SheetTitle(
                  widget.existing == null ? l10n.personNew : l10n.personEdit,
                ),
              ),
              gap,
              AppTextField(
                key: const Key('person-name'),
                label: l10n.personName,
                controller: _name,
                autofillHints: const [AutofillHints.name],
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isEmpty) return l10n.personNameRequired;
                  return null;
                },
                inputFormatters: [LengthLimitingTextInputFormatter(120)],
              ),
              gap,
              Text(l10n.personType, style: context.text.labelLarge),
              const SizedBox(height: Space.xs),
              AppSegmented<PersonType>(
                key: const Key('person-type'),
                segments: [
                  AppSegment(PersonType.member, l10n.personTypeMember),
                  AppSegment(PersonType.other, l10n.personTypeOther),
                ],
                selected: _type,
                onChanged: (t) => setState(() => _type = t),
              ),
              gap,
              AppTextField(
                key: const Key('person-email'),
                label: l10n.personEmail,
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isNotEmpty && !_emailPattern.hasMatch(t)) {
                    return l10n.personEmailInvalid;
                  }
                  return null;
                },
              ),
              gap,
              AppTextField(
                key: const Key('person-phone'),
                label: l10n.personPhone,
                controller: _phone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.telephoneNumber],
                inputFormatters: [LengthLimitingTextInputFormatter(40)],
              ),
              if (_error != null) ...[
                gap,
                Text(
                  appExceptionMessage(l10n, _error!),
                  style: context.text.bodyMedium?.copyWith(
                    color: context.colors.error,
                  ),
                ),
              ],
              gap,
              AppButton(
                key: const Key('person-save'),
                label: l10n.personSave,
                expand: true,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
