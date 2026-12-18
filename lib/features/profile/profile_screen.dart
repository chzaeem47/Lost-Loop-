import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:semes_project/shared/widgets/custom_app_bar.dart';
import 'package:semes_project/shared/widgets/custom_loader.dart';
import 'package:semes_project/features/listings/my_listings/my_listings_screen.dart';
import 'package:semes_project/features/auth/signout_action.dart';
import 'profile_actions.dart';
import 'user_service.dart';

const _blue = Color(0xFF143DF4);
const _navy = Color(0xFF10143D);
const _bg = AppbarWidget.background;
const _red = Color(0xFFC92332);

enum _EditOption { name, avatar, cover }
enum _PhotoOption { gallery, camera, view, remove }

class Profile extends StatefulWidget {
  final VoidCallback? onOpenMyListings;
  const Profile({super.key, this.onOpenMyListings});

  @override
  State<Profile> createState() => _ProfileState();
}

class _ProfileState extends State<Profile> {
  final _service = UserService();
  final _actions = ProfileActions();
  Map<String, dynamic>? _profile;
  bool _loading = true;
  bool _busy = false;
  bool _coverBusy = false;
  bool _avatarBusy = false;

  String _value(String key) => _profile?[key]?.toString().trim() ?? '';

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final data = await _service.getCurrentUserProfile();
      if (!mounted) return;
      setState(() { _profile = data; _loading = false; });
    } catch (e) {
      debugPrint('PROFILE ERROR: $e');
      if (!mounted) return;
      setState(() => _loading = false);
      _notify('Unable to load profile. Please try again.', error: true);
    }
  }

  void _notify(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? _red : _navy,
    ));
  }

  Future<void> _editName() async {
    if (_busy) return;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => EditNameDialog(initialName: _value('name')),
    );
    if (!mounted || name == null || name.trim().isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await _service.updateUserName(name);
      if (!mounted) return;
      setState(() => _profile?['name'] = name.trim());
      _notify('Name updated successfully.');
    } catch (e) {
      debugPrint('NAME UPDATE ERROR: $e');
      _notify('Unable to update name.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editProfile() async {
    if (_busy) return;
    final choice = await showModalBottomSheet<_EditOption>(
      context: context,
      backgroundColor: _bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheet) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _sheetHeading('Edit Profile'),
            ListTile(leading: const Icon(Icons.edit_outlined, color: _blue),
                title: const Text('Edit name'),
                onTap: () => Navigator.pop(sheet, _EditOption.name)),
            ListTile(leading: const Icon(Icons.person_outline_rounded, color: _blue),
                title: const Text('Profile picture'),
                onTap: () => Navigator.pop(sheet, _EditOption.avatar)),
            ListTile(leading: const Icon(Icons.image_outlined, color: _blue),
                title: const Text('Cover photo'),
                onTap: () => Navigator.pop(sheet, _EditOption.cover)),
          ]),
        ),
      ),
    );
    if (!mounted || choice == null || _busy) return;
    switch (choice) {
      case _EditOption.name:
        await _editName();
        break;
      case _EditOption.avatar:
        await _photoOptions(cover: false);
        break;
      case _EditOption.cover:
        await _photoOptions(cover: true);
        break;
    }
  }

  Future<void> _photoOptions({required bool cover}) async {
    if (_busy) return;
    final key = cover ? 'coverPhotoURL' : 'photoURL';
    final url = _value(key);
    final label = cover ? 'Cover photo' : 'Profile picture';
    final choice = await showModalBottomSheet<_PhotoOption>(
      context: context,
      backgroundColor: _bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheet) => SafeArea(top: false, child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _sheetHeading(label),
          ListTile(leading: const Icon(Icons.photo_library_outlined, color: _blue),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(sheet, _PhotoOption.gallery)),
          ListTile(leading: const Icon(Icons.camera_alt_outlined, color: _blue),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(sheet, _PhotoOption.camera)),
          if (url.isNotEmpty) ...[
            ListTile(leading: const Icon(Icons.visibility_outlined, color: _blue),
                title: Text('View ${label.toLowerCase()}'),
                onTap: () => Navigator.pop(sheet, _PhotoOption.view)),
            ListTile(leading: const Icon(Icons.delete_outline, color: _red),
                title: Text('Remove ${label.toLowerCase()}', style: const TextStyle(color: _red)),
                onTap: () => Navigator.pop(sheet, _PhotoOption.remove)),
          ],
        ]),
      )),
    );
    if (!mounted || choice == null || _busy) return;
    switch (choice) {
      case _PhotoOption.gallery:
        await _uploadPhoto(ImageSource.gallery, cover: cover);
        break;
      case _PhotoOption.camera:
        await _uploadPhoto(ImageSource.camera, cover: cover);
        break;
      case _PhotoOption.view:
        _viewPhoto(url, label);
        break;
      case _PhotoOption.remove:
        await _removePhoto(cover: cover);
        break;
    }
  }

  Widget _sheetHeading(String label) => Column(children: [
    Container(width: 38, height: 4,
        decoration: BoxDecoration(color: const Color(0xFF9EB5D8),
            borderRadius: BorderRadius.circular(4))),
    const SizedBox(height: 14),
    Text(label, style: GoogleFonts.ibmPlexSans(
        color: _navy, fontWeight: FontWeight.w700, fontSize: 21)),
    const SizedBox(height: 8),
  ]);

  Future<void> _uploadPhoto(ImageSource source, {required bool cover}) async {
    if (_busy) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) { _notify('Please sign in again.', error: true); return; }
    bool active() => mounted && FirebaseAuth.instance.currentUser?.uid == uid;
    setState(() { _busy = true; _coverBusy = cover; _avatarBusy = !cover; });
    try {
      final url = cover
          ? await _actions.pickAndUploadCover(source, isActive: active)
          : await _actions.pickAndUpload(source, isActive: active);
      if (!active() || url == null) return;
      setState(() => _profile?[cover ? 'coverPhotoURL' : 'photoURL'] = url);
      _notify(cover ? 'Cover photo updated.' : 'Profile picture updated.');
    } catch (e) {
      debugPrint('PHOTO UPLOAD ERROR: $e');
      _notify('Unable to update photo. Please try again.', error: true);
    } finally {
      if (mounted) setState(() { _busy = false; _coverBusy = false; _avatarBusy = false; });
    }
  }

  Future<void> _removePhoto({required bool cover}) async {
    if (_busy) return;
    final label = cover ? 'cover photo' : 'profile picture';
    final confirmed = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      title: Text('Remove $label?'),
      content: Text('Your default ${cover ? 'blue cover' : 'avatar'} will be restored.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Remove', style: TextStyle(color: _red))),
      ],
    ));
    if (!mounted || confirmed != true || _busy) return;
    setState(() { _busy = true; _coverBusy = cover; _avatarBusy = !cover; });
    try {
      if (cover) { await _service.removeCoverPhoto(); }
      else { await _service.removeProfilePicture(); }
      if (!mounted) return;
      setState(() {
        _profile?.remove(cover ? 'coverPhotoURL' : 'photoURL');
        _profile?.remove(cover ? 'coverPhotoPublicId' : 'photoPublicId');
      });
      _notify('${cover ? 'Cover photo' : 'Profile picture'} removed.');
    } catch (e) {
      debugPrint('REMOVE PHOTO ERROR: $e');
      _notify('Unable to remove photo.', error: true);
    } finally {
      if (mounted) setState(() { _busy = false; _coverBusy = false; _avatarBusy = false; });
    }
  }

  void _viewPhoto(String url, String label) {
    if (url.isEmpty) return;
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(label), backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: Center(child: InteractiveViewer(minScale: 1, maxScale: 5,
        child: Image.network(url, width: double.infinity, fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) => progress == null
              ? child : const CustomLoader(size: 80),
          errorBuilder: (_, error, stack) => const Text('Unable to load image',
              style: TextStyle(color: Colors.white)),
        ),
      )),
    )));
  }

  void _openMyListings() {
    if (widget.onOpenMyListings != null) { widget.onOpenMyListings!(); return; }
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const MyListings()));
  }

  Future<void> _logout() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      title: const Text('Log out?'),
      content: const Text('You can sign in again at any time.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Log Out', style: TextStyle(color: _red))),
      ],
    ));
    if (!mounted || confirmed != true || _busy) return;
    setState(() => _busy = true);
    try { await signOutUser(context); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: const AppbarWidget(),
      body: _loading
          ? const Center(child: CustomLoader(size: 100))
          : _profile == null
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Unable to load profile'),
        TextButton(onPressed: () { setState(() => _loading = true); _loadProfile(); },
            child: const Text('Try again')),
      ]))
          : SafeArea(top: false, bottom: false, child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _ProfileHero(
            name: _value('name').isEmpty ? 'Your profile' : _value('name'),
            email: _value('email').isEmpty ? (FirebaseAuth.instance.currentUser?.email ?? '') : _value('email'),
            avatarUrl: _value('photoURL'),
            coverUrl: _value('coverPhotoURL'),
            avatarBusy: _avatarBusy, coverBusy: _coverBusy,
            onEdit: _busy ? null : _editProfile,
            onCover: _busy ? null : () => _photoOptions(cover: true),
            onAvatar: _busy ? null : () => _photoOptions(cover: false),
          ),
          const SizedBox(height: 16),
          _sectionTitle('Account'),
          _menuGroup([_menuRow(Icons.layers_outlined, 'My Listings', _busy ? null : _openMyListings)]),
          const SizedBox(height: 12),
          _sectionTitle('Activity'),
          _menuGroup([
            _menuRow(Icons.bookmark_border_rounded, 'Saved Items', _busy ? null : () => _notify('Saved Items is not implemented yet.')),
            _menuRow(Icons.notifications_none_rounded, 'Notifications', _busy ? null : () => _notify('Notifications is not implemented yet.')),
          ]),
          const SizedBox(height: 12),
          _sectionTitle('Support'),
          _menuGroup([
            _menuRow(Icons.help_outline_rounded, 'Help Center', _busy ? null : () => _notify('Help Center is not implemented yet.')),
            _menuRow(Icons.logout_rounded, 'Log Out', _busy ? null : _logout, destructive: true),
          ]),
        ]),
      )),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(13, 0, 0, 7),
    child: Text(title, style: GoogleFonts.ibmPlexSans(
        color: _navy, fontSize: 18, fontWeight: FontWeight.w700,
        fontStyle: FontStyle.italic)),
  );

  Widget _menuGroup(List<Widget> rows) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 5),
    child: Container(
      decoration: _jellyDecoration(22),
      child: Material(color: Colors.transparent,
        borderRadius: BorderRadius.circular(22), clipBehavior: Clip.antiAlias,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: Color(0xBFFFFFFF)),
            rows[i],
          ],
        ]),
      ),
    ),
  );

  Widget _menuRow(IconData icon, String label, VoidCallback? onTap, {bool destructive = false}) => InkWell(
    onTap: onTap,
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
      child: Row(children: [
        Container(width: 42, height: 36, decoration: _blueDecoration(13),
            child: Icon(icon, color: Colors.white, size: 23)),
        const SizedBox(width: 14),
        Expanded(child: Text(label, style: GoogleFonts.ibmPlexSans(
            color: destructive ? _red : _navy, fontSize: 16, fontWeight: FontWeight.w600))),
        const Icon(Icons.chevron_right_rounded, size: 24, color: _navy),
      ]),
    ),
  );
}

