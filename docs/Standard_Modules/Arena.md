# `arena` — bump-pointer arena

`Arena` cấp phát theo vùng (chunk) và **sở hữu mọi chunk** nó lấy từ runtime. Không có
giải phóng từng object: `arena_reset` tua lại từng chunk để dùng lại byte,
`arena_free_all` trả toàn bộ chunk cho allocator runtime.

```vyn
import arena;

struct Node { int32 value; }

int32 main() {
    Arena a;
    ArenaAlloc<Node> nodes;
    Node* n = nodes.arena_alloc(a);
    unsafe { n->value = 42; }
    a.arena_free_all();
    return 0;
}
```

## `struct Arena`

| Method | Chữ ký | Ý nghĩa |
| :--- | :--- | :--- |
| `alloc_bytes` | `uint64 alloc_bytes(int64 n)` | Cấp `n` byte (làm tròn 16), trả địa chỉ dạng số nguyên; 0 nếu `n <= 0` hoặc hết bộ nhớ. Không di chuyển con trỏ cũ. |
| `arena_free_all` | `void arena_free_all()` | Trả mọi chunk cho runtime và reset arena về rỗng. |
| `arena_reset` | `void arena_reset()` | Tua lại từng chunk tại chỗ để cấp phát lại; arena vẫn giữ chunk. |
| `free_all` | `void free_all()` | Alias của `arena_free_all`. |
| `reset` | `void reset()` | Alias của `arena_reset`. |

Trường `head_` (`uint64`) là địa chỉ chunk đầu, chi tiết nội bộ — không sửa tay.

## `template <typename T> struct ArenaAlloc`

View không trạng thái trên một `Arena`: arena được truyền qua tham số mỗi lần gọi.

| Method | Chữ ký | Ý nghĩa |
| :--- | :--- | :--- |
| `arena_alloc` | `T* arena_alloc(Arena& a)` | Cấp một `T` trong `a`, trả con trỏ. |
| `arena_alloc_array` | `T* arena_alloc_array(Arena& a, int64 n)` | Cấp mảng `n` phần tử `T`; `n <= 0` trả 0. |

## Lưu ý

- Gọi `arena_free_all`/`arena_reset` **không cần** `unsafe`; nhưng địa chỉ/con trỏ
  trả về là thô — ghi/đọc qua nó thuộc `unsafe` của bạn.
- Sau `arena_reset`/`arena_free_all`, mọi con trỏ cũ **không còn hợp lệ**; arena không
  theo dõi để ngăn use-after-reset.
- Chunk tối thiểu 64 KiB, mỗi chunk có header 32 byte, mọi địa chỉ trả về căn 16 byte.
- Không có `extern "C"` mới hay ký hiệu `__vyn_*` mới: arena chỉ dùng `alloc::Alloc`.
- Không dùng `ArenaAlloc<T>` với kiểu cần destructor: arena không gọi destructor.
