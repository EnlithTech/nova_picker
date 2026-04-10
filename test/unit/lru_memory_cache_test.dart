import 'package:flutter_test/flutter_test.dart';
import 'package:nova_picker/src/data/cache/lru_memory_cache.dart';

void main() {
  // ── Construction ─────────────────────────────────────────

  group('LruMemoryCache — construction', () {
    test('starts empty', () {
      final cache = LruMemoryCache<String, List<int>>(
        maxItems: 10,
        sizeOf: (v) => v.length,
      );
      expect(cache.isEmpty, isTrue);
      expect(cache.length, equals(0));
      expect(cache.currentBytes, equals(0));
    });

    test('asserts maxItems > 0', () {
      expect(
        () => LruMemoryCache<String, List<int>>(
          maxItems: 0,
          sizeOf: (v) => v.length,
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  // ── Get / Put ────────────────────────────────────────────

  group('LruMemoryCache — get / put', () {
    late LruMemoryCache<String, List<int>> cache;

    setUp(() {
      cache = LruMemoryCache<String, List<int>>(
        maxItems: 10,
        sizeOf: (v) => v.length,
      );
    });

    test('get returns null for missing key', () {
      expect(cache.get('missing'), isNull);
    });

    test('put then get returns the stored value', () {
      cache.put('k1', [1, 2, 3]);
      expect(cache.get('k1'), equals([1, 2, 3]));
    });

    test('put updates currentBytes', () {
      cache.put('k1', [1, 2, 3]);
      expect(cache.currentBytes, equals(3));
    });

    test('put multiple entries accumulates bytes', () {
      cache.put('k1', [1, 2]);
      cache.put('k2', [3, 4, 5]);
      expect(cache.currentBytes, equals(5));
      expect(cache.length, equals(2));
    });

    test('overwriting key updates byte count correctly', () {
      cache.put('k1', [1, 2, 3]); // 3 bytes
      cache.put('k1', [1, 2]); // 2 bytes — replaces
      expect(cache.currentBytes, equals(2));
      expect(cache.length, equals(1));
    });

    test('containsKey returns true for existing key', () {
      cache.put('k1', [1]);
      expect(cache.containsKey('k1'), isTrue);
    });

    test('containsKey returns false for missing key', () {
      expect(cache.containsKey('missing'), isFalse);
    });
  });

  // ── Remove ───────────────────────────────────────────────

  group('LruMemoryCache — remove', () {
    late LruMemoryCache<String, List<int>> cache;

    setUp(() {
      cache = LruMemoryCache<String, List<int>>(
        maxItems: 10,
        sizeOf: (v) => v.length,
      );
    });

    test('remove returns the stored value', () {
      cache.put('k1', [10, 20]);
      final result = cache.remove('k1');
      expect(result, equals([10, 20]));
    });

    test('remove decrements currentBytes', () {
      cache.put('k1', [1, 2, 3]);
      cache.remove('k1');
      expect(cache.currentBytes, equals(0));
    });

    test('remove on missing key returns null', () {
      expect(cache.remove('ghost'), isNull);
    });

    test('removed key is no longer accessible', () {
      cache.put('k1', [1]);
      cache.remove('k1');
      expect(cache.get('k1'), isNull);
      expect(cache.containsKey('k1'), isFalse);
    });
  });

  // ── Clear ────────────────────────────────────────────────

  group('LruMemoryCache — clear', () {
    test('clear removes all entries and resets bytes', () {
      final cache = LruMemoryCache<String, List<int>>(
        maxItems: 10,
        sizeOf: (v) => v.length,
      );
      cache.put('k1', [1, 2]);
      cache.put('k2', [3, 4, 5]);
      cache.clear();

      expect(cache.isEmpty, isTrue);
      expect(cache.currentBytes, equals(0));
      expect(cache.get('k1'), isNull);
      expect(cache.get('k2'), isNull);
    });
  });

  // ── Item count eviction ──────────────────────────────────

  group('LruMemoryCache — item count eviction', () {
    test('evicts LRU entry when maxItems exceeded', () {
      final cache = LruMemoryCache<String, List<int>>(
        maxItems: 3,
        sizeOf: (v) => v.length,
      );

      cache.put('a', [1]);
      cache.put('b', [2]);
      cache.put('c', [3]);
      cache.put('d', [4]); // should evict 'a' (LRU)

      expect(cache.length, equals(3));
      expect(cache.get('a'), isNull);
      expect(cache.get('b'), isNotNull);
      expect(cache.get('c'), isNotNull);
      expect(cache.get('d'), isNotNull);
    });

    test('accessing an entry promotes it to MRU', () {
      final cache = LruMemoryCache<String, List<int>>(
        maxItems: 3,
        sizeOf: (v) => v.length,
      );

      cache.put('a', [1]);
      cache.put('b', [2]);
      cache.put('c', [3]);

      // Access 'a' — it is now MRU; 'b' becomes LRU
      cache.get('a');

      cache.put('d', [4]); // should evict 'b'

      expect(cache.get('a'), isNotNull);
      expect(cache.get('b'), isNull);
      expect(cache.get('c'), isNotNull);
      expect(cache.get('d'), isNotNull);
    });

    test('never exceeds maxItems', () {
      final cache = LruMemoryCache<String, List<int>>(
        maxItems: 5,
        sizeOf: (v) => v.length,
      );

      for (int i = 0; i < 20; i++) {
        cache.put('key_$i', [i]);
      }

      expect(cache.length, lessThanOrEqualTo(5));
    });
  });

  // ── Byte capacity eviction ───────────────────────────────

  group('LruMemoryCache — byte capacity eviction', () {
    test('evicts LRU entries when maxBytes exceeded', () {
      final cache = LruMemoryCache<String, List<int>>(
        maxItems: 100,
        maxBytes: 10,
        sizeOf: (v) => v.length,
      );

      cache.put('a', [1, 2, 3, 4, 5]); // 5 bytes
      cache.put('b', [6, 7, 8, 9, 10]); // 5 bytes → total 10

      // Adding 3 more bytes forces eviction of 'a'
      cache.put('c', [1, 2, 3]); // 3 bytes → would be 13, evict 'a'

      expect(cache.currentBytes, lessThanOrEqualTo(10));
      expect(cache.get('a'), isNull);
      expect(cache.get('b'), isNotNull);
      expect(cache.get('c'), isNotNull);
    });

    test('currentBytes never exceeds maxBytes after inserts', () {
      final cache = LruMemoryCache<String, List<int>>(
        maxItems: 100,
        maxBytes: 20,
        sizeOf: (v) => v.length,
      );

      for (int i = 0; i < 10; i++) {
        cache.put('key_$i', List.filled(5, i)); // 5 bytes each
      }

      expect(cache.currentBytes, lessThanOrEqualTo(20));
    });

    test('null maxBytes imposes no byte limit', () {
      final cache = LruMemoryCache<String, List<int>>(
        maxItems: 1000,
        sizeOf: (v) => v.length,
      );

      for (int i = 0; i < 100; i++) {
        cache.put('key_$i', List.filled(100, i)); // 100 bytes each
      }

      expect(cache.length, equals(100));
      expect(cache.currentBytes, equals(10000));
    });
  });

  // ── Keys order ───────────────────────────────────────────

  group('LruMemoryCache — keys order', () {
    test('keys are in LRU order (oldest first)', () {
      final cache = LruMemoryCache<String, List<int>>(
        maxItems: 5,
        sizeOf: (v) => v.length,
      );

      cache.put('a', [1]);
      cache.put('b', [2]);
      cache.put('c', [3]);

      final keys = cache.keys;
      expect(keys.first, equals('a')); // oldest = LRU
      expect(keys.last, equals('c')); // newest = MRU
    });

    test('get promotes key to MRU position', () {
      final cache = LruMemoryCache<String, List<int>>(
        maxItems: 5,
        sizeOf: (v) => v.length,
      );

      cache.put('a', [1]);
      cache.put('b', [2]);
      cache.put('c', [3]);

      cache.get('a'); // promote 'a' to MRU

      final keys = cache.keys;
      expect(keys.last, equals('a'));
      expect(keys.first, equals('b'));
    });
  });

  // ── ThumbnailMemoryCache ─────────────────────────────────

  group('ThumbnailMemoryCache', () {
    test('is pre-configured with maxItems 200', () {
      final cache = ThumbnailMemoryCache();
      expect(cache.maxItems, equals(200));
    });

    test('is pre-configured with 50 MB maxBytes', () {
      final cache = ThumbnailMemoryCache();
      expect(cache.maxBytes, equals(50 * 1024 * 1024));
    });

    test('stores and retrieves thumbnail bytes', () {
      final cache = ThumbnailMemoryCache();
      final bytes = List.generate(1024, (i) => i % 256);
      cache.put('asset_1_200x200', bytes);
      expect(cache.get('asset_1_200x200'), equals(bytes));
    });

    test('sizeOf correctly measures byte length', () {
      final cache = ThumbnailMemoryCache();
      cache.put('k', [0xFF, 0xD8, 0xFF]); // 3 bytes
      expect(cache.currentBytes, equals(3));
    });
  });
}
