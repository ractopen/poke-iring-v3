import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_assets.dart';
import '../../core/contracts/v3_collections.dart';
import '../../core/services/audio_haptic_service.dart';
import '../../core/theme/calico_theme_controller.dart';
import '../../core/widgets/calico_button.dart';
import '../../core/widgets/calico_card.dart';
import '../../core/widgets/cat_empty_state.dart';
import 'vault_crypto_service.dart';

class PrivateVaultScreen extends StatefulWidget {
  const PrivateVaultScreen({super.key, required this.uid, this.firestore});

  final String uid;
  final FirebaseFirestore? firestore;

  @override
  State<PrivateVaultScreen> createState() => _PrivateVaultScreenState();
}

class _PrivateVaultScreenState extends State<PrivateVaultScreen> {
  final _pinController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  bool _loading = true;
  bool _hasPin = false;
  bool _unlocked = false;
  bool _uploading = false;
  String? _pinError;

  FirebaseFirestore get _db => widget.firestore ?? FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    _checkPin();
  }

  Future<void> _checkPin() async {
    final exists = await VaultCryptoService.hasPin(widget.uid);
    if (!mounted) return;
    setState(() {
      _hasPin = exists;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _submitPin() async {
    final pin = _pinController.text.trim();
    if (!VaultCryptoService.isValidPinFormat(pin)) {
      AudioHapticService.instance.playError();
      setState(() => _pinError = 'Enter a 4-digit numeric PIN.');
      return;
    }

    if (!_hasPin) {
      await VaultCryptoService.setPin(uid: widget.uid, pin: pin);
      AudioHapticService.instance.playQuestWin();
      if (mounted) {
        setState(() {
          _hasPin = true;
          _unlocked = true;
          _pinError = null;
          _pinController.clear();
        });
      }
      return;
    }

    final ok = await VaultCryptoService.verifyPin(uid: widget.uid, pin: pin);
    if (!mounted) return;
    if (ok) {
      AudioHapticService.instance.playCoin();
      setState(() {
        _unlocked = true;
        _pinError = null;
        _pinController.clear();
      });
    } else {
      AudioHapticService.instance.playError();
      setState(() => _pinError = 'Incorrect PIN. Please try again.');
    }
  }

  Future<void> _resetPin() async {
    await VaultCryptoService.clearPin(widget.uid);
    if (!mounted) return;
    setState(() {
      _hasPin = false;
      _unlocked = false;
      _pinError = null;
      _pinController.clear();
    });
  }

  Future<void> _uploadPhoto() async {
    final file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() => _uploading = true);
    try {
      await VaultCryptoService.uploadVaultPhoto(
        uid: widget.uid,
        bytes: bytes,
        firestore: _db,
      );
      AudioHapticService.instance.playQuestWin();
    } catch (_) {
      AudioHapticService.instance.playError();
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Private RAW Vault'),
        actions: [
          if (_unlocked)
            IconButton(
              icon: const Icon(Icons.add_photo_alternate_outlined),
              onPressed: _uploading ? null : _uploadPhoto,
            ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : (!_unlocked
                  ? Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 400),
                          child: CalicoCard(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Center(
                                  child: SvgPicture.asset(
                                    AppAssets.iconVaultLock,
                                    width: 56,
                                    height: 56,
                                    placeholderBuilder: (_) => Icon(
                                      Icons.lock_outline_rounded,
                                      size: 48,
                                      color: palette.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _hasPin
                                      ? 'Enter 4-Digit Vault PIN'
                                      : 'Set Your 4-Digit Vault PIN',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Photos inside your Vault are readable only by your account.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextField(
                                  controller: _pinController,
                                  keyboardType: TextInputType.number,
                                  obscureText: true,
                                  maxLength: 4,
                                  textAlign: TextAlign.center,
                                  onSubmitted: (_) => _submitPin(),
                                  decoration: const InputDecoration(
                                    labelText: '4-Digit PIN',
                                    counterText: '',
                                  ),
                                ),
                                if (_pinError != null) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    _pinError!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: palette.danger,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 14),
                                CalicoButton(
                                  label: _hasPin
                                      ? 'Unlock Vault'
                                      : 'Create PIN',
                                  icon: Icons.lock_open_rounded,
                                  onPressed: _submitPin,
                                ),
                                if (_hasPin) ...[
                                  const SizedBox(height: 8),
                                  TextButton(
                                    onPressed: _resetPin,
                                    child: Text(
                                      'Reset Vault PIN',
                                      style: TextStyle(
                                        color: palette.textSecondary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: _db
                          .collection(V3Collections.users)
                          .doc(widget.uid)
                          .collection(V3Subcollections.vaultPhotos)
                          .orderBy('createdAt', descending: true)
                          .snapshots(),
                      builder: (context, snapshot) {
                        final docs = snapshot.data?.docs ?? const [];
                        if (docs.isEmpty) {
                          return CatEmptyState(
                            title: 'Private Vault Is Empty',
                            subtitle: 'Save original RAW cat photos here from the Scanner or tap Upload.',
                            actionLabel: 'Add RAW Photo',
                            onAction: _uploadPhoto,
                          );
                        }

                        return GridView.builder(
                          padding: const EdgeInsets.all(16),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 12,
                                crossAxisSpacing: 12,
                              ),
                          itemCount: docs.length,
                          itemBuilder: (context, index) {
                            final data = docs[index].data();
                            final url = (data['url'] as String?) ?? '';
                            return CalicoCard(
                              padding: EdgeInsets.zero,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  CalicoGeometry.cardRadius,
                                ),
                                child: CachedNetworkImage(
                                  imageUrl: url,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => const Center(
                                    child: Icon(Icons.pets_rounded),
                                  ),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    )),
      ),
    );
  }
}
