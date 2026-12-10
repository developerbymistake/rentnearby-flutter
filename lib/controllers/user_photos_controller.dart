import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart' show FormData;
import 'package:get/get.dart' hide FormData;

import '../config/error_messages.dart';
import '../config/user_photos_strings.dart';
import '../features/social/shared/social_me_controller.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../utils/app_toast.dart';
import '../utils/photo_upload/app_photo_pick.dart';
import '../utils/photo_upload/photo_check.dart';
import '../utils/photo_upload/photo_face_check.dart';
import 'auth_controller.dart';

class PhotoItem {
  const PhotoItem({this.id, this.url, this.localPath});
  final String? id;
  final String? url;
  final String? localPath;
  bool get isNew => localPath != null;
}

typedef PhotosFetcher = Future<List<PhotoItem>> Function();
typedef PhotosSender =
    Future<Map<String, dynamic>> Function(
      List<Map<String, String>> plan,
      Map<String, String> files,
      void Function(int sent, int total) onProgress,
    );

class UserPhotosController extends GetxController {
  UserPhotosController({
    PhotosFetcher? fetch,
    PhotosSender? send,
    bool Function()? verified,
    Future<bool> Function(String path)? lacksFace,
  }) : lacksFace = lacksFace ?? PhotoFaceCheck.lacksFace,
       _fetch = fetch ?? _get,
       _send = send ?? _put,
       _verified =
           verified ?? (() => SocialMeController.maybe?.faceVerified ?? false);

  static const int min = UserModel.minPhotos;
  static const int max = 3;
  static const String path = '/users/me/photos';

  final Future<bool> Function(String path) lacksFace;
  final PhotosFetcher _fetch;
  final PhotosSender _send;
  final bool Function() _verified;

  final items = <PhotoItem>[].obs;
  final loading = false.obs;
  final loadFailed = false.obs;
  final busy = false.obs;
  final failed = false.obs;
  final progress = 0.0.obs;
  final loaded = false.obs;

  /// Local files the server's photo check refused; they must be replaced or removed before the next save.
  final refused = <String>{}.obs;

  /// Picked files with no face found; like [refused] they are never sent.
  final noFace = <String>{}.obs;
  final checking = false.obs;
  int _checks = 0;

  List<PhotoItem> _orig = const [];
  String? failureLine;
  int _seq = 0;

  bool _picking = false;

  Future<T?> pickOnce<T>(Future<T?> Function() open) async {
    if (_picking) return null;
    _picking = true;
    try {
      return await open();
    } finally {
      _picking = false;
    }
  }

  /// The failure has its own message to show as a toast (not the generic line the footer already shows).
  bool get showFailureToast =>
      failed.value &&
      failureLine != null &&
      failureLine != UserPhotosStrings.uploadFailed;

  int get count => items.length;
  int get free => max - items.length;
  bool get ready => items.length >= min;
  bool isRefused(PhotoItem it) => it.localPath != null && refused.contains(it.localPath);
  bool get hasRefused => items.where(isRefused).isNotEmpty;

  /// Why this picked photo cannot be sent; null = it can.
  String? problemOf(PhotoItem it) {
    if (isRefused(it)) return PhotoCheck.rejected;
    return it.localPath != null && noFace.contains(it.localPath) ? PhotoFaceCheck.missing : null;
  }

  String? get problem {
    for (final it in items) {
      final line = problemOf(it);
      if (line != null) return line;
    }
    return null;
  }
  bool get canRemove => items.length > min;

  bool get changed {
    if (items.any((i) => i.isNew)) return true;
    if (items.length != _orig.length) return true;
    for (var i = 0; i < items.length; i++) {
      if (items[i].id != _orig[i].id) return true;
    }
    return false;
  }

  bool get canSave => !busy.value && !checking.value && ready && changed && problem == null;

  /// A verified user is warned when a new picture is added: it is checked against the verified face.
  bool get needsWarning =>
      _verified() && _orig.isNotEmpty && items.any((i) => i.isNew);

  int? get replacedSlot {
    if (items.length != _orig.length) return null;
    int? at;
    for (var i = 0; i < items.length; i++) {
      if (items[i].isNew) {
        if (at != null) return null;
        at = i;
      } else if (items[i].id != _orig[i].id) {
        return null;
      }
    }
    return at;
  }

