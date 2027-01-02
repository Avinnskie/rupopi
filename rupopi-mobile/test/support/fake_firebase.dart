// Paket *_platform_interface sudah ikut terpasang bersama paket Firebase-nya.
// ignore_for_file: depend_on_referenced_packages

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
// ignore: implementation_imports
import 'package:cloud_firestore_platform_interface/src/method_channel/method_channel_field_value.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';

/// Firebase tiruan di memori. Yang diganti hanya lapisan paling bawah, jadi
/// kode Rupopi, `cloud_firestore`, dan `firebase_auth` yang diuji tetap yang
/// asli.
///
/// Yang ditiru: cache per HP, antrean tulisan saat tidak ada sinyal, `batch`
/// yang berhasil atau gagal seluruhnya, dan aturan "hanya pemiliknya" untuk
/// `/users/{uid}`. Isi `firestore.rules` diuji terpisah di `firestore-tests/`.
class FakeCloud {
  FakeCloud() {
    _current = this;
    Firebase.delegatePackingProperty = _FakeCore();
    FirebaseFirestorePlatform.instance = _FirestoreRoot();
    FirebaseAuthPlatform.instance = _AuthRoot();
  }

  static late FakeCloud _current;
  static int _phoneCount = 0;

  final Map<String, Map<String, dynamic>> docs = {};
  final Map<String, FakeAccount> accounts = {};
  final Map<String, FakePhoneCloud> _phones = {};

  /// Hitungan operasi seperti yang ditagih Firestore.
  int reads = 0;
  int writes = 0;
  int deletes = 0;

  /// Menolak tulisan tertentu, seperti aturan server.
  bool Function(String path, Map<String, dynamic>? next)? rejects;

  DateTime now = DateTime(2026, 12, 28, 20);

  void resetCounters() => reads = writes = deletes = 0;

  Iterable<String> pathsUnder(String prefix) =>
      docs.keys.where((p) => p.startsWith('$prefix/') || p == prefix);

  /// HP baru yang belum pernah membuka Rupopi.
  Future<FakePhoneCloud> newPhone() async {
    final app = await Firebase.initializeApp(
      name: 'hp${_phoneCount++}',
      options: const FirebaseOptions(
        apiKey: 'uji',
        appId: 'uji',
        messagingSenderId: 'uji',
        projectId: 'demo-rupopi',
      ),
    );
    final phone = FakePhoneCloud._(this, app);
    _phones[app.name] = phone;
    return phone;
  }

  bool _isAllowed(String? uid, String path, Map<String, dynamic>? next) {
    final parts = path.split('/');
    if (uid == null || parts.first == 'users' && parts[1] != uid) return false;
    return !(rejects?.call(path, next) ?? false);
  }

  void _tell() {
    for (final phone in _phones.values) {
      if (phone.isOnline) phone._refresh();
    }
  }
}

class FakeAccount {
  FakeAccount({
    required this.uid,
    required this.email,
    required this.providers,
    this.password,
    this.name,
  });

  final String uid;
  final String email;
  final List<String> providers;
  String? password;
  String? name;

  /// Firebase menolak penghapusan akun kalau masuknya sudah lama.
  bool signedInLongAgo = false;
  bool appleTokenRevoked = false;
}

class _Pending {
  _Pending(this.ops, this.owner) {
    // Saat aplikasi ditutup, tidak ada lagi yang menunggu hasilnya.
    unawaited(done.future.catchError((_) {}));
  }

  final List<_Op> ops;

  /// Antrean Firestore terpisah per akun, dan hanya terkirim selama pemiliknya
  /// sedang masuk.
  final String? owner;
  final Completer<void> done = Completer<void>();
}

class _Op {
  _Op(this.kind, this.path, [this.data, this.merge = false]);

  /// 'set', 'update', atau 'delete'.
  final String kind;
  final String path;
  final Map<String, dynamic>? data;
  final bool merge;
}

