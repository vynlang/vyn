# vyn::hash_map\<K, V\> & vyn::hash_set\<T\>

Bảng băm (hash table) — ánh xạ key→value và tập hợp không trùng.

```vyn
import vyn.hash_map;
import vyn.hash_set;
```

---

## vyn::hash_map\<K, V\>

### 1. Tạo hash_map

```vyn
import vyn.hash_map;

vyn::hash_map<vyn::string, int32> ages;                      // Empty
vyn::hash_map<vyn::string, int32> ages2 = {
    {"Alice", 30},
    {"Bob", 25}
};
```

---

### 2. Thêm / truy cập / xóa

```vyn
vyn::hash_map<vyn::string, int32> m;

// Thêm
m.insert("Alice", 30);
m.insert("Bob", 25);

// Truy cập — trả reference (panic nếu key không có)
int32 age = m.get("Alice");        // V& — đọc/ghi
m.get("Alice") = 31;               // ghi qua V&
m["Alice"] = 31;                   // operator[] cũng trả V& (panic nếu thiếu key)
const vyn::hash_map<vyn::string, int32>& cm = m;
const int32& ro = cm.get("Alice"); // const V& (O5-D3, overload của get)
const int32& ro2 = cm["Alice"];    // const V& (O5-D3, overload của operator[])

// Xóa — không trả bool
m.remove("Bob");    // tombstone; gọi remove("Nobody") là no-op

// Kiểm tra & kích thước
bool has = m.contains("Alice");  // true
uint64 len = m.len();            // Số cặp key-value
```

> **O5:** `get`/`operator[]` trả `V&`, bản `const` trả `const V&` (O5-D3 overload
> cùng tên trên receiver const); lookup đi qua `find_slot(K) const -> long` nội
> bộ (chỉ số slot, không trả raw pointer). API
> `getOr`/`optional<V>`/`empty`/`clear`/`keys`/`values`/`iter` trong tài liệu cũ
> chưa có trong `std/hash_map.vyn`. Key phải là kiểu so sánh theo byte
> (`int32`/`int64`/`uint64`...), hash = `key % cap`.

---

### 4. Iteration

```vyn
vyn::hash_map<vyn::string, int32> scores = {
    {"Alice", 95},
    {"Bob", 87}
};

// Iterate qua key-value pairs
for (const auto& [key, value] : scores) {
    io::println("{}: {}", key, value);
}

// Iterate chỉ keys
for (const vyn::string& k : scores.keys()) {
    io::println(k);
}

// Iterate chỉ values
for (const int32& v : scores.values()) {
    io::println(v);
}
```

---

### 5. Tất cả methods

| Method | Signature | Mô tả |
|--------|-----------|-------|
| `insert(key, val)` | `void insert(K key, V val)` | Thêm hoặc ghi đè |
| `get(key)` | `V& get(K key)` | Truy cập/ghi (panic nếu key không có) |
| `get(key)` const | `const V& get(K key) const` | Truy cập read-only (O5-D3, overload của `get`) |
| `operator[]` | `V& operator[](K key)` | Truy cập/ghi (panic nếu key không có) |
| `operator[]` const | `const V& operator[](K key) const` | Truy cập read-only (O5-D3, overload của `operator[]`) |
| `contains(key)` | `bool contains(K key) const` | Có key? |
| `remove(key)` | `void remove(K key)` | Xóa (đánh tombstone), no-op nếu không có |
| `len()` | `uint64 len()` | Số phần tử |

Nội bộ: `hashKey(K) const`, `rehash()`, `find_slot(K) const -> long` (chỉ số slot hoặc -1).

---

### 6. Key requirements

Kiểu `K` phải triển khai:
- `operator==(const K&, const K&)` — so sánh bằng
- `hash(const K&) -> size` — hàm băm

Tất cả built-in types (`int32`, `vyn::string`,...) đã triển khai sẵn.

Cho custom type:

```vyn
struct Point {
    int32 x;
    int32 y;

    bool operator==(const Point& other) const {
        return this.x == other.x && this.y == other.y;
    }
};

// Triển khai hash cho Point
size hash(const Point& p) {
    return hash(p.x) ^ (hash(p.y) << 1);
}

vyn::hash_map<Point, vyn::string> labels;
labels.insert({1, 2}, "origin-ish");
```

---

## vyn::hash_set\<T\>

### 7. Tạo hash_set

```vyn
import vyn.hash_set;

vyn::hash_set<int32> s;
vyn::hash_set<int32> s2 = {1, 2, 3, 4, 5};
```

---

### 8. Thêm / xóa / kiểm tra

```vyn
vyn::hash_set<int32> s;

s.insert(10);
s.insert(20);
s.insert(10);  // Duplicate — không thêm

bool has = s.contains(10);  // true
bool removed = s.remove(20); // true
size len = s.len();          // 1
```

---

### 9. Set operations

```vyn
vyn::hash_set<int32> a = {1, 2, 3, 4};
vyn::hash_set<int32> b = {3, 4, 5, 6};

vyn::hash_set<int32> u = a.unionWith(b);        // {1, 2, 3, 4, 5, 6}
vyn::hash_set<int32> i = a.intersection(b);     // {3, 4}
vyn::hash_set<int32> d = a.difference(b);       // {1, 2}
bool sub = a.isSubsetOf(b);                      // false
```

---

### 10. Tất cả hash_set methods

| Method | Signature | Mô tả |
|--------|-----------|-------|
| `insert(val)` | `bool insert(T val)` | Thêm, trả true nếu mới |
| `contains(val)` | `bool contains(const T& val) const` | Có phần tử? |
| `remove(val)` | `bool remove(const T& val)` | Xóa, trả true nếu tồn tại |
| `len()` | `size len() const` | Số phần tử |
| `empty()` | `bool empty() const` | Rỗng? |
| `clear()` | `void clear()` | Xóa tất cả |
| `unionWith(other)` | `hash_set<T> unionWith(const hash_set<T>& other) const` | Hợp |
| `intersection(other)` | `hash_set<T> intersection(const hash_set<T>& other) const` | Giao |
| `difference(other)` | `hash_set<T> difference(const hash_set<T>& other) const` | Hiệu |
| `isSubsetOf(other)` | `bool isSubsetOf(const hash_set<T>& other) const` | Tập con? |
| `iter()` | `Iterator<T> iter() const` | Iterator |

---

### 11. Ownership & RAII

Cả `hash_map` và `hash_set`:
- **Copy**: Deep copy (copy tất cả entries)
- **Move**: Transfer ownership (move internal table)
- **RAII**: Destructor gọi `~K()`, `~V()` / `~T()` cho mỗi entry, rồi free table

---

### 12. So sánh với các ngôn ngữ khác

| Vyn | Rust | C++ | Go | Python |
|-----|------|-----|----|--------|
| `vyn::hash_map<K,V>` | `HashMap<K,V>` | `std::unordered_map<K,V>` | `map[K]V` | `dict` |
| `vyn::hash_set<T>` | `HashSet<T>` | `std::unordered_set<T>` | — | `set` |
| `get(k)` → `optional` | `.get(&k)` → `Option` | `.find(k)` → `iterator` | `v, ok := m[k]` | `m.get(k)` |
| `contains(k)` | `.contains(&k)` | `.contains(k)` (C++20) | `_, ok := m[k]` | `k in m` |
