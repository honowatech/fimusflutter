import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../config/platform_capabilities.dart';
import '../models/product.dart';
import '../providers/product_provider.dart';
import '../providers/profile_provider.dart';
import '../utils/app_theme.dart';
import '../widgets/app_feedback.dart';
import '../widgets/app_list_row.dart';
import '../widgets/product_photo.dart';
import '../widgets/app_icons.dart';
import '../widgets/submit_on_enter.dart';
import '../utils/formatters.dart';
import '../widgets/app_tappable.dart';

class AddProductScreen extends StatefulWidget {
  final Product? productToEdit;

  const AddProductScreen({super.key, this.productToEdit});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _priceController;
  late TextEditingController _descriptionController;
  String? _photoPath;
  bool _isLoading = false;
  final ImagePicker _picker = ImagePicker();

  bool get isEditing => widget.productToEdit != null;

  bool get _canPickPhotos =>
      PlatformCapabilities.of(context).canPickLocalPhotos;

  /// Image affichable pour le chemin courant (fichier local présent ou URL),
  /// sinon `null`.
  ImageProvider? get _photoProvider => ProductPhoto.imageProvider(_photoPath);

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.productToEdit?.name ?? '');
    _priceController = TextEditingController(
      text: widget.productToEdit != null
          ? (widget.productToEdit!.price % 1 == 0
              ? widget.productToEdit!.price.toInt().toString()
              : widget.productToEdit!.price.toString())
          : '',
    );
    _descriptionController =
        TextEditingController(text: widget.productToEdit?.description ?? '');
    _photoPath = widget.productToEdit?.photoPath;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (image != null) {
        setState(() {
          _photoPath = image.path;
        });
      }
    } catch (e) {
      debugPrint('[AddProductScreen] Error picking image: $e');
    }
  }

  void _showImageSourceDialog() {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Text(
                l10n.productPhotoTitle,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            AppListRow(
              icon: AppIcons.camera,
              title: l10n.takePhoto,
              showChevron: false,
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
            AppListRow(
              icon: AppIcons.gallery,
              title: l10n.chooseFromGallery,
              showChevron: false,
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
            if (_photoPath != null)
              AppListRow(
                icon: AppIcons.delete,
                title: l10n.deletePhoto,
                destructive: true,
                showChevron: false,
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _photoPath = null;
                  });
                },
              ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context)!;

    final price = double.tryParse(_priceController.text.replaceAll(',', '.')) ?? 0.0;
    setState(() => _isLoading = true);

    try {
      final provider = Provider.of<ProductProvider>(context, listen: false);
      if (isEditing) {
        final updated = widget.productToEdit!.copyWith(
          name: _nameController.text.trim(),
          price: price,
          photoPath: _photoPath,
          description: _descriptionController.text.trim(),
        );
        await provider.updateProduct(updated);
      } else {
        await provider.addProduct(
          name: _nameController.text.trim(),
          price: price,
          photoPath: _photoPath,
          description: _descriptionController.text.trim(),
          currency: context.read<ProfileProvider>().profile.currency,
        );
      }

      if (mounted) {
        showAppToast(
          context,
          isEditing ? l10n.productUpdated : l10n.productSaved,
          kind: AppToastKind.success,
        );
        Navigator.pop(context);
      }
    } catch (e) {
      // Détail technique gardé dans les logs, message générique à l'écran.
      debugPrint('AddProductScreen._saveProduct a échoué : $e');
      if (mounted) {
        showAppToast(context, l10n.genericErrorRetry, kind: AppToastKind.error);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Entrée dans un champ valide le formulaire, comme son bouton principal.
  @override
  Widget build(BuildContext context) => SubmitOnEnter(
        onSubmit: _isLoading ? null : _saveProduct,
        child: _buildForm(context),
      );

  Widget _buildForm(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    // Un produit existant garde la devise dans laquelle il a été saisi.
    final profileCurrency = context.watch<ProfileProvider>().profile.currency;
    final currency = widget.productToEdit?.currency ?? profileCurrency;

    final scheme = theme.colorScheme;
    final labelStyle =
        theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600);

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? l10n.editProductTitle : l10n.newProductTitle),
      ),
      // Bouton principal collé en bas, remonté au-dessus du clavier.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg).copyWith(
            bottom: AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: ElevatedButton(
            onPressed: _isLoading ? null : _saveProduct,
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(isEditing ? l10n.updateAction : l10n.saveProductAction),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Photo picker card.
              // Sur web, pas de fichier local où conserver une photo (et la
              // colonne `photo_path` synchronisée est limitée à 255
              // caractères) : la tuile ne sert qu'à montrer une photo déjà
              // en ligne, et disparaît s'il n'y en a pas.
              if (_canPickPhotos || _photoProvider != null) ...[
                Center(
                  child: AppTappable(
                    onTap: _canPickPhotos ? _showImageSourceDialog : null,
                    child: Container(
                      width: 128,
                      height: 128,
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: scheme.outlineVariant),
                        image: _photoProvider != null
                            ? DecorationImage(
                                image: _photoProvider!,
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: _photoProvider == null
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  AppIcons.addPhoto,
                                  size: 32,
                                  color: scheme.primary,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  l10n.addPhoto,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            )
                          : Stack(
                              children: [
                                // Pastille « modifier » : seulement là où une
                                // nouvelle photo peut être choisie.
                                if (_canPickPhotos)
                                  Positioned(
                                    right: AppSpacing.sm,
                                    bottom: AppSpacing.sm,
                                    child: Container(
                                      padding:
                                          const EdgeInsets.all(AppSpacing.xs),
                                      // PALETTE FIGÉE : pastille posée sur la
                                      // photo du produit, pas sur une surface
                                      // du thème — noir translucide + icône
                                      // blanche restent le seul couple lisible
                                      // sur n'importe quel cliché.
                                      decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        AppIcons.edit,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
              ],

              // Product Name
              Text(l10n.productNameLabel, style: labelStyle),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: l10n.productNameHint,
                  prefixIcon: const Icon(AppIcons.shoppingBag),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return l10n.productNameRequired;
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.lg),

              // Product Price
              Text(l10n.productPriceLabel(MoneyFormatter.display(currency)), style: labelStyle),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _priceController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  hintText: '0',
                  suffixText: MoneyFormatter.display(currency),
                  prefixIcon: const Icon(AppIcons.category),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return l10n.productPriceRequired;
                  }
                  final p = double.tryParse(value.replaceAll(',', '.'));
                  if (p == null || p < 0) {
                    return l10n.productPriceInvalid;
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.lg),

              // Description
              Text(l10n.productDescriptionLabel, style: labelStyle),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: l10n.productDescriptionHint,
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
