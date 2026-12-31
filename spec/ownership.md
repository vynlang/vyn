# Ownership & Borrow trong Vyn

- **Trạng thái**: 0.5 draft
- **Ngày**: 2026-09-15
- **Cập nhật**: 2026-10-16 — A5 native `lifetime<$a>` syntax; B5/B6 hoàn thành
- **Cập nhật**: 2026-11-28 — §7 `unsafe` vs `unverified` (design 0.7.0); sửa lại §2.6 (HIR không bypass move-state)
- **Cập nhật**: 2026-11-30 — bảng §7.1 tách cột *hôm nay* / *0.7*; lịch §7.7 + §8 theo `I2`/`I3`/`I3b`/`I7`/`I8`; ghi đánh đổi zero-cost của provenance (§7.6); hàng use-after-move trong `Unsafe_vs_Unverified.md` §3 đổi sang **HIR** (C1 là nhãn audit của MIR guard)
- **Cập nhật**: 2026-12-20 — Olympia/O3 đã ship: `unverified { }` là keyword (`unverified_depth_` / `in_unverified()`); `unsafe` = **A + C2**, không còn tắt B1/B2; bảng §7.1, cơ chế §7.2, quyết định không early-return §7.3, anchor §6.2 và checklist §8 cập nhật theo code
- **Cập nhật**: 2026-12-27 — I4 (0.7.1): pin ba lỗ hổng không sửa — `mutable_depth` vẫn reject nested mutable khác binding (§7.5.1, sửa `I9`), `check_store` giữ guard `unsafe` có chủ đích cho interpreter (§7.1), C2 có fixture pin (§7.5.2, sửa `I10`)
- **Cập nhật**: 2026-12-28 — chốt lịch: `I8` = 0.7.4; `I9`/`I10`/`I7` = 0.7.5 (“An toàn bộ nhớ”, bản cuối 2026); cập nhật §7.5.1, §7.6, §7.7 và checklist §8
- **Cập nhật**: 2026-12-28 — `I8` (0.7.4) đã ship: note provenance cho giá trị đi qua `unverified` (whitelist §7.6 + summary callee + dataflow đầy đủ), lint opt-in `--warn-unverified-escape`; fixture `selfhost/i8/`, cổng `selfhost/i8_provenance.ps1`
- **Cập nhật**: 2026-12-28 — `I9` (0.7.5) đã xong: borrow graph thật thay counter `mutable_depth`/`has_mutable` (§3.3.2, §7.5.1), chấp nhận nested mutable khác binding đúng nghĩa nhưng chặt hơn với sibling reborrow và call trả ref trên biến thường; `check_store` giữ guard `unsafe` (§7.1); fixture `i4_nested_mutable_pin.vyn` đổi kỳ vọng, thêm `i9_borrow_graph.vyn`
- **Cập nhật**: 2026-12-28 — `I10` (0.7.5) đã xong: đóng C2 (§7.5.2) — `unsafe` thôi tắt bounds check runtime của array tĩnh (`emitter.vyn` `emit_bounds_check` luôn phát check, bỏ `cur_in_unsafe_`); `unsafe` giờ chỉ còn **A** (§7.1); fixture `i4_c2_bounds_pin.vyn` đổi kỳ vọng, `26_array_unsafe.vyn` panic runtime khi vượt bounds
- **Cập nhật**: 2026-12-29 — `I7` (0.7.5) đã xong: `unverified fn` là effect ở chữ ký — parser desugar hàm thành `block { unverified { body } }` (AST compound kind 1 bọc stmt `unverified` kind 18; outer block giữ root thân hàm là block, `AFunction` 272 B không đổi); HIR kind 15 / MIR `st_unverified`; message local mới; fixture `i7_unverified_fn.vyn`, `i7_unverified_fn_no_a.vyn`, `parser/err/i7_unverified_fn_local.vyn`; golden Win64 1 202/14 228/0, Linux 1 218/14 410/0
- **Cập nhật**: 2026-12-29 — `I9-fix` + `Z2` (0.7.5) đã xong: `I9-fix` siết lifetime/borrow — `int32& a = s.x` nhận đúng (Member kind 13), `c ? x : y` bị từ chối; trả tham chiếu tới member/phần tử của local hoặc tham số by-value bị reject dangling; `move(x)` khi `x` đang bị borrow bị reject; hai tham chiếu tới cùng phần tử/member bị reject `second mutable reference`; `Z2` kiểm toán `selfhost/z2/` + `selfhost/z2_audit.ps1` (105 dòng: 96 pass / 0 fail / 9 gap ghi `Y1`)
- **Cập nhật**: 2026-12-29 — `Z2.1` + `Z2.2` (0.7.5) đã xong: `Z2.1` sửa lifetime (local che tham số, `make().x`, `s.p[0]`, `int32& r = x; return r;`, ternary); `Z2.2` siết borrow/alias — gán member/phần tử của biến đang bị borrow bị reject; call-site alias (tham số ref trùng place / trùng biến đang borrow, kể cả method non-const mutate biến bị borrow) bị reject cả trong `unsafe`; cast/deref không rửa alias (`check_bind_strict_l`), `&x` không bind được `T&<T>&`; `move(r)` tiêu thụ handle tham chiếu `r` (không phải `x`); user-defined `move` shadow builtin; destructor compiler-sinh bỏ qua call-site check (§3.5)
- **Cập nhật**: 2026-12-30 — `Z2.7` (0.7.5) đã xong: 8 finding kiểm toán độc lập vòng 3 (§3.5) — call-site alias truy origin pointee cho pointer/member/deref/ternary, receiver `pp->m` nhận diện pointee (không nhầm với biến `pp`), place path chuẩn hoá root→leaf cho overlap cha/con, const pointee xuyên C cast/deref/index, chuỗi con trỏ tới 256 mắt, cast/ternary depth 128, giới hạn mắt; fixture pin `selfhost/z2/z27_*` (161 dòng: 152 pass / 0 fail / 9 gap) + corpus `mir/lifetime/z27_audit_round3.vyn`
- **Cập nhật**: 2026-12-30 — `Z2.8` (0.7.5) đã xong: 8 finding kiểm toán độc lập vòng 4 + 3 nhóm false positive phụ (§3.5) — root con trỏ chuẩn hoá cho con trỏ đôi (`**pp`, `(*pp)->m`), tham chiếu đa origin nhả hết origin khi kết thúc, origin base offset + receiver ternary, const qua place ternary, `p[0]` dùng chung path với `*p`, ternary 17 root, chuỗi 65 cast trả local bị từ chối, const pointee xuyên cast/số học con trỏ (vòng lặp + stack, HIR tương ứng); fixture pin `selfhost/z2/z28_*` (176 rows: 167 pass / 0 fail / 9 gap) + corpus `mir/lifetime/z28_audit_round4.vyn`
- **Cập nhật**: 2026-12-31 — **0.7.5 đã phát hành 2026-12-31** (tag `0.7.5`); `Z2.9` đã xong: 12 finding kiểm toán độc lập vòng 5 (§3.5) — `release_early` dừng ở scope hiện tại (inner shadow sống/chết đúng), `skip_pair` không bỏ kiểm cho field tự trỏ, overflow 65 root ternary được báo thay vì cắt im lặng, reborrow const shadow lồng nhau tuyến tính, helper đa origin khớp đúng binding trong cùng (innermost), `origins_into`/`place_root_var_core` xử lý số học con trỏ `+`/`-`, const pointee xuyên deref/index qua cast (HIR + MIR), gán lại con trỏ trực tiếp/gián tiếp (`*pp = &y`, `p = &y`) cập nhật origin, `this` là origin riêng, `++`/`--` và compound assignment kiểm const/UAM/borrow theo place, trả literal/ternary value/local qua con trỏ bị từ chối dangling; fixture pin `selfhost/z2/z29_*` (202 rows: 193 pass / 0 fail / 9 gap) + corpus `mir/lifetime/z29_audit_round5.vyn`
- **Cập nhật**: 2026-12-30 — `Z2.5` (0.7.5) đã xong: 6 lỗi compiler từ kiểm toán độc lập vòng 2 + các fix review vòng 3 (§3.5) — const-drop khi trả `T&`, alias cha/con ở call site, deref con trỏ thô truy pointee gốc (phạm vi function theo binding id), cast trong ternary trả về, cast tạo tham chiếu là rvalue, const sau cast ở binding, probe `&x` không tạo borrow node, place qua `p[0]`/`p->x`/ternary/chuỗi con trỏ, `this` + receiver `pp->m`, const xuyên base con trỏ, const-drop trong `unverified`; fixture pin `selfhost/z2/z25_*` (142 dòng: 133 pass / 0 fail / 9 gap) + corpus `mir/lifetime/z25_audit_round2.vyn`

---

## 1. Mục tiêu

Vyn áp dụng mô hình **Ownership + Borrow** (giống Rust nhưng mượn qua C++).
Vyn **không thay đổi ngữ nghĩa C++** — `T x = y;` vẫn là **copy** (ngữ nghĩa C++ gốc),
RAII là của C++ tuân theo quy tắc an toàn của Vyn. Vyn chỉ **thêm lớp kiểm tra**
ngữ nghĩa move/copy.

Mỗi giá trị có **một owner** tại một thời điểm. Khi gán (`T x = y;`), dữ liệu được
**copy** (ngữ nghĩa C++) — move chỉ xảy ra khi:
- Vế phải là **rvalue** (tạm thời): `x = Foo()`, `x = 10`
- Người dùng **chủ động**: `b = move(a)`

---

## 2. Ownership

### 2.1. Một owner

Mỗi vùng dữ liệu có **duy nhất một biến sở hữu**:

```vyn
int32 a = 5;           // a là owner của 5
int32 b = a;           // b là owner của bản sao (copy)
```

### 2.2. RAII

Khi biến sở hữu ra khỏi phạm vi, hàm `~T()` tự động được gọi:

```vyn
fn foo() {
    // int32* p = malloc(4)  // p là owner — unsafe only
    // ...
}   // ~free(p) — tự động gọi
```

**Trong safe zone**: chỉ dùng `free()` qua `unsafe {}`.

### 2.3. Copy semantics

Gán `T x = y;` → **copy** (ngữ nghĩa C++):

```vyn
int32 a = 5;
int32 b = a;           // b là bản sao
```

- Trong safe: `b = move(a)` là **OK** (chủ động move) — `a` trở thành moved-out.
- Đọc `a` sau `move(a)` → **lỗi compile-time**.
- Trong unsafe: `T&&` (rvalue reference) có thể dùng.

### 2.4. Move

`move()` là **hàm builtin** (không phải keyword) — có thể dùng như câu lệnh
hoặc trong biểu thức:

```vyn
// Dùng như hàm trong biểu thức:
int32 b = move(a);

// Dùng như câu lệnh (statement):
move(a);  // a → moved-out, giá trị bị discard
```

Move chỉ xảy ra trong **2 trường hợp**:

| # | Trường hợp | Ví dụ | Mô tả |
|---|-----------|-------|-------|
| 1 | **Rvalue** (tạm thời) | `x = Foo()`, `x = 10` | Không có owner cũ — tạo mới |
| 2 | **Chủ động** `move()` | `b = move(a)` | `a` → **moved-out** |

**Sau `move(a)`**:

- `a` → **Moved-out** (trạng thái `MoveState::MovedOut`)
- Đọc `a` → **lỗi** (compile-time)
- Gán lại `a = 5` → OK (tái sử dụng — `MoveState::Initialized`)

**Ví dụ**:

```vyn
int32 a = 5;
int32 b = move(a);   // a → moved-out
// int32 c = a;       // lỗi — a đã moved-out
int32 c = b;          // OK — b là owner (copy)

a = 99;               // OK — re-initialize, a trở lại Initialized
int32 d = a;          // OK — a đã được tái khởi tạo
```

### 2.5. Kiểm tra moved-out

Sau `b = move(a)`:

| Hành động | Kết quả |
|-----------|---------|
| `int32 c = a` | **lỗi** — a là moved-out |
| `a + 5` | **lỗi** — a là moved-out |
| `a = 5` | **OK** — tái sử dụng (owner mới) |
| `move(a)` | **lỗi** — đã moved-out, không move lại được |
| `move(b)` | **OK** — b là owner, chưa moved-out |

**Triển khai MIR (B3)**: `moveStates_` stack tracking — mỗi biến có trạng thái
`Initialized` hoặc `MovedOut`. Khi gặp `move(x)`:
1. Nếu `x` đã `MovedOut` → lỗi: `'<var>' is already moved-out`
2. Đánh dấu `x` = `MovedOut`

Khi đọc `x` (IdentRef, không phải lhs gán):
1. Nếu `x` = `MovedOut` → lỗi: `use of moved-out variable '<var>'`

Khi gán `x = ...` (Assign lhs):
1. `x` được re-initialize → `MoveState::Initialized`

### 2.6. Move-state check và `unsafe`

`unsafe {}` **không** bỏ qua use-after-move ở HIR. Kiểm tra vẫn chạy
(`hir_builder.vyn:6317-6318`, chỉ track bare identifier; `mark_moved_out` ở `:3528`, gọi tại `:7102`), và ba fixture
`corpus/hir/move/45_unsafe_no_bypass.vyn`, `46_unsafe_no_bypass_then_read.vyn`,
`47_unsafe_assign_reinitializes.vyn` pin đúng hành vi đó.

```vyn
int32 p = 5;
unsafe {
    int32 q = move(p);   // p → moved-out
    // int32 r = p;      // vẫn lỗi: use of moved-out variable 'p'
    p = q + 1;           // OK — gán lại là re-initialize (đúng cả trong safe)
}
```

MIR có guard tương ứng (`mir_builder.vyn:2822`, `:3144`, `mark_moved_out` `:2244`) — không
phải parity: nó bắt được use ở increment của `for`, thứ HIR bỏ qua. **Từ 0.7.1 (I3b,
issue 0002)**, guard này chạy cả **trong** `unsafe` (như `unverified`); **từ 0.7.5
(I10)** `unsafe` cũng không còn tắt bounds check (C2 đóng): `unsafe` chỉ còn cấp A, không còn
là đường vòng move-state hay bounds check; xem §7.4.

---

## 3. Borrow

### 3.1. Immutable borrow (`const T&`)

Nhiều `const T&` có thể tồn tại cùng lúc (read-only):

```vyn
int32 a = 5;
const int32& r1 = a;   // borrow — không thể thay đổi a qua r1
const int32& r2 = a;   // OK — nhiều immutable borrow
```

### 3.2. Mutable borrow (`T&`)

Chỉ **một** `T&` tại một thời điểm:

```vyn
int32 a = 5;
int32& r = a;           // mutable borrow — có thể thay đổi a
// const int32& r2 = a; // lỗi — đã có mutable borrow
```

### 3.3. Aliasing XOR Mutability

- Không thể có cả `T&` và `const T&` cùng lúc (nếu `T&` tồn tại).
- Trong C++ gốc: được phép — nhưng Vyn không cho phép.

```vyn
int32 a = 5;
int32& r = a;
// int32& r2 = a;        // lỗi — chỉ một mutable borrow
const int32& cr = a;    // lỗi — đã có mutable borrow (r tồn tại)
```

**Borrow Checker**: phân tích trong MIR để đảm bảo không có `T&` nào tồn tại
lâu hơn dữ liệu.

### 3.3.1. NLL-lite — kết thúc borrow tại lần dùng cuối (O5)

MIR dùng **last-use conservative** trong phạm vi một statement-list (function
body / compound / switch case): một biến tham chiếu `T&`/`const T&` được release
ngay sau câu lệnh **cuối cùng** nhắc tên nó, thay vì đợi hết scope. Nhờ vậy hai
borrow tuần tự trong cùng scope hợp lệ:

```vyn
int32 x = 0;
int32& r = x;
r = 2;              // lần dùng cuối của r → release ngay sau câu lệnh này
int32& s = x;       // OK — r đã hết borrow
s = 3;
```

Giới hạn có chủ đích (không phải NLL đầy đủ):

- Chỉ release sớm khi lần dùng cuối **sau** câu lệnh khai báo (`lu_at > decl_stmt`).
  Ref được khai báo mà **không dùng lại** → không có last-use → giữ reject như cũ
  (`int32& r = x; int32& s = x;` vẫn `cannot create a second mutable reference to 'x'`).
- Scan chỉ đi trong cùng statement-list (`follow = 0` khi statement là thân đơn);
  không xuyên function call, field/element/cast/delete (các truy cập đó vẫn
  tính như chưa thấy — hướng bảo thủ).
- Chỉ áp dụng cho ref khai báo bằng biến (`kind 2`, `type.is_ref`); tham số và
  chain qua method giữ nguyên luật cũ.

### 3.3.2. Reborrow ngầm qua `T&` / method trả `T&` (O5)

Khai báo một tham chiếu mới từ một active ref đang sống (ident) hoặc từ kết quả
call trả `T&`/`const T&` (ví dụ `a.x()` / `a.get()` của accessor) là **reborrow**,
không phải borrow độc lập:

```vyn
int32 x = 0;
int32& r = x;       // borrow gốc: node gốc, trace mutable_depth=1
set(r);             // tham số int32& p: reborrow tham số (node con, depth=2), release khi set trả về
int32& s = r;       // reborrow r → s (node con của r), r tạm thời bị treo tới hết lần dùng cuối của s
```

- Reborrow qua tham số: caller chỉ cần giữ ref gốc sống; callee nhận borrow
  lồng (node con trong borrow graph, `mutable_depth++` chỉ là số trace khi exclusive),
  release khi scope callee đóng.
- **I9 (0.7.5)**: mỗi borrow được cấp là một node trong borrow graph
  (`bg_root_`, `bg_mut_`, `bg_parent_`, `bg_scope_`, `bg_live_` ở
  `mir_builder.vyn`; `ActiveRef` nối tới node bằng side-table `ar_node_`).
  Reborrow qua active ref ghi node cha là node của ref nguồn (`bg_is_ancestor`),
  nên chuỗi reborrow được nhận còn sibling/descendant bị từ chối. Counter
  `mutable_depth`/`shared_count` trong trace/audit chỉ còn là số dẫn xuất
  (`bg_live_count`), không phải state kiểm tra (§7.5.1).
- Reborrow qua call: khi hàm trả `T&`/`const T&` nhận đúng một tham số ref
  (ví dụ method `T& get()`, `const T& get() const`), MIR ghi nhận nguồn là
  biến active ref của argument; nếu nguồn shared hoặc accessor `const` thì
  reborrow shared (`mutable_depth=0, shared_count+1`).
- Method được **overload theo trailing `const`** (O5-D3): `this` mang cờ const
  khi khai báo `... const`; receiver `const T&` chỉ gọi được method const,
  receiver mutable ưu tiên method non-const (method const trên receiver
  mutable bị xếp sau). Ghi field qua `this` trong method const bị chặn
  (`cannot assign to const variable`). Hai bản mangle khác nhau (`AAV` cho
  `T& this`, `ABV` cho `const T& this`). Method trả `const T&` có thể
  `return this.get();` (lifetime của kết quả call method lấy từ receiver).
  `std/` dùng overload cùng tên (`get`, `operator*`, `operator[]`) cho cả bản
  `T&` và `const T&`.

### 3.4. Lifetime annotation (A5 native syntax)

`lifetime<$a>` — giúp theo dõi thời gian sống của borrow:

```vyn
lifetime<$a>
fn get_ref(const int32& $a x) -> const int32& $a {
    return x;              // borrow → lifetime $a
}
```

Legacy attribute form (`[[vyn::lt_def]]` / `[[vyn::lt]]` / `[[vyn::lt_ret]]`)
đã xóa cùng đợt với E2 — chỉ giữ native syntax.

### 3.5. Dangling reference (B2)

B2 Lifetime verification phát hiện dangling reference — trả về reference/pointer
tới local variable:

```vyn
fn bad() -> int32& {
    int32 x = 42;
    return x;              // lỗi — returning a reference to a local variable
}
```

`I9-fix` (0.7.5): cùng lỗi cho `return s.x;` (member của local) và `return a[0];` (phần tử
của local) — đi ngược chuỗi base Index/Member tới root IdentRef cho `T&`; tham số by-value
root IdentRef (`int32& f(int32 x) { return x; }`) đi nhánh `ek == 6` (không qua chuỗi
Index/Member); pointer thô (`char*` trả member) không đổi. False positive `s.p[0]` (field
pointer của struct local/by-value) được nhận nhờ dừng chuỗi khi base có `ptr_depth > 0`
(xem bullet `Z2.1` bên dưới).

`Z2.1` (0.7.5): bổ sung các ca kiểm toán `Z2`:
- local che tham số reference vẫn là local (`int32& f(int32& x) { { int32 x = 1; return x; } }`
  → lỗi local) — local được phân loại trước tham số;
- member/phần tử của lời gọi tạm (`make().x`) không phải place: bind báo
  `binding a reference to a temporary value`, trả về báo `returning a reference to a
  temporary value (dangling reference)`;
- ternary trả local/tham số by-value/tạm (`c ? x : y`) bị từ chối ở MIR;
- chain đi qua base có `ptr_depth > 0` (vd. `s.p[0]` với `int32* p` trong struct by-value)
  trỏ tới storage ngoài frame nên được nhận;
- biến local reference khởi tạo từ place ngoài frame (`int32& r = x;` với `x` là tham số
  ref) được phép trả về như chính tham số đó (`sc_ext_`).

`Z2.2` (0.7.5): các ca borrow/alias kiểm toán `Z2` (luật ghi rõ ở đây):
- **Gán qua place**: gán/compound-assign member hoặc phần tử (`p.x = 2`, `a[0] = 2`) khi root
  đang bị borrow bị reject `cannot assign to 'p' — it is mutably borrowed` (trước đây chỉ
  kiểm LHS là bare ident).
- **Call site**: tham số ref không được trùng place với tham số ref khác khi ít nhất một bên
  mutable (`cannot pass 'x' as multiple references when at least one is mutable`), và tham số
  ref không được trùng biến đang có borrow sống (`cannot pass 'x' by mutable reference — it is
  already borrowed mutably` / `cannot pass 'x' by reference — it is already borrowed mutably`),
  trừ khi đối số là active reference (reborrow). Method non-const nhận `this` mutable nên
  `p.bump()` khi `p` đang bị borrow cũng bị chặn. Check chạy cả trong `unsafe`; `unverified`
  chỉ báo audit B1. Quy tắc **mut-vs-shared** tại call site: đối số mutable **được phép** khi
  chỉ có const ref sống tới cùng biến (Vyn cho phép const view đọc song song với mutable call
  arg — vd. `io::println("{} {} {}", r.get(), cr, rr)` trong `248_std_unique_ptr.vyn`); cặp
  const+mutable cùng place vẫn bị chặn qua `check_call_alias_l`, còn alias mut+const ở
  binding/gán vẫn chặt.
