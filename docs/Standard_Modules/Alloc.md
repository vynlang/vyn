# `alloc` — cấp phát byte mức thấp

Module `alloc` bọc allocator của runtime (`__vyn_alloc`/`__vyn_free`, trên libc
`malloc`/`free`). Đây là **lớp thấp nhất** của `std/`: code thông thường nên dùng
`arena`, `vector`, `string`, `unique_ptr` hoặc `hash_map`/`hash_set`.

```vyn
import alloc;

int32 main() {
    Alloc al;
    uint64 p = al.alloc_raw(64);   // byte thô, trả 0 nếu thất bại
    al.free_raw(p);
    return 0;
}
```

## API (`struct Alloc`)

`Alloc` không trạng thái (mọi instance giống nhau). Hai method đều an toàn khi gọi
từ code người dùng — phép ép kiểu/raw đã nằm trong `unsafe` bên trong module:

| Method | Chữ ký | Ý nghĩa |
| :--- | :--- | :--- |
| `alloc_raw` | `uint64 alloc_raw(uint64 n)` | Cấp `n` byte, trả địa chỉ dưới dạng số nguyên (0 nếu thất bại). |
| `free_raw` | `void free_raw(uint64 p)` | Trả bộ nhớ đã cấp; `p == 0` được bỏ qua (null-safe). |

Địa chỉ trả về là `uint64` vì subset Vyn chưa cho hàm có thân nhận/trả con trỏ thô;
khi cần dùng con trỏ, cast trong `unsafe` của bạn:

```vyn
unsafe {
    int32* q = (int32*) p;
    *q = 7;
}
```

## Lưu ý

- Không có `realloc`/`calloc`; tự tính kích thước và tự theo dõi vòng đời.
- `free_raw` chỉ an toàn với đúng địa chỉ do `alloc_raw` trả; double free/use-after-free
  là trách nhiệm của người gọi (`unsafe` không cứu bạn).
- Ưu tiên [`arena`](Arena.md) khi cần nhiều object sống cùng vòng đời.
