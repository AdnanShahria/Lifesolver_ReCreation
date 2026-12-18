import 'package:flutter_test/flutter_test.dart';
import 'package:lifesolver/_core/offline/offline_store.dart';
import 'package:lifesolver/_core/offline/sync_engine.dart';
import 'package:lifesolver/_core/ota_updater.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await OfflineStore.clearAll();
  });

  test('OfflineStore coalesces consecutive PUT updates to same endpoint', () async {
    await OfflineStore.enqueueOutboxOp(
      method: 'PUT',
      path: '/api/mind/notes/note-1',
      body: {'title': 'Draft 1', 'content': 'Hello'},
      domain: 'mind',
    );
    await OfflineStore.enqueueOutboxOp(
      method: 'PUT',
      path: '/api/mind/notes/note-1',
      body: {'content': 'Hello World', 'isPinned': true},
      domain: 'mind',
    );

    final outbox = await OfflineStore.loadOutbox();
    expect(outbox.length, 1);
    expect(outbox.first.body['title'], 'Draft 1');
    expect(outbox.first.body['content'], 'Hello World');
    expect(outbox.first.body['isPinned'], true);
  });

  test('OfflineStore patches cached GET task list across offline create & update', () async {
    final cacheKey = OfflineStore.buildCacheKey(
      '/api/planner/tasks',
      {'dueDate': 'today', 'limit': 200},
    );
    await OfflineStore.saveReadCache(cacheKey, {
      'ok': true,
      'data': {'tasks': <dynamic>[], 'total': 0},
    }, etag: 'W/"1"');

    final createEnv = OfflineStore.buildOptimisticEnvelope(
      method: 'POST',
      path: '/api/planner/tasks',
      body: {'title': 'Buy groceries', 'priority': 'high'},
      tempId: 'offline_101',
    );
    await OfflineStore.applyOptimisticCachePatch(
      method: 'POST',
      path: '/api/planner/tasks',
      optimisticEnvelope: createEnv,
    );

    final cachedAfterCreate = await OfflineStore.loadReadCache(cacheKey);
    final tasks1 = (cachedAfterCreate?.envelope['data']['tasks'] as List);
    expect(tasks1.length, 1);
    expect(tasks1.first['id'], 'offline_101');
    expect(tasks1.first['title'], 'Buy groceries');

    final patchEnv = OfflineStore.buildOptimisticEnvelope(
      method: 'PATCH',
      path: '/api/planner/tasks/offline_101/status',
      body: {'completed': true},
      tempId: 'updated',
    );
    await OfflineStore.applyOptimisticCachePatch(
      method: 'PATCH',
      path: '/api/planner/tasks/offline_101/status',
      optimisticEnvelope: patchEnv,
    );

    final cachedAfterPatch = await OfflineStore.loadReadCache(cacheKey);
    final tasks2 = (cachedAfterPatch?.envelope['data']['tasks'] as List);
    expect(tasks2.first['completed'], true);
    expect(tasks2.first['status'], 'done');
  });

  test('SyncEngine filters syncable vs direct endpoints accurately', () {
    expect(SyncEngine.isSyncableMutation('POST', '/api/planner/tasks', {'title': 'A'}), isTrue);
    expect(SyncEngine.isSyncableMutation('PUT', '/api/mind/notes/1', {'title': 'B'}), isTrue);
    expect(SyncEngine.isSyncableMutation('POST', '/api/finance/transactions', {'amount': 10}), isTrue);
    expect(SyncEngine.isSyncableMutation('POST', '/api/sync/batch', {'operations': []}), isFalse);
    expect(SyncEngine.isSyncableMutation('POST', '/api/mind/notes/1/summarize', {}), isFalse);
    expect(SyncEngine.isSyncableMutation('POST', '/api/auth/login', {}), isFalse);
  });

  test('OfflineStore.ensureOwner wipes prior user cache & outbox on user switch', () async {
    await OfflineStore.ensureOwner('user-alpha');
    await OfflineStore.saveReadCache('/api/mind/notes?lite=1', {'ok': true, 'data': {'notes': []}});
    await OfflineStore.enqueueOutboxOp(
      method: 'POST',
      path: '/api/planner/tasks',
      body: {'title': 'Alpha private task'},
      domain: 'planner',
    );
    expect((await OfflineStore.loadOutbox()).length, 1);

    // Switching to another user without explicit logout must purge previous user data
    await OfflineStore.ensureOwner('user-beta');
    expect(await OfflineStore.loadReadCache('/api/mind/notes?lite=1'), isNull);
    expect(await OfflineStore.loadOutbox(), isEmpty);
  });

  test('SyncEngine.diffVersions detects only changed remote domains after baseline', () {
    final v1 = {
      'planner': '1',
      'mind': '1',
      'finance': '1',
      'profile': '1',
    };
    // Empty baseline -> no false invalidation on boot
    expect(SyncEngine.diffVersions({}, v1), isEmpty);
    // Identical versions -> zero invalidations
    expect(SyncEngine.diffVersions(v1, Map<String, String>.from(v1)), isEmpty);
    // Remote update on planner + finance -> invalidate only planner & finance
    final v2 = {
      'planner': 'abc-2',
      'mind': '1',
      'finance': 'xyz-9',
      'profile': '1',
    };
    expect(SyncEngine.diffVersions(v1, v2), equals({'planner', 'finance'}));
  });

  test('OtaUpdater.isUpdateAvailable detects both semver and build bumps', () {
    const installed = InstalledAppInfo(version: '3.2.0', build: 1);
    expect(
      OtaUpdater.isUpdateAvailable(
        local: installed,
        remoteVersion: '3.2.0',
        remoteBuild: 1,
      ),
      isFalse,
    );
    expect(
      OtaUpdater.isUpdateAvailable(
        local: installed,
        remoteVersion: '3.2.0',
        remoteBuild: 2,
      ),
      isTrue,
    );
    expect(
      OtaUpdater.isUpdateAvailable(
        local: installed,
        remoteVersion: '3.2.1',
        remoteBuild: 1,
      ),
      isTrue,
    );
  });
}