- **Cast/deref không rửa alias**: `int32& b = (int32&)x;` và `int32& b = *p;` đi qua
  `check_bind_strict_l` (kiểm mọi borrow sống kể cả scope ngoài) ngay cả trong `unsafe`;
  `&x` không phải place nên không bind được vào tham chiếu con trỏ (`int32*&`), báo từ chối (`binding a reference to a temporary
  value (dangling reference)`); `place_is_temp` bóc cast kind 19.
- **`move(r)` trên tham chiếu**: tiêu thụ **handle tham chiếu** `r` (`r` thành moved-out,
  dùng lại báo `use of moved-out variable 'r'`), còn biến gốc `x` vẫn hợp lệ.
- **User-defined `move` shadow builtin**: `void move(int32 a) {}` do người dùng định nghĩa
  được gọi như hàm thường (HIR chỉ coi `move(...)` là builtin khi không có hàm/template tên
  `move`; MIR `is_move` kiểm `find_hfn_l(...) < 0`).
- **Destructor compiler-sinh**: call destructor ở scope exit/return không phải call site của
  người dùng — bỏ qua call-site borrow/alias check và không kéo last-use của reference tới
  cuối scope (NLL-lite release reference sau lần dùng thực cuối).
- **Không báo trùng**: khi call-site đã báo lỗi cho tham số ref, bind kết quả call trả ref
  không báo lại lần nữa.
- **Chưa sửa trong 0.7.5 (`Y1`)**: whole-root borrowing từ chối nhầm hai borrow tới field/phần
  tử rời nhau của cùng biến (Low14); HIR abort che chẩn đoán borrow của MIR (Low15).

`Z2.3` (0.7.5): const/rvalue reference binding (chạy cả trong `unsafe`; `unverified` chỉ báo
audit B1):
- **Mut ref không bind const place** (`int32& r = x;` với `x` là const local, phần tử mảng
  const, member const hoặc tham số `const T&`; `check_const_bind_l`):
  `cannot bind a mutable reference to a const value`; biến const local (`set(c)`) cũng bị
  từ chối. `const int32&` vẫn nhận const place và rvalue.
- **Non-const ref không nhận rvalue** (`set(1)`, `take(make_p().x)`, `p.bump_by(1)`,
  `int32& r = get(1);`; `expr_is_rvalue_arg_l` + `check_rvalue_ref_l`):
  `cannot bind a temporary value to a non-const reference`. Receiver `this` của method được
  miễn luật rvalue (`make_p().bump()` hợp lệ) nhưng vẫn kiểm const.
- **Overload resolution ở MIR**: `find_hfn_l(name, an, argstart)` xếp hạng ứng viên cùng
  tên+arity theo const/ref/ptr/array/base (`rank_hfn_call_l`) để chọn đúng overload
  `f(int32&)` / `f(const int32&)` như HIR.
- **Không đổi**: `const int32& a = 1;` cục bộ vẫn bị `check_ref_binding` báo
  `binding a reference to a temporary value (dangling reference)` (hành vi sẵn có).

`Z2.5` (0.7.5): 6 lỗi compiler từ kiểm toán độc lập vòng 2 (chạy cả trong `unsafe`; lỗi báo ở
HIR và/hoặc MIR, không lọt tới `--llvm`/`-c`):
- **Const-drop khi trả tham chiếu** (`hir_expr_const` ở HIR + `expr_const_l` ở MIR): trả
  place/value const dưới dạng `T&` bị từ chối `cannot return a mutable reference to a const
  value` — vd. `int32& f(const int32& p) { return p; }`, `int32& f(const P& p) { return p.x; }`;
  phép kiểm bóc cast/ternary/member/index. Trả `const T&` vẫn nhận place const.
- **Alias cha/con** (`place_contains_l` + `place_overlap_l`): hai đối số ref mà một place là
  place con của place kia (`g(p, p.x)`, `g(p.x, p)`, `p.m(p.x)`, `g(p.q, p.q.z)`) bị từ chối
  khi ít nhất một bên mutable (`cannot pass 'p' as multiple references...`). Member anh em rời
  nhau (`g(p.x, p.y)`) vẫn được nhận.
- **Deref con trỏ thô** (`ptr_origin_root_l` + `place_root_var_origin`): bind tham chiếu qua
  `*p` truy về biến gốc của pointee và strict-check mọi borrow sống của nó, nên
  `int32& a = x; unsafe { int32* p = &x; int32& b = *p; }` bị từ chối (second mutable
  reference to `x`); ghi `*p = 2` vẫn hợp lệ (nhánh gán dùng `place_root_var` không-origin).
- **Cast trong ternary** (`synth_ret_danger`/`check_return`): `return c ? (int32&)x : y;`
  với `x` local bị từ chối ở MIR (trước đây lọt tới `--llvm` rồi báo `expression is not
  assignable` và in `ret ptr null`).
- **Cast rvalue làm đối số** (`expr_is_rvalue_arg_l`): cast tạo tham chiếu `(int32&)x` là giá
  trị tạm, không phải place — `set((int32&)x)`, `set((int32&)const_param)` bị từ chối ở MIR
  `cannot bind a temporary value to a non-const reference`.
- **Const sau cast ở binding** (`st_decl` + `expr_const_l`): `const int32 x = 1; unsafe {
  int32& r = (int32&)x; }` bị từ chối ở MIR `cannot bind a mutable reference to a const
  value` (kể cả cast/ternary/member).
- **Bổ sung từ review vòng 3** (cùng `Z2.5`, fixture hồi quy `selfhost/z2/z25_*`):
  - **Probe `&x` không tạo borrow node** (`check_borrow_probe` + tham số `keep` của
    `check_borrow_p`; `check_borrow`/`reborrow_into` truyền `keep=1`, probe `keep=0`): `&x`
    không còn rò node borrow nên `int32 y = 10; unsafe { int32* p = &y; int32& b = *p; b = 3; }`
    và `set(*p)` hợp lệ; `int32& a = x; ... int32* p = &x; int32& b = *p;` vẫn bị từ chối.
  - **Phạm vi function theo binding id** (`fn_inst_start_` + `MExpr.b` của `ex_ident` /
    `ex_this`, store chỉ sau `init_pos`): `ptr_origin_root_l` chỉ quét alloca/store trong
    function hiện tại và khớp đúng binding, nên biến cùng tên `p` ở function/block trước không
    còn che alias của `&x`.
  - **`this` và receiver qua con trỏ** (`check_call_alias_l` fallback tên `'this'` khi
    `name_l == 0`; unwrap receiver `pp->m` về base pointer khi tham số là `this`):
    `this.m(this.x)`, `g(this.x, this.x)`, `pp->m(pp->x)` bị từ chối
    (`cannot pass 'this'/'pp' as multiple references...`).
  - **Place qua con trỏ** (`place_root_var_core` resolve thêm cho `p[0]`/`p->x`, ternary
    `c ? p : q`, chuỗi tới 64 con trỏ; `place_is_ptr_deref_l` + `check_bind_strict_l`): bind
    `T&` qua `p[0]`, `p->x`, `*(c ? p : q)`, chuỗi > 16 con trỏ bị strict-check như `*p`.
  - **Const xuyên base con trỏ** (`expr_const_l`/`hir_expr_const` dừng khi base
    `ptr_depth > 0`): `int32& f(const S& s) { return s.p[0]; }` (member con trỏ của struct
    const) không còn bị coi là const; `const Q* p` → `p->v` vẫn bị từ chối.
  - **Const-drop trong `unverified`** (`build_return` thêm `unverified_depth_ == 0`):
    `int32& f(const int32& p) { unverified { return p; } }` được nhận như nhánh MIR.
  - **Fixture hồi quy**: `z25_deref_probe_ok`, `z25_const_ptr_deref_ok`,
    `z25_unverified_const_return_ok`, `z25_ptr_deref_scope_alias_err`,
    `z25_this_place_alias_err`, `z25_ptr_place_alias_err`, `z25_ptr_chain_alias_err`,
    `z25_ptr_receiver_alias_err`; `z2_audit` 142 dòng (133 pass / 0 fail / 9 gap).
- **Không đổi**: luật mut-vs-shared tại call site của `Z2.2` (const view sống song song với
  mutable call arg vẫn được phép — corpus `248_std_unique_ptr.vyn`); Low14/Low15 và các gap
  `Y1` giữ nguyên.

`Z2.7` (0.7.5): 8 finding kiểm toán độc lập vòng 3 (7 lỗi soundness + 1 false positive; chạy cả
trong `unsafe`):
- **Alias qua place con trỏ/member/deref** (`place_overlap_l` + `origins_into`/
  `ptr_origins_l`/`place_origins_l`/`place_overlap_deref_l`): call site hợp nhất **mọi**
  origin của mỗi place (root biến chuẩn hoá / `this`, đi qua deref, member/index và ternary,
  cast trong suốt) rồi so overlap theo path chuẩn hoá root→leaf; `f(x, *p)`, `f(p[0], *p)`,
  `g(s, ps->x)`, `g(p.q, p.q.z)` bị từ chối khi ít nhất một bên mutable. Path member/index
  được đảo lại đúng thứ tự root→leaf (`path_reverse_steps_l`), nên quan hệ cha–con
  `p.q`/`p.q.z` được nhận đúng.
- **Receiver qua con trỏ** (`ex_call` + `place_overlap_deref_l`): `pp->m(...)` dùng pointee
  của receiver (`*pp`) làm `this` nên `pp->m(s)`, `pq->n(p.q.z)`, `pq->n(pq2->q.z)` bị từ
  chối; ngược lại **false positive** `pp->m(pp)` (truyền chính biến con trỏ `pp` cho tham số
  `S*&`) được nhận lại vì `pp` (biến) khác pointee `*pp`.
- **Mọi nhánh ternary** (`ptr_origins_l`/`place_origins_l`/`ptr_origin_first_l`): origin của
  ternary là hợp mọi nhánh thay vì chỉ nhánh non-zero đầu tiên, nên `c ? &x : &y` bắt alias
  ở cả hai nhánh (`ay = 3; b = 4`, `set(*p, x)`, `set(*p, y)`).
- **Const pointee xuyên cast/deref/index** (`ptr_const_l`/`expr_const_l` +
  `hir_ptr_const`/`hir_expr_const`): const không còn dừng ở base `ptr_depth > 0` khi đi qua
  cast/ternary/deref/index — `*(int32*)s.p` và `((int32*)s.p)[0]` trên field `const int32*`
  bị từ chối khi trả `int32&`; member con trỏ mutable (`int32*`) vẫn hợp lệ.
