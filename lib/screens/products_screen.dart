import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../models/product.dart';
import '../providers/product_provider.dart';
import '../providers/profile_provider.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/amount_text.dart';
import '../widgets/app_feedback.dart';
import '../widgets/app_list_row.dart';
import '../widgets/empty_state.dart';
import '../widgets/product_photo.dart';
import '../widgets/skeleton.dart';
import 'add_product_screen.dart';
import '../widgets/app_icons.dart';

class ProductsScreen extends StatefulWidget {
  static final GlobalKey<ProductsScreenState> globalKey =
      GlobalKey<ProductsScreenState>();

  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => ProductsScreenState();
}

class ProductsScreenState extends State<ProductsScreen> {
  final TextEditingController _searchController = TextEditingController();

  void handleFabPress() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddProductScreen()),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmDeleteProduct(Product product) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showAppConfirm(
      context,
      title: l10n.deleteProductTitle,
      message: l10n.deleteProductConfirm(product.name),
      confirmLabel: l10n.delete,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await context.read<ProductProvider>().deleteProduct(product.id);
    if (mounted) {
      showAppToast(
        context,
        l10n.productDeleted(product.name),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final currency = context.watch<ProfileProvider>().profile.currency;
    final productProvider = context.watch<ProductProvider>();
    final products = productProvider.products;

    final scheme = theme.colorScheme;
    final searching = _searchController.text.isNotEmpty;

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Barre de recherche : champ du thème, sans habillage local.
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => productProvider.setSearchQuery(val),
              decoration: InputDecoration(
                hintText: l10n.searchProductHint,
                prefixIcon: const Icon(AppIcons.search),
                suffixIcon: searching
                    ? IconButton(
                        tooltip: l10n.clearSearch,
                        icon: const Icon(AppIcons.close),
                        onPressed: () {
                          _searchController.clear();
                          productProvider.setSearchQuery('');
                        },
                      )
                    : null,
              ),
            ),
          ),

          // Compteur
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xs,
            ),
            child: Text(
              l10n.productsCount(products.length),
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),

          // Liste ou état vide
          Expanded(
            child: productProvider.isLoading
                ? const SingleChildScrollView(
                    physics: NeverScrollableScrollPhysics(),
                    child: SkeletonList(),
                  )
                : products.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          child: EmptyState(
                            icon: AppIcons.products,
                            title: searching
                                ? l10n.noProductFound
                                : l10n.emptyCatalog,
                            message: searching
                                ? l10n.trySearchAgain
                                : l10n.emptyCatalogHint,
                            actionLabel:
                                searching ? null : l10n.addFirstProduct,
                            actionIcon: AppIcons.add,
                            onAction: searching ? null : handleFabPress,
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () => productProvider.loadProducts(),
                        child: ListView.separated(
                          // Marge basse : la liste ne passe pas sous le bouton
                          // flottant de l'écran principal.
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.sm,
                            AppSpacing.lg,
                            80,
                          ),
                          itemCount: products.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) {
                            final product = products[index];
                            final description = product.description;

                            return Card(
                              margin: EdgeInsets.zero,
                              child: AppListRow(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.md,
                                  AppSpacing.md,
                                  AppSpacing.xs,
                                  AppSpacing.md,
                                ),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => AddProductScreen(
                                        productToEdit: product,
                                      ),
                                    ),
                                  );
                                },
                                // Miniature photo
                                leading: ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.md),
                                  child: Container(
                                    width: 56,
                                    height: 56,
                                    color: scheme.surfaceContainerHigh,
                                    child: ProductPhoto(
                                      path: product.photoPath,
                                      placeholder: Icon(
                                        AppIcons.inventory,
                                        color: scheme.onSurfaceVariant,
                                        size: 24,
                                      ),
                                    ),
                                  ),
                                ),
                                title: product.name,
                                subtitle: description != null &&
                                        description.isNotEmpty
                                    ? description
                                    : null,
                                footer: AmountText(
                                  product.price,
                                  currency: MoneyFormatter.label(
                                    product.currency,
                                    currency,
                                  ),
                                  decimalPlaces:
                                      product.price % 1 == 0 ? null : 2,
                                ),
                                // Menu d'options
                                trailing: PopupMenuButton<String>(
                                  icon: const Icon(AppIcons.more),
                                  onSelected: (action) {
                                    if (action == 'edit') {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => AddProductScreen(
                                            productToEdit: product,
                                          ),
                                        ),
                                      );
                                    } else if (action == 'delete') {
                                      _confirmDeleteProduct(product);
                                    }
                                  },
                                  itemBuilder: (ctx) => [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Row(
                                        children: [
                                          const Icon(AppIcons.edit, size: 20),
                                          const SizedBox(width: AppSpacing.md),
                                          Text(l10n.modify),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(
                                            AppIcons.delete,
                                            color: scheme.error,
                                            size: 20,
                                          ),
                                          const SizedBox(width: AppSpacing.md),
                                          Text(
                                            l10n.delete,
                                            style:
                                                TextStyle(color: scheme.error),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
