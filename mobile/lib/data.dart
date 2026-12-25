import 'dart:async';
import 'dart:convert';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import 'tsd.dart';
import 'wag5.dart';

class ApiFailure implements Exception {
  const ApiFailure(this.status, this.code);
  final int status;
  final String code;
}

class Account {
  const Account(this.id, this.email, this.name, this.cmsId);

  factory Account.fromJson(Map<String, dynamic> data) => Account(
    data['id'] as String,
    data['email'] as String,
    data['name'] as String,
    data['cmsId'] as String,
  );

  final String id, email, name, cmsId;

  Map<String, String> toJson() => {
    'id': id,
    'email': email,
    'name': name,
    'cmsId': cmsId,
  };
}

class Session {
  const Session(this.account, this.token, this.expiresAt);

  factory Session.fromJson(Map<String, dynamic> data) => Session(
    Account.fromJson(data['user'] as Map<String, dynamic>),
    data['token'] as String,
    data['expiresAt'] == null
        ? DateTime.now().add(const Duration(days: 30))
        : DateTime.parse(data['expiresAt'] as String),
  );

  final Account account;
  final String token;
  final DateTime expiresAt;

  bool get expired => !expiresAt.isAfter(DateTime.now());

  Map<String, dynamic> toJson() => {
    'user': account.toJson(),
    'token': token,
    'expiresAt': expiresAt.toIso8601String(),
  };
}

class AppApi {
  static const _configured = String.fromEnvironment('API_BASE_URL');
  final _client = http.Client();

  Uri _uri(String route) {
    final base = _configured.isNotEmpty
        ? _configured
        : (kDebugMode
              ? 'http://127.0.0.1:8100'
              : 'https://locotsd.shikshaksaathi.in');
    final url = Uri.tryParse(base);
    if (url == null ||
        !url.hasAuthority ||
        (!kDebugMode && url.scheme != 'https')) {
      throw const ApiFailure(0, 'api_not_configured');
    }
    return url.resolve(route);
  }

  Future<http.Response> _send(
    String method,
    String route, {
    String? token,
    String? ifNoneMatch,
    Map<String, String>? body,
  }) async {
    final request = http.Request(method, _uri(route));
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (ifNoneMatch != null) request.headers['If-None-Match'] = ifNoneMatch;
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 25));
    if (response.statusCode >= 400) {
      String code = 'network_error';
      try {
        code =
            (jsonDecode(utf8.decode(response.bodyBytes))
                    as Map<String, dynamic>)['error']
                as String;
      } catch (_) {
        // A proxy can return plain text or HTML for connection failures.
      }
      throw ApiFailure(response.statusCode, code);
    }
    return response;
  }

  Map<String, dynamic> _json(http.Response response) =>
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

  Future<Session> signIn(String email, String password) async =>
      Session.fromJson(
        _json(
          await _send(
            'POST',
            '/api/auth/login',
            body: {'email': email, 'password': password},
          ),
        ),
      );

  Future<Account> profile(String token, String name, String cmsId) async =>
      Account.fromJson(
        _json(
              await _send(
                'PATCH',
                '/api/auth/profile',
                token: token,
                body: {'name': name, 'cmsId': cmsId},
              ),
            )['user']
            as Map<String, dynamic>,
      );

  Future<void> logout(String token) =>
      _send('POST', '/api/auth/logout', token: token);

  Future<Map<String, dynamic>?> snapshot(String token, int revision) async {
    final response = await _send(
      'GET',
      '/api/tsd/snapshot?since=$revision',
      token: token,
    );
    return response.statusCode == 304
        ? null
        : compute(_decodeSnapshot, response.bodyBytes);
  }

  Future<Uint8List> media(String token, String id) async =>
      (await _send('GET', '/api/tsd/media/$id', token: token)).bodyBytes;

  Future<({Uint8List bytes, String? etag})?> wag5(
    String token,
    String? etag,
  ) async {
    final response = await _send(
      'GET',
      '/api/tsd/books/wag5',
      token: token,
      ifNoneMatch: etag,
    );
    if (response.statusCode == 304) return null;
    return (bytes: response.bodyBytes, etag: response.headers['etag']);
  }

  static Map<String, dynamic> _decodeSnapshot(Uint8List bytes) =>
      jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;

  void close() => _client.close();
}

