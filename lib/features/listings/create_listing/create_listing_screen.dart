import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/location_service.dart';
import '../../../shared/widgets/custom_app_bar.dart';
import '../../../shared/widgets/custom_dropdown.dart';
import '../listing_model.dart';
import 'create_listing_actions.dart';
import 'listing_ai_service.dart';
import 'listing_draft.dart';

part 'listing_photo_panel.dart';

const _blue = AppbarWidget.brandBlue;
const _navy = AppbarWidget.brandDark;
const _background = AppbarWidget.background;
const _muted = Color(0xff526684);
const _green = Color(0xff047450);
const _red = Color(0xffc62c49);

TextStyle _type(
    double size, {
      FontWeight weight = FontWeight.w500,
      Color color = _navy,
    }) => GoogleFonts.ibmPlexSans(fontSize: size, fontWeight: weight, color: color);

typedef _Fields = ({String title, String? category, String description});

class CreateListing extends StatefulWidget {
  final ListingModel? existingListing;
  const CreateListing({super.key, this.existingListing});
  @override
  State<CreateListing> createState() => _CreateListingState();
}

class _CreateListingState extends State<CreateListing> {
  final _actions = CreateListingActions();
  final _assistant = ListingAiService();
  final _form = GlobalKey<FormState>();
  final _detailsKey = GlobalKey();
  final _draftKey = GlobalKey();
  final _whereKey = GlobalKey();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _place = TextEditingController();
  final _files = <File>[];
  final _urls = <String>[];
  final _publicIds = <String>[];
  final _account = FirebaseAuth.instance.currentUser?.uid;
  String _kind = 'lost';
  String? _category, _aiError, _gpsError;
  DateTime? _date;
  double? _lat, _lng;
  bool _picking = false,
      _generating = false,
      _locating = false,
      _publishing = false;
  bool _dirty = false,
      _showErrors = false,
      _confirming = false,
      _reviewing = false;
  int _request = 0;
  String _progress = 'Preparing listing…';
  ListingDraft? _draft;
  _Fields? _before;
  ListingModel? get _original => widget.existingListing;
  bool get _editing => _original != null;
  bool get _lost => _kind == 'lost';
  bool get _busy => _generating || _picking || _locating || _publishing;
  int get _count => _urls.length + _files.length;
  bool get _sameUser =>
      _account != null && FirebaseAuth.instance.currentUser?.uid == _account;
  _Fields get _fields =>
      (title: _title.text, category: _category, description: _description.text);

  bool get _hasCoordinates =>
      LocationService.validCoordinates(latitude: _lat, longitude: _lng);

  bool get _validCoordinates =>
      LocationService.validOptionalCoordinates(latitude: _lat, longitude: _lng);

  @override
  void initState() {
    super.initState();
    final l = _original;
    if (l == null) return;
    _title.text = l.title;
    _description.text = l.description;
    _place.text = l.location;
    _date = l.incidentDate;
    _kind = l.type;
    _category = listingCategories.contains(l.category) ? l.category : null;
    if (LocationService.validCoordinates(latitude: l.latitude, longitude: l.longitude)) {
      _lat = l.latitude;
      _lng = l.longitude;
    }
    _urls.addAll(l.imageUrls);
    _publicIds.addAll(l.imagePublicIds);
  }

  @override
  void dispose() {
    _request++;
    _assistant.cancel();
    _title.dispose();
    _description.dispose();
    _place.dispose();
    super.dispose();
  }