/// Satu HP: punya cache, antrean, dan akun yang sedang masuk.
class FakePhoneCloud {
  FakePhoneCloud._(this.server, this.app);

  final FakeCloud server;
  final FirebaseApp app;

  final Map<String, Map<String, dynamic>> _known = {};
  final List<_Pending> _queue = [];
  final _changes = StreamController<void>.broadcast(sync: true);
  final _authChanges = StreamController<UserPlatform?>.broadcast();
  final _tokenChanges = StreamController<UserPlatform?>.broadcast();
  bool _online = true;
  FakeAccount? account;

  void emitTokenRefresh() {
    _tokenChanges.add(account == null ? null : _User(this, account!));
  }

  FirebaseFirestore get firestore => FirebaseFirestore.instanceFor(app: app);
  FirebaseAuth get auth => FirebaseAuth.instanceFor(app: app);

  bool get isOnline => _online;
  int get pendingWrites => _queue.length;

  /// Isi cache Firestore di HP ini.
  Iterable<String> get cachedPaths => _view.keys;
  bool isRunning = true;

  void goOffline() => _online = false;

  Future<void> goOnline() async {
    _online = true;
    _flush();
    _refresh();
    await Future<void>.delayed(Duration.zero);
  }

  void _flush() {
    final own = _queue.where((p) => p.owner == account?.uid).toList();
    for (final pending in own) {
      _queue.remove(pending);
      _send(pending);
    }
  }

  /// Cache seperti yang terlihat aplikasi: data server terakhir yang pernah
  /// diunduh, ditambah tulisan yang belum terkirim.
  Map<String, Map<String, dynamic>> get _view {
    final view = {for (final e in _known.entries) e.key: _copy(e.value)};
    for (final waiting in _queue.where((p) => p.owner == account?.uid)) {
      try {
        _apply(view, waiting.ops, server.now);
      } on FirebaseException {
        // Baru diketahui gagal saat sampai di server.
      }
    }
    return view;
  }

  void _refresh() {
    for (final path in _known.keys.toList()) {
      final latest = server.docs[path];
      latest == null ? _known.remove(path) : _known[path] = _copy(latest);
    }
    _changes.add(null);
  }

  Future<void> _write(List<_Op> ops) {
    final pending = _Pending(ops, account?.uid);
    if (_online) {
      _send(pending);
    } else {
      _queue.add(pending);
      _changes.add(null);
    }
    return pending.done.future;
  }

  void _send(_Pending pending) {
    final next = {for (final e in server.docs.entries) e.key: _copy(e.value)};
    try {
      _apply(next, pending.ops, server.now);
      for (final op in pending.ops) {
        if (!server._isAllowed(account?.uid, op.path, next[op.path])) {
          throw _denied();
        }
      }
    } on FirebaseException catch (error) {
      pending.done.completeError(error);
      _changes.add(null);
      return;
    }
    server.docs
      ..clear()
      ..addAll(next);
    for (final op in pending.ops) {
      op.kind == 'delete' ? server.deletes++ : server.writes++;
      if (next[op.path] != null) _known[op.path] = _copy(next[op.path]!);
    }
    pending.done.complete();
    server._tell();
  }

  void _setAccount(FakeAccount? next) {
    account = next;
    if (_online) _flush();
    final user = next == null ? null : _User(this, next);
    _authChanges.add(user);
    _tokenChanges.add(user);
  }

  static FirebaseException _denied() =>
      FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied');