class LocalSession {
  static const _storage = FlutterSecureStorage();
  static const _key = 'tsd.session';

  Future<Session?> load() async {
    final data = await _storage.read(key: _key);
    if (data == null) return null;
    try {
      final session = Session.fromJson(
        jsonDecode(data) as Map<String, dynamic>,
      );
      if (!session.expired) return session;
    } on FormatException {
      // Older or invalid persisted data requires a fresh sign-in.
    } on TypeError {
      // The stored account schema is invalid.
    }
    await clear();
    return null;
  }

  Future<void> save(Session session) =>
      _storage.write(key: _key, value: jsonEncode(session));
  Future<void> clear() => _storage.delete(key: _key);
}

class TsdRepository {
  static const _guides = [
    'assets/mcb/',
    'assets/traffic/',
    'assets/conventional/',
  ];
  String? _bundledImage(Set<String> assets, String id) {
    for (final dir in _guides) {
      final file = '$dir$id.jpg';
      if (assets.contains(file)) return file;
    }
    return null;
  }

  TsdRepository(this.api);

  final AppApi api;
  late final _assets = AssetManifest.loadFromAssetBundle(rootBundle).then(
    (manifest) => manifest
        .listAssets()
        .where((name) => _guides.any(name.startsWith))
        .toSet(),
  );
  Future<Database>? _database;
  Future<Database> get _db => _database ??= _open();

  Future<Database> _open() async => openDatabase(
    path.join(await getDatabasesPath(), 'tsd.sqlite'),
    version: 2,
    onCreate: (db, version) async {
      await db.execute(
        'CREATE TABLE catalog_meta (id INTEGER PRIMARY KEY, revision INTEGER NOT NULL)',
      );
      await db.execute(
        'CREATE TABLE entries (id TEXT PRIMARY KEY, value TEXT NOT NULL)',
      );
      await db.execute(
        'CREATE TABLE media (id TEXT PRIMARY KEY, bytes BLOB NOT NULL)',
      );
      await _createBookCache(db);
    },
    onUpgrade: (db, oldVersion, _) async {
      if (oldVersion < 2) await _createBookCache(db);
    },
  );

  static Future<void> _createBookCache(Database db) => db.execute(
    'CREATE TABLE wag5_cache (part INTEGER PRIMARY KEY, value BLOB NOT NULL, etag TEXT)',
  );

  Future<Wag5Book?> cachedWag5() async {
    final parts = await (await _db).query(
      'wag5_cache',
      columns: ['value'],
      orderBy: 'part',
    );
    if (parts.isEmpty) return null;
    final bytes = BytesBuilder(copy: false);
    for (final part in parts) {
      bytes.add(part['value'] as Uint8List);
    }
    return compute(_decodeWag5, bytes.takeBytes());
  }

  Future<Wag5Book?> syncWag5(String token, {required bool hasBook}) async {
    final db = await _db;
    final current = hasBook
        ? await db.query('wag5_cache', columns: ['etag'], where: 'part = 0')
        : const <Map<String, Object?>>[];
    final response = await api.wag5(
      token,
      current.firstOrNull?['etag'] as String?,
    );
    if (response == null) return null;

    final book = await compute(_decodeWag5, response.bytes);
    // Keep each SQLite row below Android's cursor window capacity.
    const chunkSize = 256 * 1024;
    final batch = db.batch();
    batch.delete('wag5_cache');
    for (var start = 0; start < response.bytes.length; start += chunkSize) {
      final end = (start + chunkSize).clamp(0, response.bytes.length);
      batch.insert('wag5_cache', {
        'part': start ~/ chunkSize,
        'value': Uint8List.sublistView(response.bytes, start, end),
        if (start == 0) 'etag': response.etag,
      });
    }
    await batch.commit(noResult: true);
    return book;
  }

  static Wag5Book _decodeWag5(Uint8List bytes) {
    final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
    return Wag5Book.fromJson(envelope['book'] as Map<String, Object?>);
  }

  Future<({List<TsdEntry> entries, TsdSearch search})> catalog() async {
    final rows = await (await _db).query('entries', columns: ['id', 'value']);
    return withBundledGuide(rows);
  }