- **Chuỗi con trỏ/độ sâu lớn**: chuỗi con trỏ tới 256 mắt (`ptr_origins_l`/`place_origins_l`/
  `ptr_const_l`, trước 64) nên chuỗi 66 mắt vẫn resolve về pointee; cast/ternary lồng nhau
  tới depth 128 (`expr_const_l`/`ptr_const_l` + HIR `hir_expr_const`/`hir_ptr_const`, trước
  32) nên const-drop ở tầng sâu vẫn bị từ chối.
- **Fixture pin**: corpus `selfhost/corpus/mir/lifetime/z27_audit_round3.vyn` (7 lỗi MIR alias/
  chain + ca dương `receiver_param_ok`/`ternary_distinct_ok`/`mutable_field_ok`) + 9 fixture
  `selfhost/z2/z27_*` (8 âm + 1 dương `z27_ptr_receiver_param_ok`); manifest 165 dòng (161
  rows = 152 pass / 0 fail / 9 gap).
- **Không đổi**: luật mut-vs-shared tại call site của `Z2.2`; HIR chỉ báo const-return (các
  ca MIR thuần pin trong corpus để MIR thực sự chạy), Low14/Low15 và gap `Y1` giữ nguyên.

`Z2.8` (0.7.5): 8 finding kiểm toán độc lập vòng 4 + 3 nhóm false positive phụ (chạy cả
trong `unsafe`):
- **Root con trỏ chuẩn hoá / con trỏ đôi** (`path_add_canon_roots_l`,
  `check_call_borrow_roots_l`, `bind_ref_source_l`): place đi qua `**pp` quy về cùng root
  chuẩn hoá với biến được trỏ nên `g(x, **pp)`, `int32& b = **pp` (second mutable
  reference) và `(*pp)->m(s)` bị từ chối; `st_decl` dùng `bind_ref_source_l` cho cả ba
  nhánh binding.
- **Tham chiếu đa origin** (`release_early`): tham chiếu có nhiều origin nhả mọi borrow
  liền kề cùng `ref_var`, nên re-borrow một trong hai nhánh ternary (`int32& ax = x` /
  `int32& ay = y` sau `int32& b = *p`) bị từ chối thay vì false positive.
- **Origin base offset / receiver ternary** (`origins_var_l`/`origins_into`, base offset
  + mode 1 deref): receiver qua biểu thức con trỏ và cả hai nhánh ternary đều được kiểm
  (receiver const `pp->mc(c ? s : t)` bị từ chối khi callee sửa nhánh còn lại).
- **Const qua place đa origin/ternary** (`mconst_c = expr_const_l(mi_c, 0)`): tham chiếu
  const bind từ con trỏ ternary vẫn là const tại call site (`gc(b, x)` / `gc(b, y)` bị
  từ chối).
- **Con trỏ subscript vs path member** (`place_path_l` kind 12 bỏ index step khi base và
  index đều 0): `p[0]` dùng chung path với `*p` nên `gp(p[0], s.x)`, `gp(p[0], p->x)`,
  `g((*p).x, p[0].x)` bị từ chối.
- **Ternary nhiều root** (layout place path: roots `p[0]/p[1+2i]`, steps
  `p[129]/p[130+2i]`, overflow `p[386]`; root dedup cap 64, step cap 128;
  `path_overlap_l` offset mới + overflow conservative): ternary 17 root (`g(*p, x17)`)
  vẫn bị từ chối thay vì bị cắt ở 16 root.
- **Chuỗi cast sâu trả local** (`check_return` guard 4096 thay vì 64; `synth_ret_danger`
  loop guard 4096): chuỗi 65 cast trả local `x` bị từ chối là dangling reference.
- **Const pointee xuyên cast/số học con trỏ** (`ptr_const_l`/`expr_const_l` viết lại
  thành vòng lặp dùng stack `cs_pstk_`/`cs_stk_` 1024*8, guard 100000, tràn stack trả
  true bảo thủ; binary `+`/`-` unwrap toán hạng có `ptr_depth > 0`; HIR
  `hir_ptr_const`/`hir_expr_const` dùng `he_stk_`/`hp_stk_`): `*(int32*)s.p`,
  `((int32*)s.p)[0]`, `((Q*)t.q)->x` và `*((int32*)s.p + 1)` giữ const trong đối số
  call và giá trị trả; chuỗi cast/ternary sâu trên tham chiếu mutable
  (`z28_deep_const_mut_ok`) vẫn được nhận.
- **False positive cặp receiver** (`ex_call` bỏ qua cặp receiver/tham số khi
  `d1 == 1 && expr_same(e1, e2, 0) && hp[pstart_c + pi2].type.ptr_depth > 0`):
  `pp->p(pp)` sau `pp = &t` và `h.p->p(h.p)` được nhận lại.
- **Fixture pin**: corpus `selfhost/corpus/mir/lifetime/z28_audit_round4.vyn` (11 chẩn
  đoán MIR + ca dương) + 7 fixture `selfhost/z2/z28_*` (5 âm: `z28_double_ptr_alias_err`,
  `z28_const_ptr_bind_err`, `z28_const_ptr_arith_ret_err`, `z28_ternary_wide_err`,
  `z28_ret_local_casts_err`; 2 dương: `z28_recv_ptr_param_ok`, `z28_deep_const_mut_ok`);
  manifest 180 dòng (176 rows = 167 pass / 0 fail / 9 gap).
- **Không đổi**: luật mut-vs-shared tại call site của `Z2.2`; HIR chỉ báo const-return (các
  ca MIR thuần pin trong corpus để MIR thực sự chạy), Low14/Low15 và gap `Y1` giữ nguyên.

`Z2.9` (0.7.5): 12 finding kiểm toán độc lập vòng 5 (10 lỗi soundness + 1 crash-risk + 1 false
positive; f09 không tái hiện, không sửa; chạy cả trong `unsafe`):
- **Nhả sớm tham chiếu shadow** (`release_early` dừng ở scope hiện tại thay vì quét ngược qua
  `ars_`): nhả inner `r` không còn nhả nhầm outer `r` cùng tên, nên `x = 99` / `int32& s = x`
  sau block trong bị từ chối (`cannot assign to 'x'...`, `cannot create a second mutable
  reference to 'x'...`).
- **Self-reference field + `skip_pair`** (`ex_call` chỉ bỏ cặp receiver/tham số khi receiver là
  con trỏ không chứa tham số): `s.self->p(s.self)` với `s.self = &s` bị từ chối (`cannot pass
  's' as multiple references when at least one is mutable`).
- **Overflow 65 root ternary** (`origins_add_l` đặt cờ overflow `p[386]` khi tràn cap 64 thay
  vì bỏ im lặng): `q = c ? p : &x65` với 64 root trước đó bị cắt, nay bị từ chối.
- **Reborrow const shadow lồng nhau** (`bind_ref_source_l` / helper đa origin chỉ khớp binding
  trong cùng scope): `const int32& r = r;` lồng 16 lớp chạy tuyến tính (trước O(4^N), treo/OOM).
- **Shadowed ref false positive** (`path_add_canon_roots_l`, `check_call_borrow_roots_l`,
  `bind_ref_source_l` dừng ở binding innermost): `reborrow_shadow` / `call_shadow` với inner
  `r` che outer `r` (y tách biệt x) được nhận lại.
- **Số học con trỏ trong alias** (`origins_into`/`place_root_var_core` unwrap binary `+`/`-`):
  `g(x, *(p + 0))`, `g(*(p + 0), *(p + 0))` và `int32& b = *(p + 0)` bị từ chối.
- **Const pointee xuyên deref/index qua cast** (`ptr_const_l`/`expr_const_l` + HIR
  `hir_ptr_const`/`hir_expr_const` unwrap deref/index): `*(int32**)pp` và `((int32**)pp)[0]`
  giữ const trong trả về (`cannot return a mutable reference to a const value`) và đối số call
  (`cannot bind a mutable reference to a const value`).
- **Gán lại con trỏ trực tiếp/gián tiếp cập nhật origin** (`origins_var_l` theo dõi store qua
  `*pp = &y` lẫn `p = &y`, `var_orig_` cho lần gán sau): `g(y, *p)` sau `*pp = &y`/`p = &y`
  và `int32& b = *p` sau `*pp = &y` bị từ chối.
- **`this` là origin riêng** (`origins_into`/`place_root_var_core` thêm `this`, `st_decl`/
  `this_name_` theo dõi binding): `int32& a = this.x; int32& b = this.x`, `this.x = 99`,
  `this.m(a)`, `S& r1 = this; S& r2 = this` bị từ chối đúng.
- **Compound assignment / `++`** (HIR `build_assign` nhánh compound + `build_unary` kiểm const;
  MIR `ex_unary` dùng `place_root_var`, `ex_assign` chỉ set `in_assign_lhs_` cho `=` thuần,
  `st_exprstmt` kiểm UAM cho compound): `x += 1`/`++x` trên const hoặc moved-out bị từ chối,
  `++s.x` trên member bị borrow báo `cannot assign to 's' — it is mutably borrowed`.
- **Trả value/temp và local qua con trỏ** (`synth_ret_danger`/`check_return` xử lý literal,
  binary, call by-value, ternary không ref; `st_exprstmt` cập nhật lifetime cho member/deref/
  ternary LHS): `return 1`, `return c ? make_int() : p` báo `returning a reference to a
  temporary value (dangling reference)`; `*pp = &x; return *p` và `s.p = &x; return s.p[0]`
  báo `returning a reference to a local variable (dangling reference)`.
- **Fixture pin**: corpus `selfhost/corpus/mir/lifetime/z29_audit_round5.vyn` (24 chẩn đoán MIR
  + ca dương) + 13 fixture `selfhost/z2/z29_*` (11 âm: `z29_release_shadow_err`,
  `z29_self_ref_field_err`, `z29_ternary_65_err`, `z29_ptr_arith_alias_err`,
  `z29_const_cast_return_err`, `z29_const_cast_call_err`, `z29_indirect_ptr_reassign_err`,
  `z29_this_borrow_err`, `z29_const_compound_err`, `z29_inc_borrowed_member_err`,
  `z29_ret_temp_indirect_err`; 2 dương: `z29_reborrow_shadow_const_ok`,
  `z29_shadowed_ref_ok`); manifest 206 dòng (202 rows = 193 pass / 0 fail / 9 gap).
- **Không đổi**: luật mut-vs-shared tại call site của `Z2.2`; HIR chỉ báo const-return/compound
  (các ca MIR thuần pin trong corpus để MIR thực sự chạy), Low14/Low15 và gap `Y1` giữ nguyên.


---

## 4. Null

### 4.1. Trong safe zone

**Không có `nullptr`** — `optional<T>` thay thế (B6):

```vyn
// Sai trong safe:
// int32* p = nullptr;      // lỗi — null pointer

// Đúng trong safe:
int32 x = 5;
vyn::optional<int32> maybe_x = x;  // B6 — thay nullable pointer
```

**Kiểu `nullptr_t`**: chỉ dùng trong `unsafe {}`.

### 4.2. Trong unsafe zone

`nullptr` được phép (C++ style):

```vyn
unsafe {
    // int32* p = nullptr; // OK
}
```

---

## 5. Xử lý lỗi

### 5.1. `expected<T, E>` (B5)

Thay thế `std::expected` (C++23):

```vyn
// B5 — vyn::expected<T, E>: struct { T value; E error; bool hasValue; }
// Pattern: if (result.hasValue) { ... } else { ... }
```

### 5.2. Exception