  Future<void> load() async {
    if (busy.value) return;
    final my = ++_seq;
    loading.value = true;
    loadFailed.value = false;
    try {
      final list = await _fetch();
      if (my != _seq || isClosed) return;
      _dropLocals(items);
      _orig = List.unmodifiable(list);
      items.assignAll(list);
      loaded.value = true;
      failed.value = false;
      refused.clear();
      noFace.clear();
    } catch (_) {
      if (my == _seq && !isClosed) loadFailed.value = true;
    } finally {
      if (my == _seq && !isClosed) loading.value = false;
    }
  }

  Future<({List<String> keep, bool duplicate})> screen(
    List<String> paths, {
    int? except,
    bool? faceMissing,
  }) async {
    final others = <String>[
      for (var k = 0; k < items.length; k++)
        if (k != except && items[k].localPath != null) items[k].localPath!,
    ];
    final keep = <String>[];
    var duplicate = false;
    for (final p in paths) {
      if (await _sameAsAny(p, others)) {
        duplicate = true;
        _dropPicked(p);
        continue;
      }
      keep.add(p);
      others.add(p);
    }
    // [faceMissing] is the answer the picker already has for a single replaced photo (taken before the crop).
    _checks++;
    checking.value = true;
    try {
      for (final p in keep) {
        if (faceMissing ?? await lacksFace(p)) {
          noFace.add(p);
        } else {
          noFace.remove(p);
        }
      }
    } finally {
      // A second pick can be looked at while the first one still is.
      checking.value = --_checks > 0;
    }
    return (keep: keep, duplicate: duplicate);
  }

  int add(List<String> paths) {
    if (busy.value) return 0;
    var taken = 0;
    for (final p in paths) {
      if (items.length >= max || items.any((it) => it.localPath == p)) {
        _dropPicked(p);
        continue;
      }
      items.add(PhotoItem(localPath: p));
      taken++;
    }
    if (taken > 0) failed.value = false;
    return taken;
  }

  void replaceAt(int i, String file) {
    final at = items.indexWhere((it) => it.localPath == file);
    if (busy.value || i < 0 || i >= items.length || (at >= 0 && at != i)) {
      _dropPicked(file);
      return;
    }
    _dropFile(items[i].localPath);
    items[i] = PhotoItem(localPath: file);
    failed.value = false;
  }

  static Future<bool> _sameAsAny(String path, List<String> others) async {
    for (final o in others) {
      if (await _sameBytes(path, o)) return true;
    }
    return false;
  }

