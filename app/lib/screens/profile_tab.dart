import 'dart:async';

import 'package:flutter/material.dart';

import '../data/services.dart';
import '../profile/tag_budget.dart';
import '../theme/tokens.dart';
import 'citizen_home.dart';
import 'tag_write_screen.dart';

/// Opens the existing Update-a-tag flow.
Future<void> openTagRewrite(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) => const TagWriteScreen()));

/// The Profile tab: edits emergencyProfiles/{uid}, with On tag / Cloud only switches and the 888-byte meter.
class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key, required this.services, this.onUpdateTags = openTagRewrite});
  final AppServices services;
  final Future<void> Function(BuildContext) onUpdateTags;

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  StreamSubscription<EmergencyProfile?>? _sub;
  EmergencyProfile? _stored;
  bool _loaded = false;
  Object? _error;

  /// Unsaved edits; null = showing the stored profile (and following live changes from the website).
  EmergencyProfile? _draft;

  /// Bumped to rebuild the text fields from the profile (new data from the website, a removed row, a save).
  int _formVersion = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _sub = widget.services.profile.watch().listen(
          (p) => setState(() {
            _stored = p;
            _loaded = true;
            if (_draft == null) _formVersion++;
          }),
          onError: (Object e) => setState(() => _error = e),
        );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  EmergencyProfile get _profile => _draft ?? _stored ?? EmergencyProfile.empty();

  void _edit(EmergencyProfile p, {bool rebuild = false}) => setState(() {
        _draft = p;
        if (rebuild) _formVersion++;
      });

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.services.profile.save(_profile);
      setState(() {
        _draft = null;
        _formVersion++;
        _saving = false;
      });
      if (!mounted) return;
      final update = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Update your tags now?'),
          content: const Text('Saved. Your tags still carry the old information until you rewrite them. Hold a tag to the phone to update it.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Later')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Update now')),
          ],
        ),
      );
      if (update == true && mounted) await widget.onUpdateTags(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Couldn't save: $e")));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) return _Message("Couldn't load your profile. Check your connection and try again.\n$_error");
    if (!_loaded) return const Center(child: CircularProgressIndicator());

    final p = _profile;
    final budget = tagBudget(p, widget.services.baseUrl);
    final problems = profileProblems(p, budget, today: isoDate(DateTime.now()));
    final v = _formVersion;

    Widget onTag(OnTagField f) => OnTagSwitch(key: ValueKey('onTag-${f.name}'), value: p.isOnTag(f), onChanged: (on) => _edit(p.withOnTag(f, on)));

    return Column(children: [
      _Meter(budget: budget),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 32), children: [
          Text(
            'Fields marked On tag can be read by anyone who scans your MediTag, even offline. Everything else is for verified doctors only.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (_stored == null) ...[
            const SizedBox(height: 8),
            Text('New profile: we picked sensible On tag choices for you.', style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 14),
          MtCard(
            title: 'About you',
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: TextFormField(
                    key: ValueKey('name-$v'),
                    initialValue: p.name,
                    decoration: const InputDecoration(labelText: 'Full name'),
                    textCapitalization: TextCapitalization.words,
                    onChanged: (s) => _edit(_profile.copyWith(name: s)),
                  ),
                ),
                const SizedBox(width: 10),
                const _Pill('Always on tag'),
              ]),
              const SizedBox(height: 16),
              _FieldRow(
                label: 'Date of birth',
                onTag: onTag(OnTagField.dob),
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.cake_outlined, size: 18),
                  label: Text(p.dob ?? 'Choose date'),
                  onPressed: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                        context: context, firstDate: DateTime(1900), lastDate: now, initialDate: DateTime.tryParse(p.dob ?? '') ?? DateTime(1990));
                    if (picked != null) _edit(_profile.copyWith(dob: () => isoDate(picked)));
                  },
                ),
              ),
              _FieldRow(
                label: 'Sex',
                onTag: onTag(OnTagField.sex),
                child: _Choices(options: sexes, value: p.sex, onChanged: (s) => _edit(_profile.copyWith(sex: () => s))),
              ),
              _FieldRow(
                label: 'Organ donor',
                onTag: onTag(OnTagField.organDonor),
                child: _Choices(
                  options: const {'yes': 'Yes', 'no': 'No'},
                  value: p.organDonor == null ? null : (p.organDonor! ? 'yes' : 'no'),
                  onChanged: (s) => _edit(_profile.copyWith(organDonor: () => s == null ? null : s == 'yes')),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          MtCard(
            title: 'Blood group',
            trailing: onTag(OnTagField.bloodGroup),
            child: _Choices(options: {for (final g in bloodGroups) g: g}, value: p.bloodGroup, onChanged: (g) => _edit(_profile.copyWith(bloodGroup: () => g))),
          ),
          const SizedBox(height: 14),
          _ListCard(
            title: 'Allergies',
            hint: 'Medicines, foods, latex… Add "None known" if you have none.',
            itemLabel: 'Allergy',
            onTag: onTag(OnTagField.allergies),
            items: p.allergies,
            version: v,
            onChanged: (l, {rebuild = false}) => _edit(_profile.copyWith(allergies: l), rebuild: rebuild),
          ),
          const SizedBox(height: 14),
          _ListCard(
            title: 'Medical conditions',
            hint: 'Off the tag by default. Turn it on for conditions a first responder must know, like diabetes or epilepsy.',
            itemLabel: 'Condition',
            onTag: onTag(OnTagField.conditions),
            items: p.conditions,
            version: v,
            onChanged: (l, {rebuild = false}) => _edit(_profile.copyWith(conditions: l), rebuild: rebuild),
          ),
          const SizedBox(height: 14),
          _ListCard(
            title: 'Current medicines',
            itemLabel: 'Medicine',
            onTag: onTag(OnTagField.medications),
            items: p.medications,
            version: v,
            onChanged: (l, {rebuild = false}) => _edit(_profile.copyWith(medications: l), rebuild: rebuild),
          ),
          const SizedBox(height: 14),
          _ContactsCard(
            contacts: p.emergencyContacts,
            onTag: onTag(OnTagField.emergencyContacts),
            version: v,
            onChanged: (l, {rebuild = false}) => _edit(_profile.copyWith(emergencyContacts: l), rebuild: rebuild),
          ),
          const SizedBox(height: 20),
          if (problems.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: MtColors.peachPastel, borderRadius: BorderRadius.circular(MtRadius.card)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Fix these to save', style: TextStyle(fontWeight: FontWeight.w700, color: MtColors.peachStrong)),
                const SizedBox(height: 6),
                for (final problem in problems) Text('• $problem', style: const TextStyle(color: MtColors.peachStrong)),
              ]),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: problems.isEmpty && !_saving && (_draft != null || _stored == null) ? _save : null,
            style: FilledButton.styleFrom(backgroundColor: MtColors.navy, minimumSize: const Size.fromHeight(52), shape: const StadiumBorder()),
            child: Text(_saving ? 'Saving…' : (_draft == null && _stored != null ? 'Saved' : 'Save profile'),
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          if (_draft != null)
            TextButton(
              onPressed: () => setState(() {
                _draft = null;
                _formVersion++;
              }),
              child: const Text('Discard changes'),
            ),
        ]),
      ),
    ]);
  }
}