  static void _apply(
    Map<String, Map<String, dynamic>> target,
    List<_Op> ops,
    DateTime now,
  ) {
    for (final op in ops) {
      if (op.kind == 'delete') {
        target.remove(op.path);
        continue;
      }
      if (op.kind == 'update' && !target.containsKey(op.path)) {
        throw FirebaseException(plugin: 'cloud_firestore', code: 'not-found');
      }
      final keeps = op.kind == 'update' || op.merge;
      final doc = keeps
          ? _copy(target[op.path] ?? const {})
          : <String, dynamic>{};
      op.data!.forEach((key, value) {
        final steps = op.kind == 'update' ? key.split('.') : [key];
        var place = doc;
        for (final step in steps.take(steps.length - 1)) {
          place =
              place.putIfAbsent(step, () => <String, dynamic>{})
                  as Map<String, dynamic>;
        }
        _put(place, steps.last, value, now, mergeMaps: op.merge);
      });
      target[op.path] = doc;
    }
  }

  static void _put(
    Map<String, dynamic> place,
    String key,
    dynamic value,
    DateTime now, {
    bool mergeMaps = false,
  }) {
    final change = value is FieldValuePlatform
        ? FieldValuePlatform.getDelegate(value)
        : value;
    if (change is! MethodChannelFieldValue) {
      if (value is Map) {
        final targetMap = mergeMaps && place[key] is Map
            ? Map<String, dynamic>.from(place[key] as Map)
            : <String, dynamic>{};
        value.forEach(
          (k, v) => _put(targetMap, '$k', v, now, mergeMaps: mergeMaps),
        );
        place[key] = targetMap;
      } else {
        place[key] = value;
      }
      return;
    }
    final before = place[key];
    switch (change.type) {
      case FieldValueType.delete:
        place.remove(key);
      case FieldValueType.serverTimestamp:
        place[key] = Timestamp.fromDate(now);
      case FieldValueType.incrementDouble || FieldValueType.incrementInteger:
        place[key] = (before is num ? before : 0) + (change.value as num);
      case FieldValueType.arrayUnion:
        final list = [...?(before as List?)];
        for (final item in change.value as List) {
          if (!list.contains(item)) list.add(item);
        }
        place[key] = list;
      case FieldValueType.arrayRemove:
        place[key] = [
          for (final item in [...?(before as List?)])
            if (!(change.value as List).contains(item)) item,
        ];
    }
  }
}

Map<String, dynamic> _copy(Map<String, dynamic> source) => {
  for (final e in source.entries)
    e.key: switch (e.value) {
      final Map<dynamic, dynamic> map => _copy(Map<String, dynamic>.from(map)),
      final List<dynamic> list => [...list],
      _ => e.value,
    },
};

// ---------------------------------------------------------------------------
// firebase_core
// ---------------------------------------------------------------------------

class _FakeCore extends FirebasePlatform {
  final Map<String, FirebaseAppPlatform> _apps = {};

  @override
  List<FirebaseAppPlatform> get apps => _apps.values.toList();

  @override
  Future<FirebaseAppPlatform> initializeApp({
    String? name,
    FirebaseOptions? options,
  }) async => _apps[name!] = FirebaseAppPlatform(name, options!);

  @override
  FirebaseAppPlatform app([String name = defaultFirebaseAppName]) =>
      _apps[name]!;
}

// ---------------------------------------------------------------------------
// cloud_firestore
// ---------------------------------------------------------------------------

class _FirestoreRoot extends FirebaseFirestorePlatform {
  @override
  FirebaseFirestorePlatform delegateFor({
    required FirebaseApp app,
    required String databaseId,
  }) => _Firestore(app, FakeCloud._current._phones[app.name]!);
}

class _Firestore extends FirebaseFirestorePlatform {
  _Firestore(FirebaseApp app, this.phone)
    : super(appInstance: app, databaseChoice: '(default)');

  final FakePhoneCloud phone;

  @override
  CollectionReferencePlatform collection(String collectionPath) =>
      _Collection(this, collectionPath);

  @override
  DocumentReferencePlatform doc(String documentPath) =>
      _Document(this, documentPath);

  @override
  WriteBatchPlatform batch() => _Batch(phone);

  @override
  Future<void> disableNetwork() async {
    phone.goOffline();
  }

  @override
  Future<void> enableNetwork() async {
    await phone.goOnline();
  }