**Không dùng** `try/throw/catch` trong safe zone — chỉ `expected<T, E>`.

---

## 6. Triển khai

### 6.1. Pipeline

| Giai đoạn | Move semantics | Borrow | Lifetime |
|-----------|----------------|--------|----------|
| **Parser** | `move(expr)` → `Expr::Call{callee="move"}` | `T&` / `const T&` type modifier | `lifetime<$a>` annotation |
| **HIR** | Mark `MoveState::MovedOut` trong `moveStates_` | Borrow scope tracking | `lifetime<>` propagation |
| **MIR** | `moveStates_` stack — `Initialized` / `MovedOut` | `borrowScopes_` — aliasing XOR mutability | Lifetime verification (B2) |
| **Codegen** | `move()` pass-through (load value from operand) | `T&` → `ptr` | N/A |
| **Interpreter** | `move()` pass-through | `T&` → reference value | N/A |

### 6.2. B3: Move-state tracking trong MIR

```cpp
enum class MoveState { Initialized, MovedOut };
std::vector<std::unordered_map<std::string_view, MoveState>> moveStates_;
```

- **`moveStates_`**: stack of maps, push/pop cùng `scopes_` và `borrowScopes_`.
- **`markMovedOut(name)`**: đánh dấu biến = `MovedOut` trong scope gần nhất.
- **`isMovedOut(name)`**: kiểm tra biến có `MovedOut` không (search all scopes).
- **`reinitialize(name)`**: set biến về `Initialized` (sau re-assignment).
- **`inAssignLhs_`**: flag bypass use-after-move check cho lhs của assignment.
- **`unsafeDepth_`**: từ O3 **không** còn tắt 4 diagnostic borrow/lifetime (`B1`) — xem §7.1;
  từ 0.7.1 (I3b, issue 0002) nó cũng **không** còn tắt guard move-state ở MIR (`:2822`, `:3144`,
  C1) — guard chạy cả trong `unsafe`. Nó vẫn tắt `check_store` (`:2476`, guard `:2477`) — I4 giữ
  guard này có chủ đích cho interpreter, xem §7.1 — và **không** tắt move-state check ở HIR (§2.6).
  Guard move-state trong MIR là check **thật**, không phải parity: nó bắt được use ở increment
  của `for`, thứ HIR bỏ qua (§7.4).
- **`unverifiedDepth_`**: đếm block `unverified { }` đang lồng (tăng/giảm ở `st_unverified`,
  `mir_builder.vyn:3822`; reset theo hàm ở `:829-830`, `:4521-4522` như `unsafeDepth_`). `in_unverified()`
  (`:1358`) chỉ đọc `unverifiedDepth_ > 0`; nó chỉ tắt **thông điệp** B1, không tắt check C1/C2,
  không cấp A (§7.2).

### 6.3. Thứ tự ưu tiên

1. `const T&` → immutable borrow
2. `T&` → mutable borrow
3. `Aliasing XOR Mutability` — kiểm tra trong MIR (B1)
4. `lifetime<>` annotation (A5) + verification (B2)
5. `move()` builtin + use-after-move check (A4 + B3)
6. `expected<T, E>` (B5)
7. `nullptr` → chỉ trong unsafe

---

## 7. `unsafe` và `unverified` (0.7.0, cập nhật 0.7.1 cho C1)

> **Ghi chú tham chiếu dòng:** các `file:dòng` trong §7 và toàn tài liệu được đối chiếu
> với nhánh `0.7.1` (sau khi đóng C1 trong `unsafe`, issue 0002), 2026-12-25. Trên `main`
> 0.7.0 (`106d8d2`) hai guard C1 còn tắt trong `unsafe`. Khi đọc bản khác, hãy đối chiếu
> theo tên hàm/symbol kèm dòng.

### 7.1. Năm năng lực, không phải một

Trước O3, `unsafe` tắt **năm** thứ độc lập. Chúng không liên quan đến nhau về mặt ngữ nghĩa,
và chỉ nhóm A là lý do từ khóa này tồn tại. **Từ O3 (đã ship)**, `unsafe` chỉ cấp A và giữ
C2; B1 (thông điệp) chỉ còn `unverified { }` tắt, còn B2 (state) thì **luôn chạy**. **Từ 0.7.1
(I3b, issue 0002)**, `unsafe` cũng không còn tắt C1. **Từ 0.7.5 (I10)**, `unsafe` cũng không
còn tắt C2 — nó chỉ còn **A** (quyền thao tác thô).

| Nhóm | Năng lực | Enforce (O3) | `safe` | `unsafe` (0.6, trước O3) | `unsafe` (O3) | `unverified` (O3) |
|---|---|---|---|---|---|---|
| A | Quyền thao tác thô (con trỏ, `nullptr`, deref, `reinterpret_cast`) | `hir_builder.vyn:1363` `require_unsafe` (guard `:1364`), 15 call site | ✗ | ✓ | ✓ | ✗ |
| B1 | 4 diagnostic borrow/lifetime | `check_borrow:1368` (nhánh reject `:1396`, `:1412`, `:1440`), `check_assign_borrow:1473` (`:1500`, `:1516`), `check_return:2301` (`:2353`, `:2382`, `:2402`), `check_ref_binding:2427` (`:2455`) | ✓ | tắt (early return) | **chạy** | **suppress thông điệp** |
| B2 | State borrow (`bsc_`, `ar_`) | `check_borrow:1368-1465`, `register_borrower:1537` (không guard), `release_borrows_in_scope:1572` | ✓ | tắt | **chạy** | **chạy** |
| C1 | Guard move-state ở MIR | `mir_builder.vyn:2822`, `:3144`, `mark_moved_out` `:2244` (HIR có check riêng ở `hir_builder.vyn:6317-6318`, mark ở `:3528`) | ✓ | tắt | **chạy** (từ 0.7.1) | **chạy** |
| C2 | Bỏ bounds check runtime của array tĩnh | `emitter.vyn:1367` `emit_bounds_check` (từ I10 không còn guard `cur_in_unsafe_`), gọi từ `:5420` (nhánh `base.type.array_size > 0` ở `:5415`) | ✓ | tắt | tắt (nợ có tên đến 0.7.4; **chạy** từ 0.7.5/I10) | không tắt |

`unsafe` = **A** từ 0.7.5/I10: từ O3 nó không còn tắt B1/B2, từ 0.7.1 (I3b, issue 0002) nó
cũng không còn tắt `C1`, và từ I10 nó không còn tắt C2 — move guard và bounds check của array
tĩnh chạy cả trong `unsafe` lẫn `unverified` (xem §7.4, §7.5.2). `unverified` chạy C1 và
không tắt C2.

`check_store` (`mir_builder.vyn:2476`, guard `:2477`) không tính vào B1 và O3 giữ nguyên guard
`unsafe_depth_` đó: nó bị bypass **trong** `unsafe` có chủ đích. Hình dạng chạm tới nó là store
`&<local>` ở out-parameter của interpreter (`mir/interpreter.vyn:348-350`, `lenptr.p = &dec_len;`
trong `unsafe`), nên **I4 quyết định giữ guard và không làm nó "tới được"** trong 0.7.1: bỏ guard
sẽ từ chối chính runtime, còn bỏ `check_store` không đổi hành vi chương trình nào tới được MIR
(*dead by construction*, chi tiết ở `selfhost/I_NOTES.md` mục I4). `I9` (0.7.5) đã xét lại
và **giữ guard** vì cùng lý do (interpreter vẫn lưu `&<local>` trong `unsafe`; chương trình tới
được MIR vẫn không chạm tới `check_store`).
`check_store` không phải diagnostic borrow thứ năm. B1 là **4** diagnostic sống;
`register_borrower:1537` là hook state, không phát `diag`.

`st_unsafe` (`mir_builder.vyn:3809`) là nơi `unsafe_depth_` được tăng/giảm; `st_unverified`
(`:3822`) là nơi `unverified_depth_` được tăng/giảm. Cả hai chỉ có tác dụng ở MIR — HIR đã
chặn move-state độc lập với chúng (§2.6). Parser nhận `unverified { }` là **block** (không phải
effect trên hàm); từ 0.7.5/I7, `unverified fn` (kể cả `unverified <type>`, `export unverified`, method/ctor/dtor/operator/virtual trong struct) là effect ở chữ ký: parser desugar thành `block { unverified { body } }` (`wrap_unverified_body`/`wrap_fn_body_unverified` trong `parser.vyn` — stmt `unverified` kind 18 bọc block thân gốc, compound block kind 1 bọc ngoài để root thân hàm vẫn là block). HIR thấy AST stmt kind 18 (HIR kind 15), MIR thấy `st_unverified` (`:3822`); A/B1/B2/C1/C2 không đổi. Local function (`fn` lồng trong thân hàm) vẫn bị parser từ chối với message mới (fixture `parser/err/i7_unverified_fn_local.vyn`).

### 7.2. Ngữ nghĩa của `unverified { }`

`unverified` chỉ nhận đúng **B1** (suppress thông điệp). Nó không nhận A, B2, C1, C2: không cấp
quyền thao tác thô, không bỏ bounds check, không đổi codegen, không tắt HIR move check.

Cơ chế (O3, đã ship): **mỗi nhánh reject của B1 có một cửa `in_unverified()` đặt trước
`diag()` — không early-return khỏi hàm check.** `in_unverified()` đọc `unverified_depth_ > 0`
(`mir_builder.vyn:1358`), tăng/giảm trong `st_unverified` (`:3831`) và reset theo hàm như
`unsafe_depth_` (`:829-830`, `:4530-4531`). Trên nhánh bị từ chối:

- không gọi `diag(line, col, ...)`; dưới `--audit-unsafe`, site vẫn được ghi nhãn `B1`
  (`in_unverified() && audit_ != 0`) — đó là một site B1 thật đã bị suppress;
- `check_borrow` trả `false` (quyết định từ chối được giữ nguyên);
- **không** tăng `shared_count`, **không** đẩy `mutable_depth` lên, **không** ghi `ar_`;
- `add_borrow_state` (`:1305`) chạy trước các check nên vẫn tạo một entry `BorrowState` rỗng (0/0)
  — vô hại cho các con số, nhưng phải kể để không ai đọc "không đổi state" thành "không tạo entry";
- caller tại `mir_builder.vyn:3656` chỉ gọi `register_borrower` khi `allowed` (`:3657`; site reborrow tương ứng `:3668-3669`) → không đăng ký gì;
- không có diagnostic ⇒ `mb.diag_count()` không tăng ⇒ MIR không fail, chương trình vẫn biên dịch.

Trên nhánh chấp nhận, `unverified` chạy đầy đủ state + registration như safe code, nên
`release_borrows_in_scope:1572` vẫn cân bằng khi block thoát.

`unverified` **không** cấp A: C-style cast, con trỏ thô, `nullptr`, deref trong `unverified` vẫn
cần `unsafe` (fixture `o3_no_a_rejected.vyn`). `unverified` cũng **không** tắt move guard: HIR
vẫn từ chối `move(x); ... x` (`o3_move_hir_rejected.vyn`), và MIR guard C1 vẫn bắt use ở
increment của `for` (`o3_move_c1_rejected.vyn`; từ 0.7.1 fixture này pin cả `unverified` lẫn
`unsafe`).

### 7.3. Vì sao không dùng early-return