class _Meter extends StatelessWidget {
  const _Meter({required this.budget});
  final TagBudget budget;

  @override
  Widget build(BuildContext context) {
    final color = budget.fits ? MtColors.mintStrong : MtColors.roseStrong;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.nfc, size: 18, color: MtColors.navy),
          const SizedBox(width: 8),
          Expanded(
            child: Text('${budget.bytesUsed} of ${budget.bytesTotal} bytes on the tag',
                key: const ValueKey('meter'), style: TextStyle(fontWeight: FontWeight.w700, color: color)),
          ),
          Text(budget.fits ? 'Fits' : 'Too big', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(MtRadius.pill),
          child: LinearProgressIndicator(
            value: (budget.bytesUsed / budget.bytesTotal).clamp(0, 1),
            minHeight: 8,
            color: color,
            backgroundColor: MtColors.line,
          ),
        ),
      ]),
    );
  }
}

/// "On tag" / "Cloud only" switch shown beside every field except the name.
class OnTagSwitch extends StatelessWidget {
  const OnTagSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text(value ? 'On tag' : 'Cloud only',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: value ? MtColors.skyStrong : MtColors.inkMuted)),
        Switch(value: value, onChanged: onChanged, activeTrackColor: MtColors.skyStrong),
      ]);
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: MtColors.skyPastel, borderRadius: BorderRadius.circular(MtRadius.pill)),
        child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MtColors.skyStrong)),
      );
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.label, required this.onTag, required this.child});
  final String label;
  final Widget onTag;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))), onTag]),
          child,
        ]),
      );
}