  static Future<bool> _sameBytes(String a, String b) async {
    if (a == b) return true;
    RandomAccessFile? ra;
    RandomAccessFile? rb;
    try {
      final fa = File(a);
      final fb = File(b);
      var left = await fa.length();
      if (left != await fb.length()) return false;
      ra = await fa.open();
      rb = await fb.open();
      const chunk = 64 * 1024;
      while (left > 0) {
        final n = left < chunk ? left : chunk;
        final x = await ra.read(n);
        final y = await rb.read(n);
        if (x.length != y.length) return false;
        for (var j = 0; j < x.length; j++) {
          if (x[j] != y[j]) return false;
        }
        left -= n;
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      await ra?.close();
      await rb?.close();
    }
  }

  void _dropPicked(String path) {
    if (!items.any((it) => it.localPath == path)) _dropFile(path);
  }

  void makeMain(int i) {
    if (busy.value || i <= 0 || i >= items.length) return;
    final it = items.removeAt(i);
    items.insert(0, it);
    failed.value = false;
  }

  void removeAt(int i) {
    if (busy.value || i < 0 || i >= items.length) return;
    _dropFile(items[i].localPath);
    items.removeAt(i);
    failed.value = false;
  }

  Future<bool> save() async {
    if (busy.value || isClosed) return false;
    if (!ready || checking.value || problem != null) return false;
    if (!changed) return true;
    final plan = <Map<String, String>>[];
    final files = <String, String>{};
    for (final it in items) {
      final local = it.localPath;
      final id = it.id;
      if (local == null) {
        if (id == null) {
          await load();
          AppToast.error(UserPhotosStrings.changedOnOtherDevice);
          return false;
        }
        plan.add({'id': id});
      } else {
        if (!File(local).existsSync()) {
          removeAt(items.indexOf(it));
          AppToast.error(UserPhotosStrings.couldNotLoad);
          return false;
        }
        final key = 'new${files.length + 1}';
        files[key] = local;
        plan.add({'new': key});
      }
    }
    final auth = Get.find<AuthController>();
    final userId = auth.user.value?.id;
    final my = ++_seq;
    busy.value = true;
    failed.value = false;
    progress.value = 0;
    try {
      final res = await _send(plan, files, (sent, total) {
        if (my == _seq && total > 0)
          progress.value = (sent / total).clamp(0.0, 1.0);
      });
      if (my != _seq) return false;
      if (auth.user.value?.id != userId) {
        failureLine = UserPhotosStrings.uploadFailed;
        failed.value = true;
        return false;
      }
      final oldUrls = [for (final o in _orig) ?o.url];
      final data = res['data'];
      if (data is Map<String, dynamic>)
        auth.applyUser(UserModel.fromJson(data));
      SocialMeController.maybe?.refreshQuiet();
      progress.value = 1;
      await _reloadAfterSave(oldUrls);
      return true;
    } catch (e) {
      if (my != _seq) return false;
      final err = AppError.of(e);
      if (err.type == 'PhotoPlanInvalid') {
        busy.value = false;
        await load();
        AppToast.error(UserPhotosStrings.changedOnOtherDevice);
        return false;
      }
      if (err.type == PhotoCheck.rejectedType) {
        // Not a failure to retry: the same file would be refused again.
        final named = [for (final n in PhotoCheck.refusedNames(e)) ?files[n]];
        refused.addAll(named.isEmpty ? files.values : named);
        failureLine = PhotoCheck.rejected;
        return false;
      }
      failureLine = ErrorMessages.messageFor(
        e,
        fallback: UserPhotosStrings.uploadFailed,
      );
      failed.value = true;
      return false;
    } finally {
      if (my == _seq) busy.value = false;
    }
  }

  Future<void> _reloadAfterSave(List<String> oldUrls) async {
    try {
      final list = await _fetch();
      if (isClosed) return;
      final now = {for (final i in list) ?i.url};
      for (final u in oldUrls) {
        if (!now.contains(u)) _evict(u);
      }
      _dropLocals(items);
      _orig = List.unmodifiable(list);
      items.assignAll(list);
      loaded.value = true;
    } catch (_) {
      if (isClosed) return;
      _dropLocals(items);
      items.clear();
      _orig = const [];
      loaded.value = false;
      loadFailed.value = true;
    }
  }

  @override
  void onClose() {
    _seq++;
    _dropLocals(items);
    super.onClose();
  }

  static void _dropLocals(Iterable<PhotoItem> list) {
    for (final i in list) {
      _dropFile(i.localPath);
    }
  }

  static void _dropFile(String? p) {
    if (p == null) return;
    try {
      File(p).delete().catchError((_) => File(p));
    } catch (_) {}
  }

  static void _evict(String url) {
    try {
      CachedNetworkImage.evictFromCache(url).catchError((_) => false);
    } catch (_) {}
  }

  static Future<List<PhotoItem>> _get() async {
    final res = await ApiService.get(path);
    final raw = res['data'];
    if (raw is! List) throw const FormatException('no photos');
    return [
      for (final e in raw.whereType<Map>())
        if (e['id'] is String)
          PhotoItem(id: e['id'] as String, url: e['url'] as String?),
    ];
  }

  static Future<Map<String, dynamic>> _put(
    List<Map<String, String>> plan,
    Map<String, String> files,
    void Function(int, int) onProgress,
  ) async {
    final form = FormData.fromMap({
      'plan': jsonEncode(plan),
      for (final e in files.entries)
        e.key: await AppPhotoPick.multipart(e.value),
    });
    return ApiService.putFormData(path, form, onSendProgress: onProgress, receiveTimeout: PhotoCheck.photoSetTimeout(files.length));
  }
}
