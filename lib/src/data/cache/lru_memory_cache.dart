import 'dart:collection';

/// A pure-Dart LRU memory cache with both item count and byte
/// capacity limits.
///
/// Entries are evicted in least-recently-used order when either
/// [maxItems] or [maxBytes] is exceeded.
///
/// This implementation is not thread-safe. All access must occur
/// on the same isolate (the main Flutter isolate).
///
/// Type parameter [V] is the value type. The caller supplies a
/// [sizeOf] function so the cache can track byte usage for any
/// value type — typically `List<int>` for thumbnail bytes.
class LruMemoryCache<K, V> {
  /// Maximum number of entries before LRU eviction begins.
  final int maxItems;

  /// Maximum total byte size before LRU eviction begins.
  /// `null` means no byte limit.
  final int? maxBytes;

  /// Returns the byte size of [value].
  /// Used to track [currentBytes].
  final int Function(V value) sizeOf;

  /// Access-ordered map: iteration order is insertion order,
  /// but we manually move accessed entries to the end so the
  /// front is always the LRU entry.
  final LinkedHashMap<K, _CacheEntry<V>> _map =
      LinkedHashMap<K, _CacheEntry<V>>();

  int _currentBytes = 0;

  LruMemoryCache({
    required this.maxItems,
    this.maxBytes,
    required this.sizeOf,
  }) : assert(maxItems > 0, 'maxItems must be > 0');

  // ─────────────────────────────────────────────────────────
  // Read
  // ─────────────────────────────────────────────────────────

  /// Returns the value for [key], or `null` if not cached.
  ///
  /// Marks [key] as most-recently-used on a hit.
  V? get(K key) {
    final _CacheEntry<V>? entry = _map[key];
    if (entry == null) return null;

    // Move to end (most recently used)
    _map.remove(key);
    _map[key] = entry;

    return entry.value;
  }

  /// Returns `true` if [key] is present in the cache.
  bool containsKey(K key) => _map.containsKey(key);

  // ─────────────────────────────────────────────────────────
  // Write
  // ─────────────────────────────────────────────────────────

  /// Inserts or updates the value for [key].
  ///
  /// If [key] already exists, the old value's bytes are removed
  /// from [currentBytes] before the new value is added.
  ///
  /// Evicts LRU entries until both [maxItems] and [maxBytes]
  /// constraints are satisfied.
  void put(K key, V value) {
    final int valueSize = sizeOf(value);

    // Remove existing entry for this key if present
    final _CacheEntry<V>? existing = _map.remove(key);
    if (existing != null) {
      _currentBytes -= existing.size;
    }

    // Add new entry at the end (most recently used)
    _map[key] = _CacheEntry(value: value, size: valueSize);
    _currentBytes += valueSize;

    // Evict until within limits
    _evictIfNeeded();
  }

  // ─────────────────────────────────────────────────────────
  // Remove
  // ─────────────────────────────────────────────────────────

  /// Removes the entry for [key] and returns its value,
  /// or `null` if not present.
  V? remove(K key) {
    final _CacheEntry<V>? entry = _map.remove(key);
    if (entry != null) {
      _currentBytes -= entry.size;
      return entry.value;
    }
    return null;
  }

  /// Removes all entries from the cache.
  void clear() {
    _map.clear();
    _currentBytes = 0;
  }

  // ─────────────────────────────────────────────────────────
  // Stats
  // ─────────────────────────────────────────────────────────

  /// The number of entries currently in the cache.
  int get length => _map.length;

  /// The total byte size of all cached values.
  int get currentBytes => _currentBytes;

  /// Whether the cache is empty.
  bool get isEmpty => _map.isEmpty;

  /// Whether the cache is non-empty.
  bool get isNotEmpty => _map.isNotEmpty;

  /// All keys currently in the cache in LRU order
  /// (index 0 = least recently used).
  List<K> get keys => _map.keys.toList();

  // ─────────────────────────────────────────────────────────
  // Eviction
  // ─────────────────────────────────────────────────────────

  void _evictIfNeeded() {
    while (_shouldEvict()) {
      _evictLru();
    }
  }

  bool _shouldEvict() {
    if (_map.length > maxItems) return true;
    if (maxBytes != null && _currentBytes > maxBytes!) return true;
    return false;
  }

  /// Removes the least recently used entry (first in map).
  void _evictLru() {
    if (_map.isEmpty) return;
    final K lruKey = _map.keys.first;
    final _CacheEntry<V>? entry = _map.remove(lruKey);
    if (entry != null) {
      _currentBytes -= entry.size;
    }
  }

  @override
  String toString() => 'LruMemoryCache('
      'items: ${_map.length}/$maxItems, '
      'bytes: $_currentBytes/${maxBytes ?? "∞"}'
      ')';
}

/// Internal cache entry wrapper.
class _CacheEntry<V> {
  final V value;
  final int size;

  const _CacheEntry({required this.value, required this.size});
}

/// A pre-configured [LruMemoryCache] for thumbnail bytes.
///
/// Capped at 200 items and 50 MB.
class ThumbnailMemoryCache extends LruMemoryCache<String, List<int>> {
  ThumbnailMemoryCache()
      : super(
          maxItems: 200,
          maxBytes: 50 * 1024 * 1024, // 50 MB
          sizeOf: (bytes) => bytes.length,
        );
}