  // SQLite is authoritative after a sync. An older catalog can still use
  // the private release bundle without duplicating the guide in search.
  Future<({List<TsdEntry> entries, TsdSearch search})> withBundledGuide(
    List<Map<String, Object?>> rows,
  ) async {
    final bundled = <dynamic>[];
    for (final file in (await _assets).where(
      (path) => path.endsWith('/entries.json'),
    )) {
      bundled.addAll(jsonDecode(await rootBundle.loadString(file)) as List);
    }
    final ids = rows.map((row) => row['id']).toSet();
    return compute(_decodeEntries, [
      ...rows,
      for (final entry in bundled)
        if (!ids.contains(entry['id'])) {'value': jsonEncode(entry)},
    ]);
  }

  static ({List<TsdEntry> entries, TsdSearch search}) _decodeEntries(
    List<Map<String, Object?>> rows,
  ) {
    final entries = rows
        .map(
          (row) => TsdEntry.fromJson(
            jsonDecode(row['value']! as String) as Map<String, dynamic>,
          ),
        )
        .toList(growable: false);
    return (entries: entries, search: TsdSearch(entries));
  }

  Future<Uint8List?> media(String id, {String? token}) async {
    final assets = await _assets;
    final file = _bundledImage(assets, id);
    if (file != null) {
      final data = await rootBundle.load(file);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    }
    final db = await _db;
    final rows = await db.query(
      'media',
      columns: ['bytes'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isNotEmpty) return rows.first['bytes'] as Uint8List;
    return token == null ? null : _downloadImage(db, token, id);
  }

  Future<Uint8List> _downloadImage(Database db, String token, String id) async {
    final bytes = await api.media(token, id);
    await db.insert('media', {
      'id': id,
      'bytes': bytes,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    return bytes;
  }

  Future<Set<String>> _cachedMediaIds(Database db) async => (await db.query(
    'media',
    columns: ['id'],
  )).map((row) => row['id'] as String).toSet();

  Future<void> downloadBookMedia(
    String token,
    Set<String> ids,
    void Function(int complete) onProgress,
  ) async {
    final db = await _db;
    final existing = await _cachedMediaIds(db);
    final missing = ids.difference(existing);
    var complete = ids.length - missing.length;
    onProgress(complete);
    await _downloadMissing(db, token, missing, () => onProgress(++complete));
  }

  Future<void> _downloadMissing(
    Database db,
    String token,
    Iterable<String> ids, [
    void Function()? onImage,
  ]) async {
    final missing = ids.iterator;
    await Future.wait(
      List.generate(6, (_) async {
        while (missing.moveNext()) {
          await _downloadImage(db, token, missing.current);
          onImage?.call();
        }
      }),
    );
  }

  Future<bool> sync(String token) async {
    final db = await _db;
    final meta = await db.query(
      'catalog_meta',
      columns: ['revision'],
      limit: 1,
    );
    final revision = meta.isEmpty ? -1 : meta.first['revision']! as int;
    final snapshot = await api.snapshot(token, revision);
    if (snapshot == null) return false;

    final mediaIds = (snapshot['media'] as List<dynamic>)
        .cast<String>()
        .toSet();
    final localMedia = await _cachedMediaIds(db);
    final assets = await _assets;
    final entries = (snapshot['entries'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final standardMedia = <String>{};
    // Archive scans live in MySQL for editors, not in the offline reading set.
    for (final data in entries) {
      final entry = TsdEntry.fromJson(data);
      if (entry.illustratedBook?.downloadsOnDemand != true) {
        standardMedia.addAll(entry.imageIds);
      }
    }
    await _downloadMissing(
      db,
      token,
      standardMedia
          .intersection(mediaIds)
          .difference(localMedia)
          .where((id) => _bundledImage(assets, id) == null),
    );

    await db.transaction((transaction) async {
      final batch = transaction.batch();
      batch.delete('entries');
      for (final entry in entries) {
        batch.insert('entries', {
          'id': entry['id'],
          'value': jsonEncode(entry),
        });
      }
      for (final oldId in localMedia.difference(mediaIds)) {
        batch.delete('media', where: 'id = ?', whereArgs: [oldId]);
      }
      batch.insert('catalog_meta', {
        'id': 1,
        'revision': snapshot['revision'],
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await batch.commit(noResult: true);
    });
    return true;
  }

  Future<void> close() async => (await _database)?.close();
}