  @override
  Future<void> waitForPendingWrites() async {
    final owner = phone.account?.uid;
    while (phone._queue.any((p) => p.owner == owner)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  @override
  Future<void> terminate() async => phone.isRunning = false;

  @override
  Future<void> clearPersistence() async {
    // Sama seperti aslinya: hanya boleh saat Firestore berhenti.
    if (phone.isRunning) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'failed-precondition',
      );
    }
    phone._known.clear();
    phone._queue.clear();
    phone.isRunning = true;
  }

  DocumentSnapshotPlatform snapshot(
    String path,
    Map<String, dynamic>? data, {
    required bool isFromCache,
  }) => DocumentSnapshotPlatform(
    this,
    path,
    data,
    PigeonSnapshotMetadata(hasPendingWrites: false, isFromCache: isFromCache),
  );
}

class _Batch extends WriteBatchPlatform {
  _Batch(this.phone);

  final FakePhoneCloud phone;
  final List<_Op> ops = [];

  @override
  Future<void> commit() => phone._write(ops);

  @override
  void delete(String documentPath) => ops.add(_Op('delete', documentPath));

  @override
  void set(
    String documentPath,
    Map<String, dynamic> data, [
    SetOptions? options,
  ]) => ops.add(_Op('set', documentPath, data, options?.merge ?? false));

  @override
  void update(String documentPath, Map<String, dynamic> data) =>
      ops.add(_Op('update', documentPath, data));
}

class _Document extends DocumentReferencePlatform {
  _Document(_Firestore super.firestore, super.path);

  _Firestore get _db => firestore as _Firestore;

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) =>
      _db.phone._write([_Op('set', path, data, options?.merge ?? false)]);

  @override
  Future<void> update(Map<FieldPath, dynamic> data) => _db.phone._write([
    _Op('update', path, {
      for (final e in data.entries) e.key.components.join('.'): e.value,
    }),
  ]);

  @override
  Future<void> delete() => _db.phone._write([_Op('delete', path)]);

  @override
  Future<DocumentSnapshotPlatform> get([
    GetOptions options = const GetOptions(),
  ]) async {
    final phone = _db.phone;
    if (!phone.isOnline || options.source == Source.cache) {
      final cached = phone._view[path];
      if (cached == null || options.source == Source.server) {
        throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
      }
      return _db.snapshot(path, cached, isFromCache: true);
    }
    if (!phone.server._isAllowed(phone.account?.uid, path, null)) {
      throw FakePhoneCloud._denied();
    }
    phone.server.reads++;
    final data = phone.server.docs[path];
    if (data != null) phone._known[path] = _copy(data);
    return _db.snapshot(path, phone._view[path], isFromCache: false);
  }
}

class _Collection extends CollectionReferencePlatform {
  _Collection(_Firestore super.firestore, super.path);

  @override
  Map<String, dynamic> get parameters => const {'where': [], 'orderBy': []};

  @override
  DocumentReferencePlatform doc([String? path]) =>
      firestore.doc('${this.path}/$path');

  _Query get _all => _Query(firestore as _Firestore, path, parameters);

  @override
  QueryPlatform limit(int limit) => _all.limit(limit);

  @override
  QueryPlatform orderBy(Iterable<List<dynamic>> orders) => _all.orderBy(orders);

  @override
  QueryPlatform where(List<List<dynamic>> conditions) => _all.where(conditions);

  @override
  bool get isCollectionGroupQuery => false;

  @override
  QueryPlatform startAfterDocument(
    List<dynamic> orders,
    List<dynamic> values,
  ) => _all.startAfterDocument(orders, values);

  @override
  Future<QuerySnapshotPlatform> get([
    GetOptions options = const GetOptions(),
  ]) => _all.get(options);

  @override
  Stream<QuerySnapshotPlatform> snapshots({
    bool includeMetadataChanges = false,
    required ListenSource listenSource,
  }) => _all.snapshots(listenSource: listenSource);
}

