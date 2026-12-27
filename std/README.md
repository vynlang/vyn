# `std/` — bản đồ module ↔ tài liệu (I5, 0.7.1)

Vyn có 14 module dưới `std/`. Mọi module đều thuộc một trong hai loại:
**API người dùng** (có trang trong [`docs/Standard_Modules/`](../docs/Standard_Modules/) hoặc
trang ghi trong bảng dưới) hay **nội bộ runtime** (không hứa API ổn định, chỉ ghi chú tại đây).

| Module | Loại | Tài liệu / ghi chú |
| :--- | :--- | :--- |
| `alloc` | API người dùng (mức thấp) | [`docs/Standard_Modules/Alloc.md`](../docs/Standard_Modules/Alloc.md) — ưu tiên dùng `arena`/`vector`/`unique_ptr` |
| `arena` | API người dùng | [`docs/Standard_Modules/Arena.md`](../docs/Standard_Modules/Arena.md) |
| `expected` | API người dùng | [`docs/Standard_Modules/Expected.md`](../docs/Standard_Modules/Expected.md) |
| `hash_map`, `hash_set` | API người dùng | [`docs/Standard_Modules/HashMap_HashSet.md`](../docs/Standard_Modules/HashMap_HashSet.md) |
| `io` | API người dùng | [`docs/Standard_Modules/IO.md`](../docs/Standard_Modules/IO.md) |
| `math` | API người dùng | [`docs/Standard_Modules/Math.md`](../docs/Standard_Modules/Math.md) |
| `optional` | API người dùng | [`docs/Standard_Modules/Optional.md`](../docs/Standard_Modules/Optional.md) |
| `span` | API người dùng | [`docs/Standard_Modules/Span.md`](../docs/Standard_Modules/Span.md) (đổi tên từ `slice` ở 0.7.1/A4b) |
| `string` | API người dùng | [`docs/Standard_Modules/String.md`](../docs/Standard_Modules/String.md) |
| `unique_ptr` | API người dùng | [`docs/Standard_Modules/UniquePtr.md`](../docs/Standard_Modules/UniquePtr.md) |
| `vector` | API người dùng | [`docs/Standard_Modules/Vector.md`](../docs/Standard_Modules/Vector.md) |
| `rt` | **Nội bộ runtime** | Không phải API người dùng: là bản Vyn của `lib/vynrt.c` (các ký hiệu `__vyn_*` mà codegen phát lời gọi tới), build bởi `selfhost/build.ps1`/`build.sh` thành `rt.obj`/`rt.o`. Đừng import trực tiếp trong code người dùng. |
| `start` | **Nội bộ runtime** | Không phải API người dùng: cung cấp entry point C `main()` chuyển sang `vyn_main()` của người dùng; được driver ghép tự động khi link. |

Ghi chú:

- Module được import bằng tên ngắn: `import span;`, `import arena;` (không phải `import vyn.span;`;
  dạng `vyn.` không được parser hiểu là đường dẫn module).
- Thứ tự đọc gợi ý cho người dùng mới: `arena` (cấp phát có kiểu) → `span` (view không sở hữu) →
  `vector`/`string`/`unique_ptr`/`hash_map` → `optional`/`expected`.
- `rt` và `start` là nội bộ: quyết định I5 (0.7.1) là ghi chú tại đây thay vì thêm trang
  `docs/Standard_Modules/` để không biến chúng thành API công khai.