/// Single-choice chips; tapping the selected chip clears it.
class _Choices extends StatelessWidget {
  const _Choices({required this.options, required this.value, required this.onChanged});
  final Map<String, String> options;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final MapEntry(:key, value: label) in options.entries)
          ChoiceChip(
            label: Text(label),
            selected: value == key,
            onSelected: (sel) => onChanged(sel ? key : null),
            selectedColor: MtColors.periwinkleStrong,
            showCheckmark: false,
          ),
      ]);
}

typedef _ListChanged<T> = void Function(List<T> items, {bool rebuild});

class _ListCard extends StatelessWidget {
  const _ListCard({
    required this.title,
    this.hint,
    required this.itemLabel,
    required this.onTag,
    required this.items,
    required this.version,
    required this.onChanged,
  });
  final String title, itemLabel;
  final String? hint;
  final Widget onTag;
  final List<String> items;
  final int version;
  final _ListChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => MtCard(
        title: title,
        body: hint,
        trailing: onTag,
        child: Column(children: [
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TextFormField(
                key: ValueKey('$title-$i-$version'),
                initialValue: items[i],
                decoration: InputDecoration(
                  labelText: '$itemLabel ${i + 1}',
                  suffixIcon: IconButton(
                    tooltip: 'Remove ${itemLabel.toLowerCase()} ${i + 1}',
                    icon: const Icon(Icons.close),
                    onPressed: () => onChanged([...items]..removeAt(i), rebuild: true),
                  ),
                ),
                onChanged: (s) => onChanged([...items]..[i] = s),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => onChanged([...items, ''], rebuild: true),
              icon: const Icon(Icons.add),
              label: Text('Add ${itemLabel.toLowerCase()}'),
            ),
          ),
        ]),
      );
}

class _ContactsCard extends StatelessWidget {
  const _ContactsCard({required this.contacts, required this.onTag, required this.version, required this.onChanged});
  final List<EmergencyContact> contacts;
  final Widget onTag;
  final int version;
  final _ListChanged<EmergencyContact> onChanged;

  @override
  Widget build(BuildContext context) {
    void set(int i, EmergencyContact c) => onChanged([...contacts]..[i] = c);
    return MtCard(
      title: 'Emergency contacts',
      body: 'Up to 3. The first one gets the big Call button.',
      trailing: onTag,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < contacts.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(border: Border.all(color: MtColors.line), borderRadius: BorderRadius.circular(MtRadius.card)),
            child: Column(children: [
              Row(children: [
                Expanded(child: Text('Contact ${i + 1}', style: const TextStyle(fontWeight: FontWeight.w700))),
                IconButton(
                  tooltip: 'Remove contact ${i + 1}',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => onChanged([...contacts]..removeAt(i), rebuild: true),
                ),
              ]),
              TextFormField(
                key: ValueKey('contact-name-$i-$version'),
                initialValue: contacts[i].name,
                decoration: const InputDecoration(labelText: 'Name'),
                textCapitalization: TextCapitalization.words,
                onChanged: (s) => set(i, contacts[i].copyWith(name: s)),
              ),
              TextFormField(
                key: ValueKey('contact-relation-$i-$version'),
                initialValue: contacts[i].relation ?? '',
                decoration: const InputDecoration(labelText: 'Relation (e.g. Mother)'),
                textCapitalization: TextCapitalization.words,
                onChanged: (s) => set(i, contacts[i].copyWith(relation: s)),
              ),
              TextFormField(
                key: ValueKey('contact-phone-$i-$version'),
                initialValue: contacts[i].phone.replaceFirst(RegExp(r'^\+91'), ''),
                decoration: const InputDecoration(labelText: 'Mobile number', prefixText: '+91 '),
                keyboardType: TextInputType.phone,
                maxLength: 10,
                onChanged: (s) => set(i, contacts[i].copyWith(phone: '+91${s.replaceAll(RegExp(r'\D'), '')}')),
              ),
            ]),
          ),
        if (contacts.length < 3)
          OutlinedButton.icon(
            onPressed: () => onChanged([...contacts, const EmergencyContact(name: '', phone: '+91')], rebuild: true),
            icon: const Icon(Icons.phone),
            label: const Text('Add contact'),
          ),
      ]),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(text, textAlign: TextAlign.center)));
}