class _Query extends QueryPlatform {
  _Query(_Firestore super.firestore, this.path, super.params);

  final String path;

  _Query _with(String key, Object? value) =>
      _Query(firestore as _Firestore, path, {...parameters, key: value});

  @override
  QueryPlatform limit(int limit) => _with('limit', limit);

  @override
  QueryPlatform orderBy(Iterable<List<dynamic>> orders) =>
      _with('orderBy', orders.toList());

  @override
  QueryPlatform where(List<List<dynamic>> conditions) =>
      _with('where', conditions);

  @override
  bool get isCollectionGroupQuery => false;

  @override
  QueryPlatform startAfterDocument(
    List<dynamic> orders,
    List<dynamic> values,
  ) => _Query(firestore as _Firestore, path, {
    ...parameters,
    'orderBy': orders.toList(),
    'startAfter': values.toList(),
  });

  List<MapEntry<String, Map<String, dynamic>>> _match(
    Map<String, Map<String, dynamic>> docs,
  ) {
    Object? field(MapEntry<String, Map<String, dynamic>> entry, Object? name) {
      if (name == FieldPath.documentId || name == '__name__') {
        return entry.key.split('/').last;
      }
      return entry.value[name is FieldPath
          ? name.components.join('.')
          : '$name'];
    }

    var found = [
      for (final e in docs.entries)
        if (e.key.startsWith('$path/') &&
            !e.key.substring(path.length + 1).contains('/') &&
            (parameters['where'] as List).every((c) {
              final [name, op, wanted] = c as List;
              final actual = field(e, name);
              return switch (op) {
                'array-contains' =>
                  (actual as List?)?.contains(wanted) ?? false,
                '==' => actual == wanted,
                '>=' => (actual as Comparable).compareTo(wanted) >= 0,
                '>' => (actual as Comparable).compareTo(wanted) > 0,
                '<' => (actual as Comparable).compareTo(wanted) < 0,
                '<=' => (actual as Comparable).compareTo(wanted) <= 0,
                _ => throw UnimplementedError('Syarat $op belum ditiru'),
              };
            }))
          e,
    ];
    final orders = (parameters['orderBy'] as List).cast<List<dynamic>>();
    if (orders.isNotEmpty) {
      found.sort((a, b) {
        for (final [name, descending] in orders) {
          final order = (field(a, name) as Comparable).compareTo(
            field(b, name),
          );
          if (order != 0) return descending == true ? -order : order;
        }
        final lastDesc = orders.last[1] == true;
        final idOrder = a.key.split('/').last.compareTo(b.key.split('/').last);
        return lastDesc ? -idOrder : idOrder;
      });
    }
    final cursor = parameters['startAfter'] as List?;
    if (cursor != null && cursor.isNotEmpty) {
      found = [
        for (final e in found)
          if (_isAfterCursor(e, orders, cursor, field)) e,
      ];
    }
    final limit = parameters['limit'] as int?;
    if (limit != null) found = found.take(limit).toList();
    return found;
  }

  static bool _isAfterCursor(
    MapEntry<String, Map<String, dynamic>> entry,
    List<List<dynamic>> orders,
    List<dynamic> cursor,
    Object? Function(MapEntry<String, Map<String, dynamic>>, Object?) field,
  ) {
    final len = orders.length < cursor.length ? orders.length : cursor.length;
    for (var i = 0; i < len; i++) {
      final [name, descending] = orders[i];
      final actual = field(entry, name) as Comparable;
      final target = cursor[i] as Comparable;
      final cmp = actual.compareTo(target);
      if (cmp != 0) return descending == true ? cmp < 0 : cmp > 0;
    }
    return false;
  }

  QuerySnapshotPlatform _snapshot({required bool isFromCache}) {
    final db = firestore as _Firestore;
    return QuerySnapshotPlatform(
      [
        for (final e in _match(db.phone._view))
          db.snapshot(e.key, e.value, isFromCache: isFromCache),
      ],
      const [],
      SnapshotMetadataPlatform(false, isFromCache),
    );
  }

