import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../core/app_scope.dart';
import '../../core/router.dart';
import '../../core/ui.dart';
import '../../data/bidet_repository.dart';
import '../../data/models/bidet.dart';
import '../../domain/geo.dart';
import '../../widgets/common.dart';
import '../map/base_map.dart';
import 'location_picker.dart';

enum _HoursMode {
  unknown('Not sure'),
  daily('Set hours'),
  allDay('24 hours');

  const _HoursMode(this.label);
  final String label;
}

/// Adds a bidet, or edits one. Contributors use it to fix and resubmit;
/// moderators to correct a listing before or after publishing it.
class BidetFormScreen extends StatefulWidget {
  const BidetFormScreen({super.key, this.editingId});

  final String? editingId;

  @override
  State<BidetFormScreen> createState() => _BidetFormScreenState();
}

class _BidetFormScreenState extends State<BidetFormScreen> {
  final _form = GlobalKey<FormState>();
  final _place = TextEditingController();
  final _floor = TextEditingController();
  final _fee = TextEditingController();
  final _hoursNote = TextEditingController();
  final _scroll = ScrollController();

  Bidet? _original;
  bool _loadFailed = false;

  LatLng? _point;
  BidetType _type = BidetType.sprayHose;
  AccessType _access = AccessType.public;
  bool _paid = false;
  _HoursMode _hoursMode = _HoursMode.unknown;
  TimeOfDay _opens = const TimeOfDay(hour: 10, minute: 0);
  TimeOfDay _closes = const TimeOfDay(hour: 21, minute: 0);
  Set<Amenity> _amenities = {};
  ({Uint8List bytes, String name})? _photo;
  String? _imageUrl;

  List<NearbyBidet> _nearby = const [];
  bool _touched = false;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.editingId != null;

  @override
  void initState() {
    super.initState();
    if (_editing) _loadOriginal();
  }