`check_borrow` vừa chẩn đoán vừa mutate state, nên không thể "chỉ tắt thông điệp" bằng cách
flip guard:

| Cách làm | Kết quả |
|---|---|
| Giữ `return true` sớm (guard cũ 0.6, không còn trong `main`), bỏ guard ở `register_borrower` | `ar_` có entry nhưng `bsc_` không tăng → `release_borrows_in_scope` trừ ngược → **accounting âm** |
| Bỏ `return true` sớm, giữ guard ở `register_borrower` | `bsc_` tăng nhưng không có `ar_` → release không trừ → **state rò lên scope ngoài** |
| Bỏ cả hai | State + registration đều chạy → cân, nhưng đó là "chạy toàn bộ check", không phải suppress |
| **Chọn ở O3:** check chạy bình thường; nhánh reject, nếu `in_unverified()` thì bỏ `diag()` và giữ nguyên `return false`/`return`; state không đổi | Suppress đúng thông điệp; accounting cân; không cần guard thứ hai ở `register_borrower` |

Trước O2 còn thêm một bẫy: `has_mutable` là **boolean**, không phải counter. Nếu cho
`check_borrow` chạy đủ rồi pass trong `unverified`, nó set `has_mutable = 1` đè lên borrow
mutable đang sống ở scope ngoài; khi block thoát, release set `has_mutable = 0` → borrow ngoài
biến mất khỏi tầm kiểm tra và một assignment sau block không còn bị bắt. O2 đã đổi
`has_mutable` → `mutable_depth` (`+= 1` / `-= 1`), nên bẫy đó không còn. O3 **vẫn chọn không
early-return**: hàng đầu bảng vẫn đúng (guard ở `register_borrower` đã bỏ hẳn nên early-return
`return true` sẽ đăng ký `ar_` mà không tăng `bsc_`), và suppress tại nhánh reject không cần
một chính sách thứ hai cho state. Đo lại sau O2 ghi ở `selfhost/O_NOTES.md` §O3.

### 7.4. C1: guard MIR là bảo vệ thật, chạy cả trong `unverified` và `unsafe` (từ 0.7.1)

Ba entry point đều dừng trước MIR khi HIR có diagnostic (trừ `main` khi bật
`--audit-mir-after-hir-error`, xem dưới):

| Cổng | Entry point | Bằng chứng |
|---|---|---|
| `app/main.vyn:767` | CLI hợp nhất (`vyn.exe`) | `if (cg.hir_stage() != 0) { ... return 1; }` trước `mir_stage()` ở `:781` |
| `app/pipeline.vyn:1370` | `cgdrive` (driver cho IR) | `compile()` trả `1` tại `:1370` khi `hir_stage()` lỗi; `codegen/cgdrive.vyn:73` gọi nó |
| `mir/mirdrive.vyn:133` | driver MIR dump | `if (hd == 0) { ... MirBuilder ... }` |

HIR kiểm tra move **vô điều kiện**, kể cả trong `unsafe`:
`int32 x = 1; unsafe { move(x); int32 y = x; }` bị HIR từ chối ở `5:19`. Nhưng HIR dựng phần
increment của `for` **trước** thân (`hir_builder.vyn:6137` vs `:6144`), nên nó thấy `i` còn
sống và không xét lại sau khi thân move: `hir/move/39_for_var_out_of_scope.vyn` sau khi thay dòng
cuối bằng `int32 y = 0;` vẫn in đủ cây HIR (`--hir` chạy tới `dump_hir`), rồi mới chết ở
`3:34: use of moved-out variable 'i'` — guard MIR (`:2822` `ex_ident`, `:3144` `ex_call`,
`mark_moved_out` `:2244`) là nơi duy nhất bắt được.

**0.7.0**: trong `unsafe`, MIR vừa không track vừa không báo — guard chỉ chạy khi
`unsafe_depth_ == 0` (hoặc `audit_ != 0`) — nên

```vyn
void f() {
    int32 i = 0;
    for (i = 0; i < 3; i = i + 1) { unsafe { move(i); } }
}
```

biên dịch được trong `unsafe` (dưới `--audit-unsafe` mới bị từ chối ở `3:28` qua nhánh
audit). Ở O3, `unverified` giữ C1 nên **siết** góc này chứ không nới: cùng chương trình đặt
move trong `unverified { }` bị từ chối ở `3:28`.

**0.7.1 (I3b, issue 0002, phương án A)**: bỏ điều kiện `unsafe_depth_ == 0 || audit_ != 0` ở
cả hai guard C1 (`:2822`, `:3144`) và bỏ nhánh `audit_site("C1", ...)` riêng trong
`unsafe`. Guard giờ chạy như nhau trong `safe`, `unverified` và `unsafe`; `unsafe` không
còn là đường vòng move-state. Chương trình trên bị từ chối ở `3:28: use of moved-out variable
'i'` trong mọi cách đặt block, và `--audit-unsafe` cũng từ chối thay vì ghi site `C1`. Fixture
`mir/lifetime/o3_move_c1_rejected.vyn` pin cả hai dạng: `f()` với `unverified { move(i); }`
(lỗi `7:28`) và `g()` với `unsafe { move(j); }` (lỗi `13:28`). Gán lại biến moved-out trong
`unsafe` vẫn re-initialize (`hir/move/47_unsafe_assign_reinitializes.vyn`), như safe code.
`check_store` (`:2476`, guard `:2477`) vẫn giữ bypass `unsafe` — I4 giữ guard có chủ đích cho
interpreter (§7.1), không phải C1.

Phép đo của `--audit-mir-after-hir-error` (chạy MIR trên unit HIR **đã từ chối**) không kết
luận được gì về unit HIR chấp nhận; nó chỉ là control: trên 0.7.1, 1 211 input corpus cho 35
hit `C1` trên **32** fixture (ba fixture 2 lần: `hir/move/09_move_twice.vyn`,
`18_assign_rhs_is_checked.vyn`, `52_move_for_var_in_body.vyn`; 0.7.0 là 29 hit / 26 fixture
trên 1 169 input), tất cả trên unit HIR đã bị từ chối, kể cả bốn fixture move trong `unsafe`
(`hir/move/45_unsafe_no_bypass.vyn` `6:19`, `46_unsafe_no_bypass_then_read.vyn` `7:15`,
`negative/n6_use_after_move_unsafe.vyn` `9:19`, `mir/lifetime/o3_move_hir_rejected.vyn`
`7:19`). `--audit-unsafe` trên cùng corpus (0.7.1, 1 211 input): `sites=447` (A=426, B1=31,
B2=0, C1=0, C2=4) — `C1=0` **theo cấu trúc** vì trong `unsafe` nó giờ là diagnostic thật,
không còn suppression site để audit ghi nhận.

### 7.5. Nợ kỹ thuật có tên (I4 pin hành vi; I9 đóng §7.5.1, I10 đóng §7.5.2)

#### 7.5.1. Mutable borrow lồng nhau — borrow graph (I9, 0.7.5)

**Lịch sử**: O2 đổi `has_mutable` **boolean** thành counter `mutable_depth`, nhưng B1 vẫn chỉ
so `> 0` tại mỗi binding: hai mutable borrow cùng sống của cùng biến qua hai binding khác nhau
(`int32& a = x; { int32& b = x; }`) bị từ chối (`cannot create a second mutable reference to
'x'`); `mutable_depth` chỉ > 1 qua reborrow O5. I4 pin hành vi đó (fixture
`mir/lifetime/i4_nested_mutable_pin.vyn`) như nợ có tên.

**I9 (0.7.5, breaking)** thay hai counter bằng **borrow graph thật**:

- Mỗi borrow được cấp (mutable hoặc shared) là một **node** trong side-table của
  `MirBuilder`: `bg_root_` (index `BorrowState` của biến gốc), `bg_mut_` (0/1),
  `bg_parent_` (node của active ref được reborrow, `-1` nếu borrow độc lập), `bg_scope_`
  (`bsc_n_` lúc cấp), `bg_live_` (còn sống). `ActiveRef` nối tới node bằng side-table
  `ar_node_` song song `ar_`; release `O(1)` theo node (`release_active_ref`) không tra
  state theo tên. `BorrowState` chỉ còn tên biến (hai field giữ stride 24 B, ghi 0, không
  đọc); `borrow_total` đếm node live; `mutable_depth`/`shared_count` trong trace/audit là số
  dẫn xuất `bg_live_count(root, 0/1)`, format trace giữ nguyên.
- **Shared vs mutable** luôn xung đột trên cùng root, kể cả khác scope (như cũ).
- **Mutable vs mutable** (`check_borrow_p`):
  - *Reborrow* qua active ref (parent live mutable cùng root): được nhận khi và chỉ khi mọi
    mutable node đang sống của root là parent hoặc **ancestor** của parent
    (`bg_is_ancestor`); sibling/descendant của parent bị từ chối (`i9_borrow_graph.vyn`
    pin sibling reborrow).
  - *Độc lập* (`parent < 0`): được nhận khi mọi mutable node đang sống của root nằm ở scope
    ngoài (`bg_scope_ < bsc_n_`, borrow scope ngoài tạm treo khi block trong chạy); node cùng
    scope (`bg_scope_ >= bsc_n_`) vẫn bị từ chối.
- **Chặt hơn**: call trả ref (`init_kind == 12 && rr_ok_`) mà nguồn là biến thường (không
  tìm thấy active ref) đi `check_borrow_p(..., parent=-1)` thay vì `reborrow_into` bypass
  cũ, nên `int32& a = x; int32& b = get(x);` cùng scope bị từ chối (fixture
  `h10_H19_ref_to_temp.vyn` tách `place_forms` thành hai block tuần tự).
- **Nới đúng nghĩa**: `int32& a = x; { int32& b = x; }` được nhận; outer borrow còn sống sau
  block (assignment sau block vẫn bị chặn) và depth mutable trong trace đạt 2 rồi trả về 1.
  Fixture `i4_nested_mutable_pin.vyn` đổi sang `nested_mut_accepted` (reborrow depth hai giữ
  nguyên); `i9_borrow_graph.vyn` pin nested accepted, reborrow chain, shared nested, same-scope
  mut reject, call-ref plain var conflict reject, sibling reborrow reject, shared/mut khác scope
  reject. `o2_borrow_accounting_mut.vyn`/`o2_accounting.ps1` kiểm depth 2 → 1 → 0; `o3_*`
  chỉnh để vẫn test suppressed reject (dùng shared vs mutable hoặc cùng scope).
- `check_store` vẫn giữ guard `unsafe_depth_` (§7.1) — I9 xét lại và giữ vì lý do interpreter;
  không thêm diagnostic mới.

#### 7.5.2. C2: bounds check của array tĩnh trong `unsafe` — **đã đóng ở I10 (0.7.5)**

**Lịch sử**: `unsafe` từng tắt bounds check runtime của **array tĩnh** (`emitter.vyn:1276` khai
báo, `:1278` trả sớm khi `cur_in_unsafe_ != 0`; call site duy nhất `:5017`, trong nhánh
`base.type.array_size > 0`). Đây là hành vi của codegen, **không** phải một phần định nghĩa của
`unsafe`, và 0.7.1 không sửa nó (I4 chỉ pin bằng fixture `codegen/i4_c2_bounds_pin.vyn`:
`safe_read` có `icmp` + `__vyn_panic`, `unsafe_write` trong `unsafe` không có bounds check;
`codegen/26_array_unsafe.vyn` là dạng tối thiểu). O3 giữ nguyên C2: `unverified` không tắt
bounds check (chỉ `unsafe` mới tắt).