  Future<void> _download() async {
    final phone = (firestore as _Firestore).phone;
    if (!phone.server._isAllowed(phone.account?.uid, path, null)) {
      throw FakePhoneCloud._denied();
    }
    final found = _match(phone.server.docs);
    // Kueri server yang lengkap harus membuang dokumen yang sudah dihapus.
    final missing = _match(phone._known)
        .where((entry) => !phone.server.docs.containsKey(entry.key))
        .map((entry) => entry.key)
        .toList();
    for (final key in missing) {
      phone._known.remove(key);
    }
    // Kueri kosong tetap dihitung satu kali baca.
    phone.server.reads += found.isEmpty ? 1 : found.length;
    for (final e in found) {
      phone._known[e.key] = _copy(e.value);
    }
  }

  /// Langganan langsung: hanya dokumen baru atau berubah yang dihitung baca.
  @override
  Stream<QuerySnapshotPlatform> snapshots({
    bool includeMetadataChanges = false,
    required ListenSource listenSource,
  }) {
    final phone = (firestore as _Firestore).phone;
    final seen = <String, String>{};
    String? shown;
    StreamSubscription<void>? sub;
    late final StreamController<QuerySnapshotPlatform> out;

    void show() {
      if (phone.isOnline) {
        for (final e in _match(phone.server.docs)) {
          if (seen[e.key] == '${e.value}') continue;
          seen[e.key] = '${e.value}';
          phone.server.reads++;
          phone._known[e.key] = _copy(e.value);
        }
      }
      final next =
          '${_match(phone._view)}${includeMetadataChanges ? phone.isOnline : ""}';
      if (next == shown) return;
      shown = next;
      out.add(_snapshot(isFromCache: !phone.isOnline));
    }

    out = StreamController<QuerySnapshotPlatform>(
      onListen: () {
        sub = phone._changes.stream.listen((_) => show());
        show();
      },
      onCancel: () => sub?.cancel(),
    );
    return out.stream;
  }

  @override
  Future<QuerySnapshotPlatform> get([
    GetOptions options = const GetOptions(),
  ]) async {
    final isOnline = (firestore as _Firestore).phone.isOnline;
    if (!isOnline && options.source == Source.server) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    }
    final usesServer = isOnline && options.source != Source.cache;
    if (usesServer) await _download();
    return _snapshot(isFromCache: !usesServer);
  }
}

// ---------------------------------------------------------------------------
// firebase_auth
// ---------------------------------------------------------------------------

class _AuthRoot extends FirebaseAuthPlatform {
  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) =>
      _Auth(app, FakeCloud._current._phones[app.name]!);
}

class _Auth extends FirebaseAuthPlatform {
  _Auth(FirebaseApp app, this.phone) : super(appInstance: app);

  final FakePhoneCloud phone;

  @override
  FirebaseAuthPlatform setInitialValues({
    PigeonUserDetails? currentUser,
    String? languageCode,
  }) => this;

  @override
  UserPlatform? get currentUser =>
      phone.account == null ? null : _User(phone, phone.account!);

  @override
  Stream<UserPlatform?> authStateChanges() => Stream.multi((out) {
    // Berlangganan sejak awal, supaya kabar masuk tidak ada yang terlewat.
    out.add(currentUser);
    final sub = phone._authChanges.stream.listen(out.add);
    out.onCancel = sub.cancel;
  });

  @override
  Stream<UserPlatform?> idTokenChanges() => Stream.multi((out) {
    out.add(currentUser);
    final sub = phone._tokenChanges.stream.listen(out.add);
    out.onCancel = sub.cancel;
  });

  UserCredentialPlatform _signIn(FakeAccount account) {
    account.signedInLongAgo = false;
    phone._setAccount(account);
    return _Credential(this, _User(phone, account));
  }