BoxDecoration _jellyDecoration(double radius) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xFFF1F7FF), _bg, Color(0xFFD2E3FA)], stops: [0, .48, 1]),
  border: Border.all(color: const Color(0xEFFFFFFF), width: 1.2),
  boxShadow: const [
    BoxShadow(color: Color(0x5582A9E8), blurRadius: 11, offset: Offset(0, 5)),
    BoxShadow(color: Color(0x99FFFFFF), blurRadius: 5, offset: Offset(-2, -2)),
  ],
);

BoxDecoration _blueDecoration(double radius) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xFF64B9FF), Color(0xFF257DFB), Color(0xFF1452F4), _blue],
      stops: [0, .36, .78, 1]),
  border: Border.all(color: const Color(0xAA83C4FF)),
  boxShadow: const [BoxShadow(color: Color(0x554A9EFF), blurRadius: 6, offset: Offset(0, 3))],
);

class _ProfileHero extends StatelessWidget {
  final String name, email, avatarUrl, coverUrl;
  final bool avatarBusy, coverBusy;
  final VoidCallback? onEdit, onCover, onAvatar;
  const _ProfileHero({required this.name, required this.email,
    required this.avatarUrl, required this.coverUrl, required this.avatarBusy,
    required this.coverBusy, this.onEdit, this.onCover, this.onAvatar});