  @override
  void dispose() {
    for (final c in [_place, _floor, _fee, _hoursNote]) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadOriginal() async {
    try {
      final b = await context.repo.fetchById(widget.editingId!);
      if (!mounted) return;
      setState(() {
        _original = b;
        _place.text = b.placeName;
        _floor.text = b.floor;
        _point = b.point;
        _type = b.type;
        _access = b.accessType;
        _paid = !b.isFree;
        _fee.text = b.isFree ? '' : b.feeNote ?? '';
        _hoursNote.text = b.hoursNote ?? '';
        _amenities = {...b.amenities};
        _imageUrl = b.imageUrl;
        if (b.hours.allDay) {
          _hoursMode = _HoursMode.allDay;
        } else if (b.hours.isKnown) {
          _hoursMode = _HoursMode.daily;
          _opens = _time(b.hours.opens!);
          _closes = _time(b.hours.closes!);
        }
      });
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  static TimeOfDay _time(int minutes) =>
      TimeOfDay(hour: minutes ~/ 60 % 24, minute: minutes % 60);
  static int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  void _edit(VoidCallback change) => setState(() {
        change();
        _touched = true;
        _error = null;
      });

  Future<void> _useMyLocation() async {
    final location = context.location;
    final here = await location.locate();
    if (!mounted) return;
    if (here == null) {
      setState(() => _error = location.error?.message);
    } else {
      _setPoint(here);
    }
  }

  Future<void> _pickOnMap() async {
    final point = await pickLocation(context, initial: _point);
    if (point != null && mounted) _setPoint(point);
  }

  void _setPoint(LatLng point) {
    _edit(() {
      _point = point;
      _nearby = const [];
    });
    _checkNearby(point);
  }

  /// Two people easily add the same mall restroom. Say so while the pin is
  /// being placed, not after the whole form has been filled in.
  Future<void> _checkNearby(LatLng point) async {
    try {
      final found =
          await context.repo.findNearby(point.latitude, point.longitude);
      if (!mounted || _point != point) return;
      setState(() => _nearby = [
            for (final n in found)
              if (n.id != widget.editingId) n,
          ]);
    } catch (_) {
      // Only a hint. Moderators catch what this misses.
    }
  }

  Future<void> _addPhoto(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (mounted) _edit(() => _photo = (bytes: bytes, name: file.name));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not open that photo. Try another one.');
      }
    }
  }

  String? _problem() {
    if (_point == null) return 'Show where it is on the map first.';
    if (!Geo.inCebu(_point!)) return 'That spot is outside Cebu.';
    if (_hoursMode == _HoursMode.daily && _opens == _closes) {
      return 'Opening and closing time are the same. Choose "24 hours" if it '
          'never closes.';
    }
    return null;
  }

  Future<void> _save() async {
    final valid = _form.currentState!.validate();
    final problem = _problem();
    if (!valid || problem != null) {
      setState(() => _error = problem ?? 'Check the highlighted fields.');
      return;
    }

    final repo = context.repo;
    final session = context.session;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      // The photo goes first so the row is written once, complete. A failed
      // upload should not cost someone the whole form, so carry on without it.
      var photoFailed = false;
      var imageUrl = _imageUrl;
      if (_photo case final photo?) {
        try {
          imageUrl = await repo.uploadPhoto(photo.bytes, photo.name);
        } on BidetFailure {
          rethrow; // Something the person can fix, such as the size.
        } catch (_) {
          photoFailed = true;
        }
      }

      final draft = Bidet(
        id: widget.editingId ?? '',
        placeName: _place.text.trim(),
        floor: _floor.text.trim(),
        type: _type,
        latitude: _point!.latitude,
        longitude: _point!.longitude,
        createdAt: _original?.createdAt ?? DateTime.now(),
        accessType: _access,
        feeNote: _paid ? _fee.text.trim() : null,
        hours: switch (_hoursMode) {
          _HoursMode.unknown => const OpeningHours.unknown(),
          _HoursMode.allDay => const OpeningHours.allDay(),
          _HoursMode.daily =>
            OpeningHours.daily(_minutes(_opens), _minutes(_closes)),
        },
        hoursNote: _hoursNote.text.trim(),
        amenities: _amenities,
        imageUrl: imageUrl,
      );

      final saved = _editing
          ? await repo.update(draft)
          : await repo.add(draft, userId: session.user?.id);
      if (!mounted) return;

      final message = saved.status == BidetStatus.approved
          ? 'Changes published.'
          : 'Sent for review. You can follow it under You.';
      toast(context,
          photoFailed ? '$message The photo did not upload.' : message);
      setState(() => _touched = false);
      // The pop guard reads the new value on the next frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.canPop() ? context.pop() : context.go(Routes.you);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e is BidetFailure
            ? e.message
            : 'Could not send this. Check your connection and try again. '
                'Nothing you typed is lost.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_touched,
        onPopInvokedWithResult: (popped, _) async {
          if (popped || _saving) return;
          final leave = await confirmDialog(
            context,
            title: 'Leave without sending?',
            message: 'What you filled in will be lost.',
            confirm: 'Leave',
            cancel: 'Keep editing',
            danger: true,
          );
          if (!leave || !context.mounted) return;
          setState(() => _touched = false);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted) return;
            context.canPop() ? context.pop() : context.go(Routes.explore);
          });
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(_editing ? 'Edit bidet' : 'Add a bidet'),
            leading: BackButton(
              onPressed: () => context.canPop()
                  ? Navigator.maybePop(context)
                  : context.go(Routes.explore),
            ),
          ),
          body: _loadFailed
              ? const EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'Could not load this listing',
                  message: 'Go back and try again.',
                )
              : _editing && _original == null
                  ? const Center(child: CircularProgressIndicator())
                  : _body(context),
        ),
      );

  Widget _body(BuildContext context) {
    const gap = SizedBox(height: Insets.md);
    const section = SizedBox(height: Insets.xxl);
    return Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      child: AbsorbPointer(
        absorbing: _saving,
        child: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(
              Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
          child: ContentColumn(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_original?.rejectionReason case final reason?) ...[
                  Notice(
                    tone: Tone.danger,
                    title: 'What the moderator said',
                    message: reason,
                  ),
                  section,
                ],
                const SectionTitle('Where is it?'),
                gap,
                ..._location(context),
                section,
                TextFormField(
                  controller: _place,
                  onChanged: (_) => _edit(() {}),
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Place name',
                    hintText: 'SM City Cebu',
                  ),
                  validator: (v) => (v ?? '').trim().length < 2
                      ? 'Enter the name of the building or business'
                      : v!.trim().length > 120
                          ? 'Keep it under 120 characters'
                          : null,
                ),
                const SizedBox(height: Insets.lg),
                TextFormField(
                  controller: _floor,
                  onChanged: (_) => _edit(() {}),
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'How to find it inside',
                    hintText: '3rd floor, beside the cinemas',
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? 'Say which floor, or what it is near'
                      : v!.trim().length > 200
                          ? 'Keep it under 200 characters'
                          : null,
                ),
                section,
                const SectionTitle('What kind?'),
                RadioGroup<BidetType>(
                  groupValue: _type,
                  onChanged: (t) => _edit(() => _type = t!),
                  child: Column(
                    children: [
                      for (final t in BidetType.values)
                        Padding(
                          padding: const EdgeInsets.only(top: Insets.sm),
                          child: RadioListTile<BidetType>(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: Insets.md, vertical: Insets.xs),
                          tileColor: context.palette.card,
                          selectedTileColor: context.colors.primaryContainer,
                          selected: _type == t,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(Radii.md),
                          ),
                          value: t,
                          title: Text(t.label),
                          subtitle: Text(t.hint),
                          secondary: Icon(iconForType(t),
                              color: context.palette.forType(t)),
                        )),
                    ],
                  ),
                ),
                section,
                const SectionTitle('Who can use it?'),
                gap,
                Wrap(
                  spacing: Insets.sm,
                  children: [
                    for (final a in AccessType.values)
                      ChoiceChip(
                        label: Text(a.label),
                        selected: _access == a,
                        onSelected: (_) => _edit(() => _access = a),
                      ),
                  ],
                ),
                const SizedBox(height: Insets.sm),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('There is a fee'),
                  value: _paid,
                  onChanged: (v) => _edit(() => _paid = v),
                ),
                if (_paid)
                  TextFormField(
                    controller: _fee,
                    onChanged: (_) => _edit(() {}),
                    decoration: const InputDecoration(
                      labelText: 'How much?',
                      hintText: '₱10',
                    ),
                    validator: (v) => _paid && (v ?? '').trim().isEmpty
                        ? 'Enter the fee, or switch it off'
                        : (v ?? '').trim().length > 100
                            ? 'Keep it under 100 characters'
                            : null,
                  ),
                section,
                const SectionTitle('When is it open?'),
                gap,
                ..._hours(context),
                section,
                const SectionTitle('What is there?'),
                gap,
                Wrap(
                  spacing: Insets.sm,
                  children: [
                    for (final a in Amenity.values)
                      FilterChip(
                        label: Text(a.label),
                        selected: _amenities.contains(a),
                        onSelected: (on) => _edit(
                          () => on ? _amenities.add(a) : _amenities.remove(a),
                        ),
                      ),
                  ],
                ),
                section,
                const SectionTitle('Photo (optional)'),
                const SizedBox(height: Insets.xs),
                Text(
                  'Only take one when nobody is around, and keep people out '
                  'of the frame.',
                  style: context.texts.bodySmall,
                ),
                gap,
                ..._photoField(context),
                section,
                if (_error != null) ...[
                  Notice(tone: Tone.danger, message: _error!),
                  const SizedBox(height: Insets.lg),
                ],
                MainAction(
                  child: BusyButton(
                    label: _original?.status == BidetStatus.approved
                        ? 'Publish changes'
                        : 'Send for review',
                    busy: _saving,
                    onPressed: _save,
                  ),
                ),
                if (_original?.status != BidetStatus.approved) ...[
                  gap,
                  Text(
                    'A moderator checks every bidet before it appears on the '
                    'map.',
                    textAlign: TextAlign.center,
                    style: context.texts.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _location(BuildContext context) => [
        if (_point != null) ...[
          SpotMap(
            point: _point!,
            height: 180,
            label: 'Chosen spot on the map. Opens the map to adjust it.',
            onTap: _pickOnMap,
          ),
          const SizedBox(height: Insets.md),
        ],
        Row(
          children: [
            Expanded(
              child: ListenableBuilder(
                listenable: context.location,
                builder: (context, _) => OutlinedButton.icon(
                  onPressed: context.location.isBusy ? null : _useMyLocation,
                  icon: const Icon(Icons.my_location),
                  label: Text(
                    context.location.isBusy ? 'Finding you' : 'I am here now',
                  ),
                ),
              ),
            ),
            const SizedBox(width: Insets.sm),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickOnMap,
                icon: const Icon(Icons.pin_drop_outlined),
                label: Text(_point == null ? 'Pick on map' : 'Adjust pin'),
              ),
            ),
          ],
        ),
        if (_nearby.isNotEmpty) ...[
          const SizedBox(height: Insets.md),
          Notice(
            tone: Tone.caution,
            icon: Icons.content_copy_outlined,
            title: 'Is it one of these?',
            message: [
              for (final n in _nearby)
                '${n.placeName}${n.floor.isEmpty ? '' : ', ${n.floor}'}'
                    ' (${Geo.formatDistance(n.distanceMeters)}'
                    '${n.isPending ? ', in review' : ''})',
            ].join('\n'),
          ),
        ],
      ];

  List<Widget> _hours(BuildContext context) => [
        Wrap(
          spacing: Insets.sm,
          children: [
            for (final m in _HoursMode.values)
              ChoiceChip(
                label: Text(m.label),
                selected: _hoursMode == m,
                onSelected: (_) => _edit(() => _hoursMode = m),
              ),
          ],
        ),
        if (_hoursMode == _HoursMode.daily) ...[
          const SizedBox(height: Insets.md),
          Row(
            children: [
              Expanded(
                child: _TimeButton('Opens', _opens,
                    (t) => _edit(() => _opens = t)),
              ),
              const SizedBox(width: Insets.sm),
              Expanded(
                child: _TimeButton('Closes', _closes,
                    (t) => _edit(() => _closes = t)),
              ),
            ],
          ),
        ],
        const SizedBox(height: Insets.lg),
        TextFormField(
          controller: _hoursNote,
          onChanged: (_) => _edit(() {}),
          decoration: const InputDecoration(
            labelText: 'Exceptions (optional)',
            hintText: 'Closed on Holy Week',
          ),
          validator: (v) => (v ?? '').trim().length > 200
              ? 'Keep it under 200 characters'
              : null,
        ),
      ];

  List<Widget> _photoField(BuildContext context) {
    final preview = _photo != null
        ? Image.memory(_photo!.bytes, fit: BoxFit.cover,
            semanticLabel: 'Photo you chose')
        : _imageUrl != null
            ? Image.network(
                _imageUrl!,
                fit: BoxFit.cover,
                semanticLabel: 'Current photo',
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              )
            : null;
    return [
      if (preview != null) ...[
        ClipRRect(
          borderRadius: BorderRadius.circular(Radii.lg),
          child: SizedBox(height: 200, child: preview),
        ),
        const SizedBox(height: Insets.sm),
      ],
      Wrap(
        spacing: Insets.sm,
        runSpacing: Insets.sm,
        children: [
          if (!kIsWeb)
            OutlinedButton.icon(
              onPressed: () => _addPhoto(ImageSource.camera),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Take photo'),
            ),
          OutlinedButton.icon(
            onPressed: () => _addPhoto(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(preview == null ? 'Choose photo' : 'Replace'),
          ),
          if (preview != null)
            TextButton(
              onPressed: () => _edit(() {
                _photo = null;
                _imageUrl = null;
              }),
              child: const Text('Remove'),
            ),
        ],
      ),
    ];
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton(this.label, this.value, this.onChanged);

  final String label;
  final TimeOfDay value;
  final ValueChanged<TimeOfDay> onChanged;

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: () async {
          final picked = await showTimePicker(
            context: context,
            initialTime: value,
            helpText: label,
          );
          if (picked != null) onChanged(picked);
        },
        child: Text('$label ${value.format(context)}'),
      );
}