  @override
  Future<UserCredentialPlatform> createUserWithEmailAndPassword(
    String email,
    String password,
  ) async {
    _needsNetwork();
    if (phone.server.accounts.values.any((a) => a.email == email)) {
      throw FirebaseAuthException(code: 'email-already-in-use');
    }
    final account = FakeAccount(
      uid: 'uid${phone.server.accounts.length + 1}',
      email: email,
      password: password,
      providers: ['password'],
    );
    phone.server.accounts[account.uid] = account;
    return _signIn(account);
  }

  @override
  Future<UserCredentialPlatform> signInWithEmailAndPassword(
    String email,
    String password,
  ) async {
    _needsNetwork();
    final account = phone.server.accounts.values
        .where((a) => a.email == email && a.password == password)
        .firstOrNull;
    if (account == null) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    return _signIn(account);
  }

  @override
  Future<UserCredentialPlatform> signInWithCredential(
    AuthCredential credential,
  ) async {
    _needsNetwork();
    final known = phone.server.accounts.values
        .where((a) => a.providers.contains(credential.providerId))
        .firstOrNull;
    if (known != null) return _signIn(known);
    final account = FakeAccount(
      uid: 'uid${phone.server.accounts.length + 1}',
      email: 'x7k2@${credential.providerId}',
      providers: [credential.providerId],
    );
    phone.server.accounts[account.uid] = account;
    return _signIn(account);
  }

  @override
  Future<void> revokeTokenWithAuthorizationCode(
    String authorizationCode,
  ) async => phone.account!.appleTokenRevoked = true;

  @override
  Future<void> signOut() async => phone._setAccount(null);

  void _needsNetwork() {
    if (phone.isOnline) return;
    throw FirebaseAuthException(code: 'network-request-failed');
  }
}

class _Credential extends UserCredentialPlatform {
  _Credential(FirebaseAuthPlatform auth, UserPlatform user)
    : super(auth: auth, user: user);
}

class _NoMultiFactor extends MultiFactorPlatform {
  _NoMultiFactor(super.auth);
}

class _User extends UserPlatform {
  _User(this.phone, this.account)
    : super(
        _Auth(phone.app, phone),
        _NoMultiFactor(_Auth(phone.app, phone)),
        PigeonUserDetails(
          userInfo: PigeonUserInfo(
            uid: account.uid,
            email: account.email,
            displayName: account.name,
            isAnonymous: false,
            isEmailVerified: false,
          ),
          providerData: const [],
        ),
      );

  final FakePhoneCloud phone;
  final FakeAccount account;

  @override
  List<UserInfo> get providerData => [
    for (final id in account.providers)
      UserInfo.fromJson({
        'providerId': id,
        'uid': account.email,
        'email': account.email,
        'isAnonymous': false,
        'isEmailVerified': false,
      }),
  ];

  @override
  Future<UserCredentialPlatform> reauthenticateWithCredential(
    AuthCredential credential,
  ) async {
    final isRight = switch (credential) {
      EmailAuthCredential(:final password) => password == account.password,
      _ => account.providers.contains(credential.providerId),
    };
    if (!isRight) throw FirebaseAuthException(code: 'wrong-password');
    account.signedInLongAgo = false;
    return _Credential(auth, this);
  }

  @override
  Future<void> updateProfile(Map<String, String?> profile) async {
    // Di HP, kabar "sudah masuk" selalu datang lebih dulu daripada jawaban
    // server untuk perubahan nama.
    await Future<void>.delayed(const Duration(milliseconds: 5));
    account.name = profile['displayName'] ?? account.name;
  }

  @override
  Future<void> sendEmailVerification(ActionCodeSettings? settings) async {}

  @override
  Future<void> delete() async {
    if (account.signedInLongAgo) {
      throw FirebaseAuthException(code: 'requires-recent-login');
    }
    phone.server.accounts.remove(account.uid);
    phone._setAccount(null);
  }
}