  @override
  Widget build(BuildContext context) {
    const radius = 26.0;
    const avatarSize = 112.0;
    const avatarTop = 31.0;
    return Container(
      decoration: _jellyDecoration(radius),
      foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: const Color(0xEFFFFFFF), width: 1.2)),
      child: ClipRRect(borderRadius: BorderRadius.circular(radius), child: Stack(children: [
        Positioned(top: 0, left: 0, right: 0, height: 148, child: Stack(fit: StackFit.expand, children: [
          const CustomPaint(painter: _DefaultCoverPainter()),
          if (coverUrl.isNotEmpty) Image.network(coverUrl, fit: BoxFit.cover,
              errorBuilder: (_, error, stack) => const SizedBox.shrink()),
          if (coverBusy) const ColoredBox(color: Color(0x55000000),
              child: Align(alignment: Alignment.topCenter,
                  child: Padding(padding: EdgeInsets.only(top: 8), child: CustomLoader(size: 36)))),
        ])),
        // The lower icy-blue panel curves upward behind the avatar.
        const Positioned(top: 94, left: 0, right: 0, bottom: 0,
            child: CustomPaint(painter: _ProfilePanelPainter())),
        // This content controls the total card height; no fixed overall height.
        Padding(padding: const EdgeInsets.fromLTRB(12, 154, 12, 14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Center(child: Text(name, textAlign: TextAlign.center,
                style: GoogleFonts.ibmPlexSans(color: _navy, fontSize: 22,
                    fontWeight: FontWeight.w700, height: 1.15))),
            if (email.isNotEmpty) ...[
              const SizedBox(height: 5),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.mail_outline_rounded, color: Color(0xFF345EAB), size: 17),
                const SizedBox(width: 7),
                Flexible(child: Text(email, textAlign: TextAlign.center,
                    style: GoogleFonts.ibmPlexSans(color: const Color(0xFF345EAB), fontSize: 13))),
              ]),
            ],
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 19),
                label: Text('Edit Profile', style: GoogleFonts.ibmPlexSans(fontWeight: FontWeight.w600, fontSize: 14)),
                style: OutlinedButton.styleFrom(foregroundColor: _blue,
                    side: const BorderSide(color: _blue, width: 1.2),
                    minimumSize: const Size(130, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 7),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: const StadiumBorder())),
          ]),
        ),
        Positioned(top: avatarTop, left: 0, right: 0, child: Center(
          child: Semantics(button: true, label: 'Change profile picture', child: GestureDetector(
            onTap: onAvatar,
            child: Container(width: avatarSize, height: avatarSize, padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFF7FBFF),
                  boxShadow: [BoxShadow(color: Color(0x7782A9E8), blurRadius: 11, offset: Offset(0, 5))]),
              child: ClipOval(child: Stack(fit: StackFit.expand, children: [
                const ColoredBox(color: Color(0xFFD7E6FC), child: Icon(Icons.person_rounded, size: 60, color: _blue)),
                if (avatarUrl.isNotEmpty) Image.network(avatarUrl, fit: BoxFit.cover,
                    errorBuilder: (_, error, stack) => const SizedBox.shrink()),
                if (avatarBusy) const ColoredBox(color: Color(0x55000000),
                    child: Center(child: CustomLoader(size: 48))),
              ])),
            ),
          )),
        )),
        Positioned(top: 9, right: 10, child: Tooltip(message: 'Change cover photo',
          child: Material(color: const Color(0x4D10143D), shape: const CircleBorder(),
            child: IconButton(onPressed: onCover, icon: const Icon(Icons.camera_alt_outlined,
                color: Colors.white, size: 18), constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                padding: EdgeInsets.zero),
          ),
        )),
      ])),
    );
  }
}