  void _notice(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(value)));
  }

  void _changed(String _) {
    if (!_dirty) setState(() => _dirty = true);
  }

  void _hideKeyboard() => FocusScope.of(context).unfocus();

  Future<bool> _confirm(
      String title,
      String text,
      String action, {
        bool discard = false,
      }) async {
    return await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: const Color(0xfff8fbff),
        title: Text(title, style: _type(20, weight: FontWeight.w700)),
        content: Text(text, style: _type(15, color: _muted)),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: _blue),
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            style: FilledButton.styleFrom(
              backgroundColor: discard ? _red : _blue,
            ),
            child: Text(action),
          ),
        ],
      ),
    ) ??
        false;
  }

  Future<void> _back() async {
    if (_publishing || _picking || _confirming) return;
    if (_dirty) {
      _confirming = true;
      final ok = await _confirm(
        'Discard changes?',
        'Your unsaved details and selected photos will be removed from this draft.',
        'Discard',
        discard: true,
      );
      _confirming = false;
      if (!ok || !mounted) return;
    }
    _request++;
    _assistant.cancel();
    Navigator.pop(context, false);
  }

  void _photosChanged() {
    _dirty = true;
    _draft = null;
    _before = null;
    _aiError = null;
  }

  void _remove(int index) {
    if (_busy) return;
    final check = _draft != null;
    setState(() {
      if (index < _urls.length) {
        _urls.removeAt(index);
        if (index < _publicIds.length) _publicIds.removeAt(index);
      } else {
        _files.removeAt(index - _urls.length);
      }
      _photosChanged();
    });
    if (check)
      _notice('Photo removed. Review the item details before posting.');
  }

  Future<void> _pick(bool camera) async {
    if (_busy || _count >= 2) return;
    _hideKeyboard();
    setState(() => _picking = true);
    try {
      final picked = <XFile>[];
      if (camera) {
        final file = await _actions.takePhoto();
        if (file != null) picked.add(file);
      } else {
        picked.addAll(await _actions.pickGallery());
      }
      final slots = 2 - _count;
      for (final source in picked.take(slots)) {
        if (!mounted) return;
        final file = await _actions.cropListingImage(source.path);
        if (!mounted) return;
        if (file != null) {
          setState(() {
            _files.add(file);
            _photosChanged();
          });
        }
      }
      if (picked.length > slots)
        _notice('Only the first $slots selected photo(s) fit this listing.');
    } catch (_) {
      _notice(
        camera
            ? 'Unable to take a photo. Check camera permission.'
            : 'Could not select or crop the photo. Try again.',
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _setFields(_Fields fields) {
    _title.text = fields.title;
    _category = fields.category;
    _description.text = fields.description;
    _dirty = true;
  }

  Future<void> _generate() async {
    if (_busy || _files.isEmpty || !_sameUser) {
      if (!_sameUser) _notice('Please sign in again.');
      return;
    }
    _hideKeyboard();
    final previous = _fields;
    if (previous.title.trim().isNotEmpty ||
        previous.category != null ||
        previous.description.trim().isNotEmpty) {
      final ok = await _confirm(
        'Replace item details?',
        'A successful draft replaces the item name, category and description. Your location, date and report type stay the same.',
        'Generate',
      );
      if (!mounted || !ok) return;
    }
    if (_busy || !_sameUser || _files.isEmpty) return;
    final request = ++_request;
    bool current() => mounted && request == _request && _sameUser;
    setState(() {
      _generating = true;
      _aiError = null;
    });
    try {
      final proposal = await _assistant.generate(
        List<File>.unmodifiable(_files),
        isCurrent: current,
      );
      if (!current()) return;
      if (_fields != previous) {
        setState(
              () => _aiError =
          'Your details changed. Generate again to replace them.',
        );
        return;
      }
      setState(() {
        _before = previous;
        _draft = proposal;
        _setFields((
        title: proposal.title,
        category: proposal.category,
        description: proposal.description,
        ));
      });
      _reveal(_draftKey, alignment: 0);
    } on DraftIssue catch (e) {
      if (current()) setState(() => _aiError = e.message);
    } catch (_) {
      if (current())
        setState(
              () => _aiError =
          'AI could not finish the draft. Try again or enter it manually.',
        );
    } finally {
      if (mounted && request == _request) setState(() => _generating = false);
    }
  }

  void _cancelAI() {
    _request++;
    _assistant.cancel();
    setState(() => _generating = false);
  }

  Future<void> _undo() async {
    final before = _before, draft = _draft;
    if (_busy || before == null || draft == null) return;
    if (_fields !=
        (
        title: draft.title,
        category: draft.category,
        description: draft.description,
        )) {
      final ok = await _confirm(
        'Restore previous details?',
        'This will also replace edits made since the last AI draft.',
        'Restore',
      );
      if (!ok || !mounted) return;
    }
    setState(() {
      _setFields(before);
      _draft = null;
      _before = null;
      _aiError = null;
    });
  }

  Future<void> _locate() async {
    if (_busy) return;
    _hideKeyboard();
    final confirmed = await _confirm(
      'Set current location?',
      'This will replace the place name and attach your current GPS coordinates, which are visible to signed-in users. Only use this if you are at the incident location now.',
      'Set location',
    );
    if (!mounted || !confirmed || _busy) return;

    setState(() {
      _locating = true;
      _gpsError = null;
    });
    try {
      final result = await _actions.resolveCurrentLocation();
      if (!mounted) return;
      setState(() {
        _place.text = result.place;
        _lat = result.position.latitude;
        _lng = result.position.longitude;
        _dirty = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _gpsError = e is PlatformException
            ? 'Could not set your current location. Enter the incident place manually.'
            : e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _pickDate() async {
    if (_busy) return;
    _hideKeyboard();
    final now = DateTime.now();
    final first = DateTime(2000);
    final selected = _date;
    final day = await showDatePicker(
      context: context,
      initialDate:
      selected == null || selected.isAfter(now) || selected.isBefore(first)
          ? now
          : selected,
      firstDate: first,
      lastDate: now,
      helpText: _lost ? 'When was it lost?' : 'When was it found?',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.fromSeed(
            seedColor: _blue,
            primary: _blue,
            surface: const Color(0xfff7fbff),
          ),
        ),
        child: child!,
      ),
    );
    if (mounted && day != null)
      setState(() {
        _date = day;
        _dirty = true;
      });
  }

  void _reveal(GlobalKey key, {double alignment = .05}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = key.currentContext;
      if (target != null)
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          alignment: alignment,
        );
    });
  }

  bool get _validDate => _date != null && !_date!.isAfter(DateTime.now());

  Future<void> _review() async {
    if (_busy || _reviewing) return;
    _hideKeyboard();
    setState(() => _showErrors = true);
    final valid = _form.currentState!.validate();
    if (!valid || !_validDate || !_validCoordinates) {
      final needsDetails =
          _title.text.trim().isEmpty ||
              _description.text.trim().isEmpty ||
              _title.text.length > 100 ||
              _description.text.length > 1000 ||
              _category == null;
      _reveal(needsDetails ? _detailsKey : _whereKey);
      return;
    }
    if (!_sameUser || (_editing && _original!.ownerId != _account)) {
      _notice('Sign in with the account that owns this listing.');
      return;
    }
    if (_count > 2 || _urls.length != _publicIds.length) {
      _notice(
        'The saved photos do not match. Check this listing before saving.',
      );
      return;
    }
    _reviewing = true;
    final approved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xfff5f9ff),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: _preview,
    );
    _reviewing = false;
    if (!mounted || approved != true) return;
    await _save();
  }

  Future<void> _save() async {
    if (_busy ||
        !_sameUser ||
        !_validCoordinates ||
        !_validDate ||
        !_form.currentState!.validate()) {
      _notice('Check your account, date and incident location.');
      return;
    }
    setState(() {
      _publishing = true;
      _progress = 'Preparing listing…';
    });
    void progress(String value) {
      if (mounted) setState(() => _progress = value);
    }

    try {
      await _actions.publish(
        ownerId: _account!,
        original: _original,
        title: _title.text.trim(),
        description: _description.text.trim(),
        location: _place.text.trim(),
        latitude: _lat,
        longitude: _lng,
        category: _category!,
        type: _kind,
        incidentDate: _date!,
        images: List<File>.of(_files),
        retainedUrls: List<String>.of(_urls),
        retainedIds: List<String>.of(_publicIds),
        isActive: () => mounted,
        onMessage: progress,
        onProgress: (done, total) =>
            progress('Uploading photo $done of $total…'),
      );
      if (!mounted) return;
      if (_editing) _notice('Listing updated.');
      // An incoming call can be above this page. Close only this listing route.
      final route = ModalRoute.of<bool>(context);
      if (route != null && !route.isCurrent) {
        Navigator.of(context).removeRoute(route, true);
      } else {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _publishing = false);
      _notice(
        e is FirebaseException && e.code == 'permission-denied'
            ? 'Publishing was denied. Check your account and listing details.'
            : 'Unable to save. Check the connection and photos, then retry. Your draft is still here.',
      );
    }
  }

  String _day(BuildContext context) =>
      MaterialLocalizations.of(context).formatShortDate(_date!);

  Widget _preview(BuildContext context) {
    final tone = _lost ? _red : _green;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .84,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _editing ? 'Review changes' : 'Review listing',
              style: _type(20, weight: FontWeight.w700),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(21, 17, 21, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_count > 0) ...[
                      SizedBox(
                        height: 164,
                        child: Row(
                          children: [
                            for (int i = 0; i < _count; i++) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(17),
                                  child: ColoredBox(
                                    color: const Color(0xffe1ecff),
                                    child: SizedBox.expand(
                                      child: i < _urls.length
                                          ? Image.network(
                                        _urls[i],
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) =>
                                        const Center(
                                          child: Icon(
                                            Icons
                                                .broken_image_outlined,
                                          ),
                                        ),
                                      )
                                          : Image.file(
                                        _files[i - _urls.length],
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) =>
                                        const Center(
                                          child: Icon(
                                            Icons
                                                .broken_image_outlined,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 15),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 5,
                      children: [
                        for (final tag in [
                          _lost ? 'Lost' : 'Found',
                          _category!,
                        ])
                          Container(
                            decoration: BoxDecoration(
                              color: (tag == _category ? _blue : tone)
                                  .withValues(alpha: .09),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5,
                            ),
                            child: Text(
                              tag,
                              style: _type(
                                13,
                                color: tag == _category ? _blue : tone,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _title.text.trim(),
                      style: _type(22, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 5),
                    Text(_description.text.trim(), style: _type(15)),
                    const SizedBox(height: 16),
                    _summaryLine(Icons.place_outlined, _place.text.trim()),
                    const SizedBox(height: 4),
                    Text(
                      _hasCoordinates
                          ? 'Incident GPS attached — visible to signed-in users.'
                          : 'Place name only — no GPS coordinates shared.',
                      style: _type(12, color: _muted),
                    ),
                    const SizedBox(height: 7),
                    _summaryLine(Icons.calendar_month_outlined, _day(context)),
                    const SizedBox(height: 14),
                    Text(
                      'Check your photos and details for mistakes or private information before sharing.',
                      style: _type(13, color: _muted),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(19, 6, 19, 14),
              child: Row(
                children: [
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: _blue),
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(
                      'Edit',
                      style: _type(15, color: _blue, weight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _Primary(
                      label: _editing ? 'Save changes' : 'Publish listing',
                      icon: Icons.check_rounded,
                      onTap: () => Navigator.pop(context, true),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryLine(IconData icon, String label) => Row(
    children: [
      Icon(icon, color: _blue, size: 20),
      const SizedBox(width: 8),
      Expanded(child: Text(label, style: _type(14))),
    ],
  );

  Future<void> _help() async {
    _hideKeyboard();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xfff8fbff),
        title: Text(
          'Creating a listing',
          style: _type(20, weight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final text in [
                'Choose Lost or Found. Photos are optional. Use two angles of the same item for a clearer draft.',
                'When you tap Generate details, LostLoop sends copies of new photos to Groq for analysis. Crop out faces, contact details, IDs and codes first. Review the draft for mistakes.',
                'Enter where and when the item was lost or found. You can report from home or anywhere. GPS is optional.',
                'Review your listing, then confirm to publish. Nothing is posted automatically.',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 11),
                  child: Text(text, style: _type(14)),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: _blue),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Widget _kindChoice(String value) {
    final selected = _kind == value, lost = value == 'lost';
    final tone = lost ? _red : _green;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? Colors.white : Colors.transparent,
            ),
            boxShadow: selected
                ? const [
              BoxShadow(
                color: Color(0x22093cb9),
                blurRadius: 7,
                offset: Offset(0, 3),
              ),
            ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: _busy
                  ? null
                  : () {
                if (!selected)
                  setState(() {
                    _kind = value;
                    _dirty = true;
                  });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 10,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        lost ? Icons.search_rounded : Icons.task_alt_rounded,
                        color: selected ? tone : _muted,
                        size: 21,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        lost ? 'Lost item' : 'Found item',
                        style: _type(
                          15,
                          color: selected ? tone : _muted,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String label) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(label, style: _type(14, weight: FontWeight.w600)),
  );

  Widget _input(
      TextEditingController controller,
      String hint,
      int max, {
        int lines = 1,
      }) {
    OutlineInputBorder edge(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: BorderSide(color: c, width: w),
    );
    return TextFormField(
      controller: controller,
      maxLength: max,
      minLines: lines,
      maxLines: lines == 1 ? 1 : 6,
      cursorColor: _blue,
      style: _type(15),
      textCapitalization: TextCapitalization.sentences,
      textInputAction: lines == 1
          ? TextInputAction.done
          : TextInputAction.newline,
      readOnly: controller == _place && _locating,
      onChanged: (value) {
        if (controller == _place) {
          setState(() {
            _dirty = true;
            _lat = null;
            _lng = null;
            _gpsError = null;
          });
        } else {
          _changed(value);
        }
      },
      validator: (raw) {
        final text = raw?.trim() ?? '';
        if (text.isEmpty)
          return controller == _title
              ? 'Enter an item name.'
              : controller == _place
              ? 'Enter the incident location.'
              : 'Describe the item.';
        if (text.length > max) return 'Use at most $max characters.';
        return null;
      },
      decoration: InputDecoration(
        counterText: '',
        hintText: hint,
        hintMaxLines: lines,
        hintStyle: _type(
          14,
          color: const Color(0xff697e9d),
          weight: FontWeight.w400,
        ),
        filled: true,
        fillColor: const Color(0xfff5f9ff),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: edge(const Color(0xffd5e4fb), 1),
        enabledBorder: edge(const Color(0xffd5e4fb), 1),
        focusedBorder: edge(_blue, 1.5),
        errorBorder: edge(_red, 1),
        focusedErrorBorder: edge(_red, 1.5),
        errorMaxLines: 2,
      ),
    );
  }

  Widget _sectionTitle(String title, IconData icon) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      children: [
        Icon(icon, size: 21, color: _blue),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title, style: _type(17, weight: FontWeight.w700)),
        ),
      ],
    ),
  );

  Widget _details() => _Panel(
    key: _detailsKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Item details', Icons.inventory_2_outlined),
        _label('Item name'),
        _input(_title, 'e.g. Navy blue backpack', 100),
        const SizedBox(height: 13),
        _label('Category'),
        CustomDropdown<String>(
          value: _category,
          items: listingCategories,
          width: null,
          height: 48,
          radius: 15,
          hint: 'Choose a category',
          icon: Icons.grid_view_rounded,
          onChanged: (v) => setState(() {
            _category = v;
            _dirty = true;
          }),
          validator: (v) => v == null ? 'Choose a category.' : null,
        ),
        const SizedBox(height: 13),
        _label('Description'),
        _input(
          _description,
          'Include the color, shape and any distinctive marks.',
          1000,
          lines: 3,
        ),
      ],
    ),
  );

  Widget _where() => _Panel(
    key: _whereKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Where and when', Icons.location_on_outlined),
        _label(_lost ? 'Lost location' : 'Found location'),
        _input(_place, 'e.g. COMSATS Sahiwal Library', 150),
        const SizedBox(height: 9),
        Material(
          borderRadius: BorderRadius.circular(16),
          color: const Color(0xffe3eeff),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _busy ? null : _locate,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                children: [
                  if (_locating)
                    const SizedBox.square(
                      dimension: 21,
                      child: CircularProgressIndicator(
                        color: _blue,
                        strokeWidth: 2,
                      ),
                    )
                  else
                    Icon(
                      Icons.my_location_rounded,
                      color: _blue,
                      size: 22,
                    ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      _locating
                          ? 'Setting location…'
                          : 'Set current location',
                      style: _type(
                        14,
                        color: _blue,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (!_locating)
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: _blue,
                      size: 19,
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          _gpsError ??
              (_hasCoordinates
                  ? 'GPS attached. You can remove it or edit the place name to report from elsewhere.'
                  : 'Optional. If reporting from elsewhere, type the incident location instead.'),
          style: _type(
            12,
            color: _gpsError != null
                ? _red
                : _muted,
          ),
        ),
        if (_hasCoordinates)
          TextButton.icon(
            onPressed: _busy ? null : () => setState(() {
              _lat = null;
              _lng = null;
              _gpsError = null;
              _dirty = true;
            }),
            icon: const Icon(Icons.link_off_rounded),
            label: const Text('Remove GPS'),
          ),
        const SizedBox(height: 14),
        _label(_lost ? 'Date lost' : 'Date found'),
        Material(
          color: const Color(0xfff5f9ff),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(
              color: _showErrors && !_validDate
                  ? _red
                  : const Color(0xffd5e4fb),
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: _pickDate,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    color: _blue,
                    size: 19,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      _date == null ? 'Select date' : _day(context),
                      style: _type(14, color: _date == null ? _muted : _navy),
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: _blue,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_showErrors && !_validDate)
          Text(
            'Choose today or an earlier date.',
            style: _type(12, color: _red),
          ),
      ],
    ),
  );

  Widget _circle(IconData icon, String label, VoidCallback action) => Material(
    elevation: 2,
    shadowColor: const Color(0x40143df4),
    color: const Color(0xfff8fbff),
    shape: const CircleBorder(
      side: BorderSide(color: Colors.white, width: 1.2),
    ),
    child: SizedBox.square(
      dimension: 42,
      child: IconButton(
        tooltip: label,
        padding: EdgeInsets.zero,
        onPressed: _publishing ? null : action,
        icon: Icon(icon, color: _navy, size: 21),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopScope<bool>(
      canPop: !_dirty && !_busy,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          toolbarHeight: 67,
          centerTitle: true,
          backgroundColor: _background,
          foregroundColor: _navy,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          systemOverlayStyle: SystemUiOverlayStyle.dark,
          leadingWidth: 72,
          leading: Center(
            child: _circle(Icons.arrow_back_ios_new_rounded, 'Back', _back),
          ),
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _editing ? 'Edit listing' : 'Create listing',
              style: _type(21, weight: FontWeight.w700),
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 15),
              child: _circle(Icons.help_outline_rounded, 'Listing help', _help),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Stack(
            children: [
              Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 590),
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 5, 16, 22),
                    child: Form(
                      key: _form,
                      autovalidateMode: _showErrors
                          ? AutovalidateMode.onUserInteraction
                          : AutovalidateMode.disabled,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xffd7e6fc),
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(
                                color: const Color(0xfff7fbff),
                                width: 1.1,
                              ),
                            ),
                            child: Row(
                              children: [
                                _kindChoice('lost'),
                                _kindChoice('found'),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          _PhotoPanel(
                            draftKey: _draftKey,
                            files: _files,
                            urls: _urls,
                            camera: () => _pick(true),
                            gallery: () => _pick(false),
                            remove: _remove,
                            generate: _generate,
                            cancel: _cancelAI,
                            undo: _undo,
                            busy: _busy,
                            generating: _generating,
                            error: _aiError,
                            draft: _draft,
                          ),
                          if (_picking)
                            const Padding(
                              padding: EdgeInsets.only(top: 12),
                              child: LinearProgressIndicator(color: _blue),
                            ),
                          const SizedBox(height: 15),
                          AbsorbPointer(absorbing: _busy, child: _details()),
                          const SizedBox(height: 14),
                          AbsorbPointer(absorbing: _busy, child: _where()),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (_publishing)
                const Positioned.fill(
                  child: ModalBarrier(
                    color: Color(0x44385289),
                    dismissible: false,
                  ),
                ),
            ],
          ),
        ),
        bottomNavigationBar: keyboard
            ? null
            : DecoratedBox(
          decoration: const BoxDecoration(
            color: _background,
            border: Border(top: BorderSide(color: Colors.white)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 558),
                  child: _Primary(
                    label: _publishing
                        ? _progress
                        : _editing
                        ? 'Review changes'
                        : 'Review listing',
                    icon: Icons.arrow_forward_rounded,
                    loading: _publishing,
                    onTap: _busy ? null : _review,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xfffcfeff), Color(0xffeff6ff)],
      ),
      borderRadius: BorderRadius.circular(23),
      border: Border.all(color: Colors.white, width: 1.3),
      boxShadow: const [
        BoxShadow(
          color: Color(0x156694dc),
          blurRadius: 10,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: child,
  );
}

class _Primary extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool loading;
  const _Primary({
    required this.label,
    required this.icon,
    required this.onTap,
    this.loading = false,
  });
  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onTap == null && !loading ? 0.58 : 1,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff3585ff), _blue, Color(0xff1035cd)],
          stops: [0, .63, 1],
        ),
        borderRadius: BorderRadius.circular(19),
        boxShadow: const [
          BoxShadow(
            color: Color(0x30143df4),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(19),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 13),
            child: Center(
              heightFactor: 1,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon == Icons.auto_awesome_rounded) ...[
                      Icon(icon, size: 20, color: Colors.white),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      label,
                      style: _type(
                        16,
                        weight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    if (icon != Icons.auto_awesome_rounded) ...[
                      const SizedBox(width: 9),
                      if (loading)
                        const SizedBox.square(
                          dimension: 19,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      else
                        Icon(icon, size: 20, color: Colors.white),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