**I10 (0.7.5, breaking)** đóng C2: `emit_bounds_check` (`emitter.vyn:1367`, gọi từ `:5420` trong
nhánh `base.type.array_size > 0`) **luôn** phát bounds check runtime cho array tĩnh, không còn
đọc cờ `unsafe` của instruction — field `cur_in_unsafe_` bị xoá khỏi `Emitter` và
`lower_inst` không còn chép `inst.in_unsafe`. Không còn site `C2` nào trong
`--audit-unsafe` (C2=0). Hệ quả: mọi truy cập `a[i]` của array tĩnh trong `unsafe` đều có
`icmp` + `__vyn_panic` như safe code; chương trình vượt bounds (ví dụ
`codegen/26_array_unsafe.vyn`, `a[5] = 1`) panic ở runtime thay vì ghi bộ nhớ ngoài mảng.
Fixture `codegen/i4_c2_bounds_pin.vyn` đổi kỳ vọng: cả `safe_read` lẫn `unsafe_write` mang
bounds check; từ 0.7.5 `unsafe` = **A** thuần túy (không còn `C2`).

### 7.6. Provenance note

Note chỉ là **context** của một diagnostic đã có, không phải diagnostic mới, và chỉ được phát
khi chứng minh được đường đi của giá trị. Whitelist của bản đầu (`I8`, 0.7.4 — **đã ship**): gán
ident→ident trong cùng hàm, khởi tạo từ biểu thức chứa `unverified`, thoát trực tiếp khỏi
block; call chỉ qua summary callee (hàm có `unverified` trả giá trị đi qua block được tóm tắt
dòng block, caller thừa hưởng). Field/element access, call không có summary, cast, con trỏ:
**bỏ note**, không đoán. Nhiều block: liệt kê đủ theo thứ tự dataflow (block lồng ngoài→trong),
không chọn block gần nhất. Nguồn dữ liệu là side-table `pv_*` trong `HirBuilder`; fixed point
tối đa 8 vòng cho summary callee (hàm gọi hàm). Cổng: fixture `selfhost/i8/`, script
`selfhost/i8_provenance.ps1` (bật/tắt flag không đổi exit code, HIR dump hay chẩn đoán khác).
Định dạng note đã ship:

```
note: this value passed through an `unverified` block at <file>:<line>
note: the ownership assumptions made there are the programmer's responsibility
```

Lint opt-in `--warn-unverified-escape` (mặc định tắt, additive — không đổi exit code/kết quả):

```
<file>:<line>:<col>: warning: a value escapes an `unverified` block; the ownership assumptions made there are the programmer's responsibility
```

**O4 (Hermes) — phần đầu đã ship**: side-table `prov_*` và bảng alias `al_*`
(ident→ident trong cùng hàm, đúng whitelist trên) được `HirBuilder` thu thập
luôn; `discard e;` ghi kind 0 (tên định danh hoặc `<expr>` nếu không phải định
danh); `--audit-provenance` chỉ in dòng
`provenance: <file>:<line>:<col> | discard | <fn> | <name> <- <src> ...`.
Phần summary callee + note dataflow + lint `--warn-unverified-escape` đã xong ở 0.7.4/I8 (các
mục whitelist còn lại — field/element/cast/con trỏ — cố ý không đoán, xem sau). Lint must-use
cho `expected<T, E>` nằm phía HIR và không phải diagnostic provenance.

**O5 (Hephaestus) — NLL-lite/reborrow cũng dùng side-table.** `MirBuilder` thêm
`lu_at_/lu_name_` (last-use của ref đã khai báo trong statement-list hiện tại),
`su_name_/su_stmt_` (scratch: statement index cuối nhắc mỗi tên) và
`rr_ok_/rr_src_/rr_mut_` (nguồn ref của kết quả call trả `T&`/`const T&`, chuyển
từ `ex_call` sang `st_decl`), tất cả cấp phát từ arena của builder. Không field
nào được thêm vào `HExpr`/`HStmt`/`AExpr`/`AStmt`/`BorrowState`/`ActiveRef`;
`release_active_ref` dùng chung nên trace `borrow`/`release` và accounting
`before == after` giữ nguyên định dạng. Ngoài ra `ModuleWriter`/`ModuleReader`
(`module_io`) serialize thêm `is_const`/`is_ref`/`ptr_depth` để method accessor
trả `T&`/`const T&` đi qua `.vym` được.

**O5-D3 (Hephaestus) — cờ `const` cho method dùng side-table.** `Parser` thêm
cờ `method_const_` và mảng `mconst_` song song `mpool_` (cấp phát cạnh pool
`AFunction`, không thêm field nào vào `AFunction`); `parse_method_tail()` đặt
cờ khi gặp `const` sau danh sách tham số. `ModuleWriter`/`ModuleReader` ghi/đọc
suffix `#c` trên tên method nên `ModMethod` tăng lên **128 byte**
(`is_const`). `HFunction` (176 byte) và `HExpr` (160 byte) có stride viết cứng
được sửa lại cho khớp layout thật (trước đó thiếu `is_protected`/`retlt`, lệch
từ O5-D1); `build_method_signature` đặt `AType.is_const` cho `this`,
`rank_overload` xếp hạng receiver const/mutable, `resolve_overload` từ chối
receiver const gọi method non-const, `build_member` truyền `is_const` vào kiểu
kết quả, `emit_mangled_name` mangle `this` const `ABV` (mutable `AAV`), và
`ex_call` trong MIR lấy lifetime của call method từ receiver để
`return this.get();` qua được lifetime check.

**Không thêm field vào `HExpr`/`HStmt`/`BorrowState`.** Các pool dùng stride viết cứng
(`hir_builder.vyn:431` `HFunction*184`, `:434` `HExpr*160`, `:437` `HStmt*136`,
`parsing/parser.vyn:400` `AExpr*176`,
`parsing/parser.vyn:401` `AStmt*136`, `mir_builder.vyn:759` `BorrowState*24`, `:767` `ActiveRef*32`),
và `sizeof` không tin được trong bootstrap này (`mir/selfedgeprobe.vyn:49-54`). Golden gate
(`selfhost/check_golden.ps1`, `golden/manifest.txt`: 1114 fixture, byte-exact) **không** bắt
được stride lệch: field mới không in ra dump thì golden vẫn xanh trong khi pool ghi lẫn record
(lớp lỗi ở `MIR_NOTES.md:1635`). Vì vậy provenance dùng side-table theo `(inst, var)` + arena
riêng.

Provenance được **thu thập luôn** (chi phí một entry mỗi giá trị thoát vùng) và chỉ **hiển thị**
theo flag. Bật/tắt flag không được đổi semantics hay kết quả borrow checking, và không được làm
hai lần build cùng input cho diagnostic khác nhau.

**Đánh đổi đã chấp nhận**: bản trước dự kiến zero-cost khi flag tắt (chỉ cấp phát khi bật). Thu
thập luôn nghĩa là build nào cũng trả chi phí bộ nhớ. Lý do đổi: hai build cùng input phải cho
cùng chẩn đoán, và không được để sự tồn tại của note phụ thuộc một flag runtime. Nếu sau này cần
zero-cost thật, đó là một gói 7.x riêng, không phải sửa lén ở I8.

### 7.7. Lộ trình

| Bản | Gói | Nội dung | Không làm gì |
|---|---|---|---|
| 0.7.0 | I2 | `--audit-unsafe` (phân loại A/B1/B2/C1/C2 theo entry point) + `--audit-mir-after-hir-error` | không đổi ngôn ngữ |
| 0.7.0 | I3 + I3b | `unverified { }` + fixture âm/dương + tài liệu; **breaking**: `unsafe` mất B1/B2 | không đổi codegen, không đụng C2 |
| 0.7.1 | I3b (issue 0002) | MIR move guard `C1` chạy cả trong `unsafe`; **breaking** với code dựa vào lỗ cũ, fixture `o3_move_c1_rejected.vyn` pin thêm dạng `unsafe` | không đổi cú pháp, không đụng C2 |
| 0.7.1 | I4 | Pin ba lỗ hổng (không sửa): nested mutable §7.5.1, `check_store` giữ cho interpreter §7.1, C2 §7.5.2; fixture `i4_nested_mutable_pin.vyn`, `i4_c2_bounds_pin.vyn` | không đổi compiler/codegen |
| 0.7.5 | I9 | **đã xong**: `mutable_depth` → borrow graph thật: chấp nhận nested mutable khác binding; chặt hơn sibling reborrow/call trả ref trên biến thường; fixture `i4_nested_mutable_pin.vyn` đổi kỳ vọng, thêm `i9_borrow_graph.vyn` | không đụng C2 |
| 0.7.5 | I10 | **đã xong**: C2 đóng — `unsafe` thôi tắt bounds check array tĩnh (luôn phát check); fixture C2 đổi kỳ vọng, `26_array_unsafe.vyn` panic runtime | không đổi cú pháp |
| 0.7.5 | I7 | **đã xong**: `unverified fn` effect ở chữ ký — parser desugar `unverified fn` / `unverified <type>` / `export unverified` / method/ctor/dtor/operator/virtual trong struct thành `block { unverified { body } }`; AST kind 18, HIR kind 15, MIR `st_unverified`; fixture `i7_unverified_fn.vyn`, `i7_unverified_fn_no_a.vyn`, `parser/err/i7_unverified_fn_local.vyn` | không đổi layout `AFunction` (272 B), không đổi A/B1/B2/C1/C2 |
| 0.7.5 | I9-fix + Z2 | **đã xong**: `mir_builder.vyn` sửa 4 lỗ lifetime/borrow (`check_ref_binding` Member 13 thay Ternary 10; `is_byval_param` + `check_return` member/element/by-value param; `move` gọi `check_assign_borrow`; `st_decl` nhánh Index/Member qua borrow graph); fixture `i9fix_member_ref_bind.vyn`, `i9fix_lifetime_gaps.vyn`; `selfhost/z2/` + `z2_audit.ps1` (96 pass / 0 fail / 9 gap → `Y1`) | chặt hơn, không đổi layout; gap còn lại (implicit bool/float, `T&` rvalue từ call, move xuyên loop, ref field, div 0, array field, break/continue ngoài loop, EOF 0:0) ghi `Y1` |
| Olympia/O4 | I8 (một phần) | `expected<T,E>` must-use + `discard e;` dưới provenance (`--audit-provenance`, whitelist ident→ident) + API `has`/`value_or`/`map` | chưa có summary callee, chưa có `--warn-unverified-escape` |
| 0.7.4 | I8 | **đã ship**: provenance side-table theo whitelist §7.6 + summary callee + note dataflow + lint opt-in `--warn-unverified-escape` (mặc định tắt) | không đổi cú pháp/ngữ nghĩa/exit code |
| sau 0.7.4 | — | provenance mở rộng thêm (field/element/cast/con trỏ, nhiều block phức tạp) | chưa có lịch |