class _DefaultCoverPainter extends CustomPainter {
  const _DefaultCoverPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final bounds = Offset.zero & size;
    canvas.drawRect(bounds, Paint()..shader = const LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [Color(0xFF438FF8), Color(0xFF1768F9), Color(0xFF39B1F6)],
        stops: [0, .44, 1]).createShader(bounds));
    final upper = Path()..moveTo(w * .65, 0)..lineTo(w, 0)..lineTo(w, h * .56)
      ..cubicTo(w * .87, h * .48, w * .88, h * .13, w * .65, 0)..close();
    canvas.drawPath(upper, Paint()..shader = const LinearGradient(
        colors: [Color(0x12FFFFFF), Color(0x65FFFFFF)]).createShader(bounds));
    final lower = Path()..moveTo(0, h * .9)..cubicTo(w * .17, h * .35, w * .26, h * .48, w * .43, h * .76)
      ..lineTo(w * .48, h)..lineTo(0, h)..close();
    canvas.drawPath(lower, Paint()..color = const Color(0x30FFFFFF));
  }
  @override
  bool shouldRepaint(covariant _DefaultCoverPainter oldDelegate) => false;
}

class _ProfilePanelPainter extends CustomPainter {
  const _ProfilePanelPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final wave = Path()..moveTo(0, 38)..cubicTo(0, -9, w, -9, w, 38)
      ..lineTo(w, h)..lineTo(0, h)..close();
    canvas.drawPath(wave, Paint()..shader = const LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xFFEAF4FF), _bg, Color(0xFFD2E3FA)], stops: [0, .56, 1],
    ).createShader(Offset.zero & size));
    final top = Path()..moveTo(0, 38)..cubicTo(0, -9, w, -9, w, 38);
    canvas.drawPath(top, Paint()..color = const Color(0xEFFFFFFF)
      ..style = PaintingStyle.stroke..strokeWidth = 1.1);
  }
  @override
  bool shouldRepaint(covariant _ProfilePanelPainter oldDelegate) => false;
}

class EditNameDialog extends StatefulWidget {
  final String initialName;
  const EditNameDialog({super.key, required this.initialName});
  @override
  State<EditNameDialog> createState() => _EditNameDialogState();
}
class _EditNameDialogState extends State<EditNameDialog> {
  late final TextEditingController _controller;
  @override
  void initState() { super.initState(); _controller = TextEditingController(text: widget.initialName); }
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  void _save() { final name = _controller.text.trim(); if (name.isNotEmpty) Navigator.pop(context, name); }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit Name'),
    content: TextField(controller: _controller, textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done, onSubmitted: (_) => _save(),
        decoration: const InputDecoration(labelText: 'Enter your name', border: OutlineInputBorder())),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
