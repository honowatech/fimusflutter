import '../utils/currency_converter.dart';

class Product {
  final String id;
  final String name;
  final double price;
  final String? photoPath;
  final String? description;

  /// Devise du prix (code ISO 4217), posée à la création. `null` = inconnue :
  /// l'affichage retombe sur la devise du profil.
  final String? currency;
  final String createdAt;
  final String? updatedAt;
  final bool isSynced;
  final String syncAction;

  Product({
    required this.id,
    required this.name,
    required this.price,
    this.photoPath,
    this.description,
    String? currency,
    required this.createdAt,
    this.updatedAt,
    this.isSynced = false,
    this.syncAction = 'created',
  }) : currency = CurrencyConverter.normalizeCode(currency);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'price': price,
      'photo_path': photoPath,
      'description': description,
      'currency': currency,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'is_synced': isSynced ? 1 : 0,
      'sync_action': syncAction,
    };
  }

  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id'].toString(),
      name: map['name'] ?? '',
      price: (map['price'] is num)
          ? (map['price'] as num).toDouble()
          : double.tryParse(map['price']?.toString() ?? '0') ?? 0.0,
      photoPath: map['photo_path'] ?? map['photoUrl'] ?? map['photo_url'],
      description: map['description'],
      currency: map['currency'],
      createdAt: map['created_at'] ?? DateTime.now().toIso8601String(),
      updatedAt: map['updated_at'],
      isSynced: map['is_synced'] == 1 || map['is_synced'] == true,
      syncAction: map['sync_action'] ?? 'created',
    );
  }

  Product copyWith({
    String? id,
    String? name,
    double? price,
    String? photoPath,
    String? description,
    String? currency,
    String? createdAt,
    String? updatedAt,
    bool? isSynced,
    String? syncAction,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      photoPath: photoPath ?? this.photoPath,
      description: description ?? this.description,
      currency: currency ?? this.currency,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isSynced: isSynced ?? this.isSynced,
      syncAction: syncAction ?? this.syncAction,
    );
  }
}