`unverified fn` **không** cần slot effect trên `AFunction` (stride 272 B): I7 chọn desugar ở
parser thay vì thêm field effect — thân hàm thành `block { unverified { body } }`, nên HIR/MIR
đi đúng đường của `unverified { }` (AST kind 18 → HIR kind 15 → MIR `st_unverified`) mà không
đổi layout pool nào. `unverified template ...` / `template <typename T> unverified ...` chưa được
parser hỗ trợ (ghi nhận cho đợt sau, xem `PLAN.md`).

---

## 8. TODO

- [x] `const T&` vào parser (type modifier)
- [x] `T&` vào parser (type modifier)
- [x] HIR — borrow scope tracking
- [x] MIR — `borrowScopes_` aliasing XOR mutability (B1)
- [x] Codegen — `T&` → `ptr`
- [x] `lifetime<>` annotation (A5) + verification (B2)
- [x] `move()` builtin + use-after-move check (A4 + B3)
- [x] Null safety (B4)
- [x] `optional<T>` (B6)
- [x] `expected<T, E>` (B5)

### 0.7.0 — I2: đo trước khi sửa

- [x] `--audit-unsafe`: phân loại từng site theo **các lớp áp dụng** (một site có thể mang nhiều lớp: A, B1, B2, C1, C2) theo **entry point**, không theo caller; đo ở `I_NOTES.md`.
- [x] `--audit-mir-after-hir-error`: chạy MIR trên unit HIR đã từ chối (qua `main.vyn`, `mirdrive` không nằm trong build): 29 hit trên 26 fixture, **tất cả** trên unit đã bị từ chối — đúng theo cấu trúc, nên chỉ là control; kết luận C1 dựa trên probe `for` increment (§7.4). (0.7.1: 35 hit / 32 fixture trên 1 211 input, vẫn toàn unit bị HIR từ chối — xem §7.4.)
- [x] Fixture pin C2: array tĩnh trong `unsafe` không phát bounds check (`emitter.vyn:1276`), đo ở `I2`.

### 0.7.0 - I3 / I3b: `unverified { }`

- [x] Parser + HIR: `unverified { }` là block, không phải effect; không cấp quyền A.
- [x] MIR: suppress tại nhánh reject của B1 (`in_unverified()`), không mutate state (§7.2); B2 luôn chạy.
- [x] Fixture: escape hợp lệ trong arena; escape bị reject nhưng suppress; accounting không âm sau block.
- [x] `I3b`: bỏ early-return B1/B2 khỏi `unsafe`; cập nhật `docs/Ownership/Unsafe_vs_Unverified.md` sang *shipped*.
- [x] Slot effect trên `AFn` cho `unverified fn`: **không áp dụng** — không có `AFn` trong code; I7 (0.7.5) desugar ở parser thay vì thêm field vào `AFunction`.

### 0.7.1 — I3b (issue 0002): C1 trong `unsafe`

- [x] `mir_builder.vyn`: bỏ điều kiện `unsafe_depth_ == 0 || audit_ != 0` ở hai guard C1 (`:2822`, `:3144`) và nhánh audit-in-unsafe; C1 chạy như trong `unverified`.
- [x] Fixture `mir/lifetime/o3_move_c1_rejected.vyn`: thêm hàm `g()` với `unsafe { move(j); }` trong `for` (cả hai bị từ chối ở `3:28`/`7:28`/`13:28`).
- [x] Cập nhật golden win64 + mirror linux, `spec/ownership.md`, `docs/Ownership/Unsafe_vs_Unverified.md`, `PLAN.md`, `CHANGELOG.md`, `I_NOTES.md`.

### 0.7.1 — I4: pin ba lỗ hổng

- [x] Nested mutable khác binding vẫn bị B1 từ chối; `mutable_depth` chỉ > 1 qua reborrow O5 (§7.5.1). Fixture `mir/lifetime/i4_nested_mutable_pin.vyn`.
- [x] `check_store` giữ guard `unsafe_depth_` vì `mir/interpreter.vyn:348-350` (`lenptr.p = &dec_len;` trong `unsafe`); dead by construction, không làm tới được (§7.1, `I_NOTES.md` I4).
- [x] C2 nợ có tên §7.5.2 + fixture `codegen/i4_c2_bounds_pin.vyn` (safe có `icmp`+`__vyn_panic`, `unsafe` không).
- [x] Golden win64/linux thêm 2 fixture `expected:I4`; `PLAN.md`, `CHANGELOG.md`, `I_NOTES.md` cập nhật.

### 0.7.5 — I9: borrow graph

- [x] Side-table `bg_root_`/`bg_mut_`/`bg_parent_`/`bg_scope_`/`bg_live_` + `ar_node_` trong `MirBuilder`; không thêm field vào `BorrowState`/`ActiveRef` (giữ layout 24 B/32 B); `pending_node_` nối node sang `register_borrower`.
- [x] `check_borrow_p`: shared/mutable xung đột mọi scope; reborrow chỉ khi mọi mutable node live là parent/ancestor (`bg_is_ancestor`); mutable độc lập chỉ khi mọi node live ở scope ngoài (`bg_scope_ < bsc_n_`); call trả ref trên biến thường đi `check_borrow_p` (chặt hơn).
- [x] `release_active_ref` theo node `O(1)`; trace/audit `borrow_total`/`mutable_depth`/`shared_count` dẫn xuất từ graph; `check_store` giữ guard `unsafe`.
- [x] Fixture: đổi kỳ vọng `i4_nested_mutable_pin.vyn`, `o2_borrow_accounting_mut.vyn`, `o3_unverified_accounting.vyn`, `o3_unverified_borrow.vyn`, `h10_H19_ref_to_temp.vyn`; thêm `i9_borrow_graph.vyn`; gate `o2_accounting.ps1`/`o5_borrow.ps1`.
- [x] Re-bless golden Win64/Linux `expected:I9`; cập nhật `spec/ownership.md`, `docs/Ownership/Borrowing_and_Lifetimes.md`, `PLAN.md`, `CHANGELOG.md`, `selfhost/I_NOTES.md`.

### 0.7.5 — I10: C2 closed

- [x] `emitter.vyn`: `emit_bounds_check` luôn phát bounds check (bỏ nhánh `cur_in_unsafe_ != 0` + site `C2`); bỏ field `cur_in_unsafe_` và các chỗ gán trong `setup`/`lower_inst`/reset theo hàm.
- [x] Fixture `codegen/i4_c2_bounds_pin.vyn` đổi kỳ vọng (cả `safe_read` lẫn `unsafe_write` có `icmp` + `__vyn_panic`); `codegen/26_array_unsafe.vyn` panic runtime khi vượt bounds (`index out of bounds (line 4)`).
- [x] Re-bless golden Win64/Linux `expected:I10`; `audit_unsafe.ps1` C2=0; cập nhật `spec/ownership.md`, `docs/Ownership/Unsafe_vs_Unverified.md`, `PLAN.md`, `CHANGELOG.md`, `selfhost/I_NOTES.md`.

### 0.7.5 — I7: `unverified fn`

- [x] `unverified fn`: effect ở chữ ký — `wrap_unverified_body`/`wrap_fn_body_unverified` trong `parser.vyn` desugar thành `block { unverified { body } }` (outer compound block kind 1 giữ root thân hàm là block, tránh bug HIR/MIR chỉ thấy block rỗng); áp dụng cho `unverified fn`, `unverified <type>`, `export unverified`, method/ctor/dtor/operator/virtual trong struct; message local fn mới.
- [x] Fixture `mir/lifetime/i7_unverified_fn.vyn` (dương: free fn, method, `export unverified`, ctor/dtor/operator/virtual), `i7_unverified_fn_no_a.vyn` (âm: `unverified fn` không cấp A), `parser/err/i7_unverified_fn_local.vyn`; golden Win64 1 202/14 228/0, Linux 1 218/14 410/0.
- [x] Cập nhật `spec/ownership.md`, `docs/Ownership/Unsafe_vs_Unverified.md`, `PLAN.md`, `CHANGELOG.md`, `selfhost/I_NOTES.md`; bootstrap Win64 SHA `D9D90E8D…`, Linux `770EB18A…`; gates PASS.

### Olympia/O4 - I8 (một phần): `expected` must-use + `discard`

- [x] `discard e;` (keyword, không attribute): AST kind 19, HIR kind 16, MIR eval.
- [x] Lint must-use `expected<T, E>` phía HIR: expression statement bị bỏ ngầm → `unused expected value; use 'discard' to ignore it`.
- [x] Provenance side-table (arena, không thêm field pool) cho `discard`, whitelist ident→ident §7.6; `--audit-provenance` chỉ điều khiển hiển thị.
- [x] API tối thiểu: `has()`, `value_or()`, `map()` (template tự do, splice từ `std/expected.vyn`).
- [x] Provenance đầy đủ (§7.6) và lint opt-in `--warn-unverified-escape` (0.7.4/I8).

### Olympia/O5 - Hephaestus: `T&` reborrow, NLL-lite, accessor `std/`

- [x] NLL-lite conservative: release active ref khai báo tại lần dùng cuối trong cùng statement-list (`lu_at > decl_stmt`); ref không dùng lại vẫn reject (§3.3.1).
- [x] Reborrow ngầm qua tham số `T&` và call trả `T&`/`const T&` (method accessor); reborrow shared khi nguồn shared/`const` (§3.3.2).
- [x] `std/unique_ptr`, `std/vector`, `std/span` (tên cũ `std/slice` trước A4b), `std/hash_map` chuyển accessor sang `T&` / `const T&` cùng cặp: `get`/`cget`, `operator*`/`cref`, `operator[]`/`at`, `has_value`, `get`/`cget`/`at`, `find_slot` nội bộ (không còn `V*`/`T*` trả ra cho truy cập thường).
- [x] Giữ `T*` ở ranh giới ownership/FFI: `unique_ptr::release()`/`reset(T*)`/ctor `T*`, `arena_alloc`/`arena_alloc_array`, `string::cstr()`, các file `import c` của compiler.
- [x] Fixture `o5_nll_release`, `o5_reborrow_ref`, `o5_const_shared` (full-mode, `expected:O5`) + gate `selfhost/o5_borrow.ps1`.
- [x] L11: `std/` không còn accessor trả `T*` ngoài 4 allowlist; mỗi `T&` có ít nhất một `const T&` đi kèm.
- [ ] Overload method theo `const` (`T& operator[]` + `const T& operator[] const`): parser chưa hỗ trợ, hiện dùng tên khác (`at`/`cget`/`cref`) — thuộc một đợt parser riêng.
- [ ] Accessor `T*` của compiler (`selfhost/`) — chưa chuyển trong O5; các getter trả base của pool (`lexer.tokens()`, `parser.*_at`, `hir_builder.alloc_types`) phục vụ indexing nội bộ, không phải accessor object public; `std/` (nơi viết mẫu) đã đạt L11.

### 0.7.4 - I8: provenance + lint

- [x] Provenance note (side-table) theo whitelist §7.6; flag chỉ điều khiển hiển thị.
- [x] Lint opt-in `--warn-unverified-escape`, default-off.
- [x] Provenance xuyên call qua summary callee (thuộc I8/0.7.4).
- [x] Fixture `selfhost/i8/` + cổng `selfhost/i8_provenance.ps1`: dataflow/nested notes, summary callee, no-note cho cast/member/element/call, bật/tắt flag không đổi ngoài note/warning.
