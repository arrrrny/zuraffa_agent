part of 'domain_hub_test.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
final class Product implements ZorphyEntityBase<String> {
  const Product.fromTrusted({
    required this.id,
    required this.name,
    required this.price,
  });

  final String id;

  final String name;

  final double price;

  static const ProductLenses lenses = ProductLenses();

  static const ZorphyEntityDescriptor<Product> descriptor =
      _ProductDescriptor._();

  ProductCopyWith get copyWith => _ProductCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Product &&
        this.id == other.id &&
        this.name == other.name &&
        this.price == other.price;
  }

  @override
  int get hashCode => Object.hashAll([id, name, price]);

  @override
  String toString() => 'Product(id: $id, name: $name, price: $price)';

  String get principalKey => id;

  static ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    if (depth > maxDepth) {
      return BoundaryErr<Product>(
        targetType: 'Product',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in raw.keys) {
        if (!<String>{'id', 'name', 'price'}.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_id = raw['id'];
    final String? _id = _boundaryAs<String>(raw_id, '/id', violations);
    final Object? raw_name = raw['name'];
    final String? _name = _boundaryAs<String>(raw_name, '/name', violations);
    final Object? raw_price = raw['price'];
    final double? _price = _boundaryDouble(raw_price, '/price', violations);
    if (violations.isNotEmpty) {
      return BoundaryErr<Product>(
        targetType: 'Product',
        violations: violations,
      );
    }
    return BoundaryOk<Product>(
      Product.fromTrusted(id: _id!, name: _name!, price: _price!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding Product',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
    map['name'] = this.name;
    map['price'] = this.price;
    return map;
  }

  static ZorphyBoundaryResult<Product> fromJson(Map<String, dynamic> json) {
    return Product.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [Product].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<Product, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      '/id' => ZorphyLens<Product, Object?>(
        path: '/id',
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      '/name' => ZorphyLens<Product, Object?>(
        path: '/name',
        get: (root) => root.name,
        set: (root, value) => root.copyWith(name: value as String),
      ),
      '/price' => ZorphyLens<Product, Object?>(
        path: '/price',
        get: (root) => root.price,
        set: (root, value) => root.copyWith(price: value as double),
      ),
      _ => null,
    };
  }
}

abstract interface class ProductCopyWith {
  Product call({String? id, String? name, double? price});
}

final class _ProductCopyWith implements ProductCopyWith {
  const _ProductCopyWith(this._value);

  final Product _value;

  @override
  Product call({Object? id, Object? name, Object? price}) {
    _value;
    return Product.fromTrusted(
      id: id == null ? _value.id : id as String,
      name: name == null ? _value.name : name as String,
      price: price == null ? _value.price : price as double,
    );
  }
}

final class ProductPatch implements ZorphyPatch<Product> {
  ProductPatch({
    PatchValue<String> id = const PatchValue.unchanged(),
    PatchValue<String> name = const PatchValue.unchanged(),
    PatchValue<double> price = const PatchValue.unchanged(),
  }) : id = id,
       name = name,
       price = price;

  final PatchValue<String> id;

  final PatchValue<String> name;

  final PatchValue<double> price;

  ProductPatch withId(String value) {
    return ProductPatch(
      id: PatchValue.set(value),
      name: this.name,
      price: this.price,
    );
  }

  ProductPatch withName(String value) {
    return ProductPatch(
      id: this.id,
      name: PatchValue.set(value),
      price: this.price,
    );
  }

  ProductPatch withPrice(double value) {
    return ProductPatch(
      id: this.id,
      name: this.name,
      price: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return id.isUnchanged && name.isUnchanged && price.isUnchanged;
  }

  @override
  bool get isNotEmpty {
    return !isEmpty;
  }

  @override
  Product apply(covariant Product target) {
    if (isEmpty) return target;
    return target.copyWith(
      id: this.id.isUnchanged ? target.id : this.id.valueOrNull,
      name: this.name.isUnchanged ? target.name : this.name.valueOrNull,
      price: this.price.isUnchanged ? target.price : this.price.valueOrNull,
    );
  }

  @override
  ProductPatch compose(ZorphyPatch<Product> next) {
    if (next.isEmpty) return this;
    if (next is! ProductPatch) {
      throw ArgumentError.value(
        next,
        'next',
        'ProductPatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return ProductPatch(
      id: next.id.isUnchanged ? this.id : next.id,
      name: next.name.isUnchanged ? this.name : next.name,
      price: next.price.isUnchanged ? this.price : next.price,
    );
  }

  @override
  ProductPatch invert(Product before) {
    return ProductPatch(
      id: this.id.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.id),
      name: this.name.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.name),
      price: this.price.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.price),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.id.isSet) wire['id'] = this.id.valueOrNull;
    if (this.name.isSet) wire['name'] = this.name.valueOrNull;
    if (this.price.isSet) wire['price'] = this.price.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'Product',
      'patchKind': 'Product',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static ProductPatch diff(Product previous, Product next) {
    if (identical(previous, next)) return ProductPatch();
    var changes = ProductPatch();
    if (previous.id != next.id) changes = changes.withId(next.id);
    if (previous.name != next.name) changes = changes.withName(next.name);
    if (previous.price != next.price) changes = changes.withPrice(next.price);
    return changes;
  }

  static ZorphyBoundaryResult<ProductPatch> fromWire(Map<String, Object?> raw) {
    final violations = <FieldViolation>[];
    final ops = ZorphyPatchWire.opsOf(raw, '', violations);
    final prefix = ZorphyPatchWire.opsPathOf(raw);
    PatchValue<String>? idValue;
    if (ops != null && ops.containsKey('id')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['id'],
        '$prefix/id',
        violations,
      );
      idValue = (() {
        final idDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/id',
          violations,
        );
        return idDecoded == null ? null : PatchValue<String>.set(idDecoded);
      })();
    }
    PatchValue<String>? nameValue;
    if (ops != null && ops.containsKey('name')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['name'],
        '$prefix/name',
        violations,
      );
      nameValue = (() {
        final nameDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/name',
          violations,
        );
        return nameDecoded == null ? null : PatchValue<String>.set(nameDecoded);
      })();
    }
    PatchValue<double>? priceValue;
    if (ops != null && ops.containsKey('price')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['price'],
        '$prefix/price',
        violations,
      );
      priceValue = (() {
        final priceDecoded = ZorphyPatchWire.asDouble(
          rawValue,
          '$prefix/price',
          violations,
        );
        return priceDecoded == null
            ? null
            : PatchValue<double>.set(priceDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ProductPatch>(
        targetType: 'ProductPatch',
        violations: violations,
      );
    }
    return BoundaryOk<ProductPatch>(
      ProductPatch(
        id: idValue ?? const PatchValue<String>.unchanged(),
        name: nameValue ?? const PatchValue<String>.unchanged(),
        price: priceValue ?? const PatchValue<double>.unchanged(),
      ),
    );
  }
}

class ProductMockData {
  ProductMockData._();

  static Product single({int seed = 0}) {
    return Product.fromTrusted(
      id: 'id-${seed}',
      name: 'name-${seed}',
      price: (seed % 97 + 601).toDouble() + 0.5,
    );
  }

  static List<Product> list({int count = 10}) {
    return List<Product>.generate(count, (index) => single(seed: index));
  }

  static ProductPatch samplePatch() {
    var patch = ProductPatch();
    patch = patch.withId('id-${0}');
    patch = patch.withName('name-${0}');
    patch = patch.withPrice((0 % 97 + 601).toDouble() + 0.5);
    return patch;
  }
}

class ProductWireFixtures {
  ProductWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ProductMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('id'));
    maps.add(Map<String, Object?>.of(base)..['id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('name'));
    maps.add(Map<String, Object?>.of(base)..['name'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('price'));
    maps.add(Map<String, Object?>.of(base)..['price'] = 'not-a-number');
    return maps;
  }
}

final class Review implements ZorphyEntityBase<String> {
  const Review.fromTrusted({
    required this.id,
    required this.productId,
    required this.body,
  });

  final String id;

  final String productId;

  final String body;

  static const ReviewLenses lenses = ReviewLenses();

  static const ZorphyEntityDescriptor<Review> descriptor =
      _ReviewDescriptor._();

  ReviewCopyWith get copyWith => _ReviewCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Review &&
        this.id == other.id &&
        this.productId == other.productId &&
        this.body == other.body;
  }

  @override
  int get hashCode => Object.hashAll([id, productId, body]);

  @override
  String toString() => 'Review(id: $id, productId: $productId, body: $body)';

  String get principalKey => id;

  static ZorphyBoundaryResult<Review> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    if (depth > maxDepth) {
      return BoundaryErr<Review>(
        targetType: 'Review',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in raw.keys) {
        if (!<String>{'id', 'productId', 'body'}.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_id = raw['id'];
    final String? _id = _boundaryAs<String>(raw_id, '/id', violations);
    final Object? raw_productId = raw['productId'];
    final String? _productId = _boundaryAs<String>(
      raw_productId,
      '/productId',
      violations,
    );
    final Object? raw_body = raw['body'];
    final String? _body = _boundaryAs<String>(raw_body, '/body', violations);
    if (violations.isNotEmpty) {
      return BoundaryErr<Review>(targetType: 'Review', violations: violations);
    }
    return BoundaryOk<Review>(
      Review.fromTrusted(id: _id!, productId: _productId!, body: _body!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding Review',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
    map['productId'] = this.productId;
    map['body'] = this.body;
    return map;
  }

  static ZorphyBoundaryResult<Review> fromJson(Map<String, dynamic> json) {
    return Review.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [Review].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<Review, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      '/id' => ZorphyLens<Review, Object?>(
        path: '/id',
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      '/productId' => ZorphyLens<Review, Object?>(
        path: '/productId',
        get: (root) => root.productId,
        set: (root, value) => root.copyWith(productId: value as String),
      ),
      '/body' => ZorphyLens<Review, Object?>(
        path: '/body',
        get: (root) => root.body,
        set: (root, value) => root.copyWith(body: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class ReviewCopyWith {
  Review call({String? id, String? productId, String? body});
}

final class _ReviewCopyWith implements ReviewCopyWith {
  const _ReviewCopyWith(this._value);

  final Review _value;

  @override
  Review call({Object? id, Object? productId, Object? body}) {
    _value;
    return Review.fromTrusted(
      id: id == null ? _value.id : id as String,
      productId: productId == null ? _value.productId : productId as String,
      body: body == null ? _value.body : body as String,
    );
  }
}

final class ReviewPatch implements ZorphyPatch<Review> {
  ReviewPatch({
    PatchValue<String> id = const PatchValue.unchanged(),
    PatchValue<String> productId = const PatchValue.unchanged(),
    PatchValue<String> body = const PatchValue.unchanged(),
  }) : id = id,
       productId = productId,
       body = body;

  final PatchValue<String> id;

  final PatchValue<String> productId;

  final PatchValue<String> body;

  ReviewPatch withId(String value) {
    return ReviewPatch(
      id: PatchValue.set(value),
      productId: this.productId,
      body: this.body,
    );
  }

  ReviewPatch withProductId(String value) {
    return ReviewPatch(
      id: this.id,
      productId: PatchValue.set(value),
      body: this.body,
    );
  }

  ReviewPatch withBody(String value) {
    return ReviewPatch(
      id: this.id,
      productId: this.productId,
      body: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return id.isUnchanged && productId.isUnchanged && body.isUnchanged;
  }

  @override
  bool get isNotEmpty {
    return !isEmpty;
  }

  @override
  Review apply(covariant Review target) {
    if (isEmpty) return target;
    return target.copyWith(
      id: this.id.isUnchanged ? target.id : this.id.valueOrNull,
      productId: this.productId.isUnchanged
          ? target.productId
          : this.productId.valueOrNull,
      body: this.body.isUnchanged ? target.body : this.body.valueOrNull,
    );
  }

  @override
  ReviewPatch compose(ZorphyPatch<Review> next) {
    if (next.isEmpty) return this;
    if (next is! ReviewPatch) {
      throw ArgumentError.value(
        next,
        'next',
        'ReviewPatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return ReviewPatch(
      id: next.id.isUnchanged ? this.id : next.id,
      productId: next.productId.isUnchanged ? this.productId : next.productId,
      body: next.body.isUnchanged ? this.body : next.body,
    );
  }

  @override
  ReviewPatch invert(Review before) {
    return ReviewPatch(
      id: this.id.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.id),
      productId: this.productId.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.productId),
      body: this.body.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.body),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.id.isSet) wire['id'] = this.id.valueOrNull;
    if (this.productId.isSet) wire['productId'] = this.productId.valueOrNull;
    if (this.body.isSet) wire['body'] = this.body.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'Review',
      'patchKind': 'Review',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static ReviewPatch diff(Review previous, Review next) {
    if (identical(previous, next)) return ReviewPatch();
    var changes = ReviewPatch();
    if (previous.id != next.id) changes = changes.withId(next.id);
    if (previous.productId != next.productId)
      changes = changes.withProductId(next.productId);
    if (previous.body != next.body) changes = changes.withBody(next.body);
    return changes;
  }

  static ZorphyBoundaryResult<ReviewPatch> fromWire(Map<String, Object?> raw) {
    final violations = <FieldViolation>[];
    final ops = ZorphyPatchWire.opsOf(raw, '', violations);
    final prefix = ZorphyPatchWire.opsPathOf(raw);
    PatchValue<String>? idValue;
    if (ops != null && ops.containsKey('id')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['id'],
        '$prefix/id',
        violations,
      );
      idValue = (() {
        final idDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/id',
          violations,
        );
        return idDecoded == null ? null : PatchValue<String>.set(idDecoded);
      })();
    }
    PatchValue<String>? productIdValue;
    if (ops != null && ops.containsKey('productId')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['productId'],
        '$prefix/productId',
        violations,
      );
      productIdValue = (() {
        final productIdDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/productId',
          violations,
        );
        return productIdDecoded == null
            ? null
            : PatchValue<String>.set(productIdDecoded);
      })();
    }
    PatchValue<String>? bodyValue;
    if (ops != null && ops.containsKey('body')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['body'],
        '$prefix/body',
        violations,
      );
      bodyValue = (() {
        final bodyDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/body',
          violations,
        );
        return bodyDecoded == null ? null : PatchValue<String>.set(bodyDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ReviewPatch>(
        targetType: 'ReviewPatch',
        violations: violations,
      );
    }
    return BoundaryOk<ReviewPatch>(
      ReviewPatch(
        id: idValue ?? const PatchValue<String>.unchanged(),
        productId: productIdValue ?? const PatchValue<String>.unchanged(),
        body: bodyValue ?? const PatchValue<String>.unchanged(),
      ),
    );
  }
}

class ReviewMockData {
  ReviewMockData._();

  static Review single({int seed = 0}) {
    return Review.fromTrusted(
      id: 'id-${seed}',
      productId: 'productid-${seed}',
      body: 'body-${seed}',
    );
  }

  static List<Review> list({int count = 10}) {
    return List<Review>.generate(count, (index) => single(seed: index));
  }

  static ReviewPatch samplePatch() {
    var patch = ReviewPatch();
    patch = patch.withId('id-${0}');
    patch = patch.withProductId('productid-${0}');
    patch = patch.withBody('body-${0}');
    return patch;
  }
}

class ReviewWireFixtures {
  ReviewWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ReviewMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('id'));
    maps.add(Map<String, Object?>.of(base)..['id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('productId'));
    maps.add(Map<String, Object?>.of(base)..['productId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('body'));
    maps.add(Map<String, Object?>.of(base)..['body'] = 12345);
    return maps;
  }
}

String _boundaryDescribe(Object? value) {
  if (value == null) return 'null';
  final text = value.toString();
  final clipped = text.length > 60 ? '${text.substring(0, 60)}…' : text;
  return '${value.runtimeType} ("$clipped")';
}

T? _boundaryAs<T>(Object? value, String path, List<FieldViolation> violations) {
  if (value is T) return value;
  violations.add(
    FieldViolation(
      path: path,
      expected: '$T',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

double? _boundaryDouble(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  violations.add(
    FieldViolation(
      path: path,
      expected: 'double',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [Product] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `Product.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ProductLenses {
  const ProductLenses();

  ZorphyLens<Product, String> get id =>
      const ZorphyLens<Product, String>(path: '/id', get: _getId, set: _setId);

  static String _getId(Product root) => root.id;

  static Product _setId(Product root, String value) => root.copyWith(id: value);

  ZorphyLens<Product, String> get name => const ZorphyLens<Product, String>(
    path: '/name',
    get: _getName,
    set: _setName,
  );

  static String _getName(Product root) => root.name;

  static Product _setName(Product root, String value) =>
      root.copyWith(name: value);

  ZorphyLens<Product, double> get price => const ZorphyLens<Product, double>(
    path: '/price',
    get: _getPrice,
    set: _setPrice,
  );

  static double _getPrice(Product root) => root.price;

  static Product _setPrice(Product root, double value) =>
      root.copyWith(price: value);
}

/// Typed lenses over [Review] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `Review.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ReviewLenses {
  const ReviewLenses();

  ZorphyLens<Review, String> get id =>
      const ZorphyLens<Review, String>(path: '/id', get: _getId, set: _setId);

  static String _getId(Review root) => root.id;

  static Review _setId(Review root, String value) => root.copyWith(id: value);

  ZorphyLens<Review, String> get productId => const ZorphyLens<Review, String>(
    path: '/productId',
    get: _getProductId,
    set: _setProductId,
  );

  static String _getProductId(Review root) => root.productId;

  static Review _setProductId(Review root, String value) =>
      root.copyWith(productId: value);

  ZorphyLens<Review, String> get body => const ZorphyLens<Review, String>(
    path: '/body',
    get: _getBody,
    set: _setBody,
  );

  static String _getBody(Review root) => root.body;

  static Review _setBody(Review root, String value) =>
      root.copyWith(body: value);
}

/// Typed field descriptors over [Product] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ProductFields.all`.
abstract final class ProductFields {
  static const ZorphyField<Product, String> id = ZorphyField<Product, String>(
    name: 'id',
    jsonKey: 'id',
    pointer: '/id',
    get: _getId,
    set: _setId,
  );

  static const ZorphyField<Product, String> name = ZorphyField<Product, String>(
    name: 'name',
    jsonKey: 'name',
    pointer: '/name',
    get: _getName,
    set: _setName,
  );

  static const ZorphyField<Product, double> price =
      ZorphyField<Product, double>(
        name: 'price',
        jsonKey: 'price',
        pointer: '/price',
        get: _getPrice,
        set: _setPrice,
      );

  static final List<ZorphyField<Product, Object?>> all = List.unmodifiable([
    id.asObject,
    name.asObject,
    price.asObject,
  ]);

  static String _getId(Product root) => root.id;

  static Product _setId(Product root, String value) => root.copyWith(id: value);

  static String _getName(Product root) => root.name;

  static Product _setName(Product root, String value) =>
      root.copyWith(name: value);

  static double _getPrice(Product root) => root.price;

  static Product _setPrice(Product root, double value) =>
      root.copyWith(price: value);
}

/// Typed field descriptors over [Review] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ReviewFields.all`.
abstract final class ReviewFields {
  static const ZorphyField<Review, String> id = ZorphyField<Review, String>(
    name: 'id',
    jsonKey: 'id',
    pointer: '/id',
    get: _getId,
    set: _setId,
  );

  static const ZorphyField<Review, String> productId =
      ZorphyField<Review, String>(
        name: 'productId',
        jsonKey: 'productId',
        pointer: '/productId',
        get: _getProductId,
        set: _setProductId,
      );

  static const ZorphyField<Review, String> body = ZorphyField<Review, String>(
    name: 'body',
    jsonKey: 'body',
    pointer: '/body',
    get: _getBody,
    set: _setBody,
  );

  static final List<ZorphyField<Review, Object?>> all = List.unmodifiable([
    id.asObject,
    productId.asObject,
    body.asObject,
  ]);

  static String _getId(Review root) => root.id;

  static Review _setId(Review root, String value) => root.copyWith(id: value);

  static String _getProductId(Review root) => root.productId;

  static Review _setProductId(Review root, String value) =>
      root.copyWith(productId: value);

  static String _getBody(Review root) => root.body;

  static Review _setBody(Review root, String value) =>
      root.copyWith(body: value);
}

/// The reflection-free descriptor for [Product] (issue #251).
final class _ProductDescriptor implements ZorphyEntityDescriptor<Product> {
  const _ProductDescriptor._();

  String get typeName {
    return 'Product';
  }

  Field<Product, Object?> get principalKeyField {
    return Field<Product, Object?>(
      'id',
      (entity) => entity.id,
      (entity, value) => entity.copyWith(id: value as String),
    );
  }

  List<Field<Product, Object?>> get fields {
    return [
      Field<Product, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      Field<Product, Object?>(
        'name',
        (entity) => entity.name,
        (entity, value) => entity.copyWith(name: value as String),
      ),
      Field<Product, Object?>(
        'price',
        (entity) => entity.price,
        (entity, value) => entity.copyWith(price: value as double),
      ),
    ];
  }

  ZorphyPatch<Product> diff(Product previous, Product next) {
    return ProductPatch.diff(previous, next);
  }

  Product applyPatch(Product entity, ZorphyPatch<Product> patch) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(Product entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<Product> fromWire(Map<String, Object?> raw) {
    return Product.fromWire(raw);
  }

  Object principalKeyOf(Product entity) {
    return entity.id;
  }

  Field<Product, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  Set<String> conflictingPaths(ZorphyPatch<Product> a, ZorphyPatch<Product> b) {
    final mine = a.toWire().keys.toSet();
    final theirs = b.toWire().keys.toSet();
    return <String>{for (final key in mine.intersection(theirs)) '/$key'};
  }

  ZorphyPatch<Product> composePatches(
    ZorphyPatch<Product> base,
    ZorphyPatch<Product> next,
  ) {
    return base.compose(next);
  }
}

/// The reflection-free descriptor for [Review] (issue #251).
final class _ReviewDescriptor implements ZorphyEntityDescriptor<Review> {
  const _ReviewDescriptor._();

  String get typeName {
    return 'Review';
  }

  Field<Review, Object?> get principalKeyField {
    return Field<Review, Object?>(
      'id',
      (entity) => entity.id,
      (entity, value) => entity.copyWith(id: value as String),
    );
  }

  List<Field<Review, Object?>> get fields {
    return [
      Field<Review, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      Field<Review, Object?>(
        'productId',
        (entity) => entity.productId,
        (entity, value) => entity.copyWith(productId: value as String),
      ),
      Field<Review, Object?>(
        'body',
        (entity) => entity.body,
        (entity, value) => entity.copyWith(body: value as String),
      ),
    ];
  }

  ZorphyPatch<Review> diff(Review previous, Review next) {
    return ReviewPatch.diff(previous, next);
  }

  Review applyPatch(Review entity, ZorphyPatch<Review> patch) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(Review entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<Review> fromWire(Map<String, Object?> raw) {
    return Review.fromWire(raw);
  }

  Object principalKeyOf(Review entity) {
    return entity.id;
  }

  Field<Review, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  Set<String> conflictingPaths(ZorphyPatch<Review> a, ZorphyPatch<Review> b) {
    final mine = a.toWire().keys.toSet();
    final theirs = b.toWire().keys.toSet();
    return <String>{for (final key in mine.intersection(theirs)) '/$key'};
  }

  ZorphyPatch<Review> composePatches(
    ZorphyPatch<Review> base,
    ZorphyPatch<Review> next,
  ) {
    return base.compose(next);
  }
}
