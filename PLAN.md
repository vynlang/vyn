# Kế hoạch Vyn 0.7.1 — Hoàn thành ngôn ngữ

- **Trạng thái**: ⏸️ **Dừng trước `I3b`** — `I0`–`I2` và `I1d` đã xong; `I3` (`unverified { }`) đã ship qua `O3` trong **0.7.0**. Kế hoạch ngôn ngữ (nguyên 0.7.0) chuyển sang **0.7.1** và đang tạm hoãn; **0.7.0 = [Olympia](OLYMPIA_PLAN.md)** đã phát hành 2026-12-23. Tạm dừng phát triển tính năng để bàn giao **Loki** (nghiên cứu an toàn) và **Iris** (ABI); cả hai được dùng **0.7.0**.
- **Cập nhật**: 2026-12-24 (rev 4 — đồng bộ với code 0.7.0: `I0`–`I2` + `I1d` xong, `I3` đã ship qua `O3`; dừng trước `I3b`); 2026-12-23 (rev 3 — Olympia = 0.7.0; dịch kế hoạch ngôn ngữ 0.7.0→0.7.1, 0.7.1→0.7.2, …)
- **Người tạo**: User + AI
- **Tiền đề**: [OLD_PLAN2.md](file:///d:/project/Vyn/ivyc/OLD_PLAN2.md) (0.5 = `H0`–`H9`, **0.6 = toàn bộ H10**, ✅), [OLD_PLAN1.md](file:///d:/project/Vyn/ivyc/OLD_PLAN1.md) (0.1, ✅)
- **Mã bước**: `I0`–`I6` + `I3b` cho 0.7.1; dòng 7.x tiếp nối bằng `I7`, `I8`, … (§8). `H0`–`H9` là 0.5, `H10` là 0.6 — ba dải mã tách rời để grep lịch sử không lẫn.

---

## 0. Bản đồ phiên bản

| Version | Phạm vi | Trạng thái |
|---|---|---|
| **0.5** | Self-host: port compiler sang Vyn, xoá `src/**` (`H0`–`H9`) | ✅ 2026-11-22 |
| **0.6** | **Toàn bộ H10** — bug-compat, 57 mục loại A `fixed`/`accepted` | ✅ 2026-11-28; đóng dấu `0.6.0` + tag `I0` |
| **0.7.0** | **[Olympia](OLYMPIA_PLAN.md)** — trả nợ `unsafe` / `unverified` / `has_mutable` + ABI Win64/Linux (`O0`–`O6b`) | ✅ 2026-12-23 |
| **0.7.1** | **Toàn bộ kế hoạch này** (nguyên 0.7.0) — hoàn thành ngôn ngữ, cho phép breaking có kiểm soát | 🚧 dừng trước `I3b` (`I0`–`I2`, `I1d` xong; `I3` ship qua `O3`) |
| **0.7.2** … **0.7.n** | Từng gói `I7`, `I8`, … của dòng 7.x (§8) | 📋 chờ mở |
| **0.8** | **Chỉ thư viện** — không cú pháp, không thiết kế ngôn ngữ | 🔒 sau khi 7.x đóng |

Version trong code là `0.7.0` (`selfhost/app/buildinfo.vyn:19`, default `-Version` ở
`selfhost/build.ps1:52`) — 0.7.0 là Olympia, phát hành 2026-12-23. `I0` đã đóng dấu `0.6.0`;
`I6` sẽ đóng dấu `0.7.1`.

Toàn bộ dòng **7.x** là hoàn thiện ngôn ngữ; **0.8 chỉ làm thư viện**. Mã `I` chạy liên
tục qua các bản 7.x (`I7`, `I8`, …), không đánh lại từ `I0`.

---

## 1. Mục tiêu

### 1.0. Điều khoản nền: 0.7.x là pre-1.0 — breaking change được phép, có kiểm soát

Đây là điều khoản đứng **trên** mọi nguyên tắc khác trong tài liệu này. Không có nó,
kế hoạch sẽ tự trói mình vào việc giữ nguyên hành vi sai (như giữ `unsafe` kiêm nhiệm
tắt borrow check) chỉ vì sợ golden đỏ.

**Được phép** đổi hành vi đã có, kể cả hành vi đang được golden đóng băng, **nếu** đủ ba
điều kiện:

1. **Có mục changelog** `CHANGELOG.md` mục `0.7.1`, ghi rõ *cũ → mới* và lý do.
2. **Diagnostic chỉ đúng chỗ cần sửa**: code cũ dùng hành vi bị bỏ phải báo lỗi tại
   đúng dòng/cột đó, kèm hướng sửa (`unverified { }`, `static_assert`, …), không báo
   lan sang dòng khác.
3. **Self-host + `std/` migrate sạch trước I6**, golden được re-bless có
   `provenance=expected:I<x>`.

Golden là **lưới an toàn**, không phải hiến pháp: nó bắt hỏng ngoài ý muốn, không cấm
sửa thiết kế sai. Mọi thay đổi đã chốt ở I1/I3/I3b/I4 đều được phép cập nhật golden.
Ngược lại, re-bless mà không có mục changelog + diagnostic đúng chỗ là **vi phạm**.

### 1.1. Ba thứ cần đóng

1. **Bề mặt ngôn ngữ** — mỗi cấu trúc còn bị từ chối phải có quyết định *implement*
   hoặc *drop + thay thế*, kèm fixture. Không còn trạng thái lửng `yet`.
2. **Ownership** — `unverified { }` chạy thật, **và `unsafe` không còn quyền tắt B1/B2**.
   Năm năng lực được đo bằng số (`--audit-unsafe`), không suy luận.
3. **Người dùng** — mỗi tính năng có trang tài liệu + fixture; không trang nào mô tả
   thứ compiler chưa làm.

### 1.2. Không thuộc 0.7.1 — nhưng vẫn thuộc 7.x (§8)

Không mục nào dưới đây chuyển sang 0.8: **0.8 chỉ có thư viện.**

- `unverified fn` → **I7 (0.7.2)**.
- Provenance side-table, note dataflow, `--warn-unverified-escape` → **I8 (0.7.3)**
  (cần summary callee, nên phải sau I7).
- `has_mutable` → counter (borrow lồng nhau đúng nghĩa) → **I9 (0.7.4)**.
- Sửa C2 (`unsafe` thôi tắt bounds check) → **I10 (0.7.5)**, sau khi chốt ngữ nghĩa.

---

## 2. Nguyên tắc

| # | Nguyên tắc | Nội dung |
|---|-----------|----------|
| P1 | **Đo trước khi sửa** | `--audit-*` chạy trước, sửa sau. Số liệu ghi vào `selfhost/I_NOTES.md`, không tạo báo cáo riêng |
| P2 | **File + dòng + reachability** | Mọi khẳng định kèm chỗ đọc được **và** đường chạy thật. Ghi rõ *dòng guard* hay *dòng khai báo hàm* — hai thứ khác nhau (`check_return` khai báo `:1631`, guard `:1643`) |
| P3 | **Một mục một commit** | Code + fixture + golden + changelog cùng commit; message `I<x>: <mô tả>` |
| P4 | **Không đổi layout record** | Stride pool là số viết cứng (§3.3). Thêm field phải sửa **mọi** literal trong cùng commit |
| P5 | **Golden có provenance** | Record mới ghi `provenance=expected:I<x>`; re-bless hợp lệ theo §1.0 |
| P6 | **Cột không-làm** | Mỗi mục bắt buộc có dòng *Không làm* |
| P7 | **Tài liệu đi cùng** | Trang chỉ đổi sang *shipped* khi fixture xanh; trang không được mô tả thứ đã bị cắt khỏi 0.7.1 |
| P8 | **Baseline bất động** | I0 chốt số liệu; so sánh với baseline, không so với trí nhớ |
| P9 | **Breaking có kiểm soát** | Ba điều kiện §1.0 cho **mỗi** thay đổi hành vi; không gộp nhiều breaking vào một commit |

---

## 3. Xuất phát điểm (đo tại 2026-11-29)

| Số liệu | Giá trị | Nguồn |
|---|---|---|
| Fixture corpus | **1116** `.vyn` — codegen 291, hir 440, interp 24, lexer 46, mir 98, parser 112, pp 105 | `selfhost/corpus/**` |
| Golden | **1114** fixture × **10** mode (`lex,tokens,ast,hir,mir,llvm,c,o,run,link`), format 1 | `selfhost/golden/manifest.txt:2-3` |
| Cổng oracle-free | `check_golden.ps1`, gọi từ `build.ps1:477-508` | `selfhost/build.ps1` |
| Cổng tái lập | `check_repro.ps1` | `selfhost/check_repro.ps1:1-10` |
| Version trong code | `0.6.0` (đóng dấu ở `I0`) | `selfhost/app/buildinfo.vyn:19`, `build.ps1:52` |
| `unverified` trong compiler | **0 hit** | grep `selfhost/**/*.vyn` |
| Khối `unsafe {` trong selfhost+std (không corpus) | **1707** trong **37** file (`selfhost` 1646/30 + `std` 61/7) | đo 2026-11-29, khối lượng migrate của I3b; corpus riêng: 104 khối/101 file, chỉ re-bless |
| `require_unsafe` (năng lực A) | **15** call site, định nghĩa `hir_builder.vyn:1185` | |

### 3.1. Đã có spec, chưa có code

- [spec/ownership.md](file:///d:/project/Vyn/ivyc/spec/ownership.md) §7 (năm năng lực, ngữ nghĩa `unverified`,
  vì sao không early-return, C1 là guard thật, C2 nợ kỹ thuật) và §8 (Phase 0/1/2) — thiết kế xong.
- [docs/Ownership/Unsafe_vs_Unverified.md](file:///d:/project/Vyn/ivyc/docs/Ownership/Unsafe_vs_Unverified.md) — 241 dòng,
  trạng thái *accepted design, not shipped*.
- 0.7.1 **không tranh luận lại thiết kế**. Việc còn lại là implement + dọn hành vi cũ.

### 3.2. Năm năng lực và chỗ chặn (dùng cho I2/I3/I3b)

| Nhóm | Nội dung | Chỗ chặn |
|---|---|---|
| **A** | quyền thao tác thô | `hir_builder.vyn:1185` `require_unsafe`, 15 call site |
| **B1** | 4 diagnostic borrow/lifetime | guard `1273` (`check_borrow`, khai báo `1272`, trả `bool`), `1369` (`check_assign_borrow`, `1368`, `void`), `1643` (`check_return`, `1631`, `void`), `1755` (`check_ref_binding`, `1754`, `void`) |
| **B2** | state borrow | guard `1431` (`register_borrower`, `1429`); release `1467-1526` |
| **C1** | move-state ở MIR | `2149`, `2411`, `mark_moved_out` `2436` — **guard thật**, `unverified` giữ; xem §7.4 |
| **C2** | bỏ bounds check array tĩnh | `emitter.vyn:974` ← `:2515`; cờ đặt ở `mir_builder.vyn:1852` — **giữ** |

`check_store` (`1804`, guard `1805`) là guard thứ 8 trên `unsafe_depth_`: **không tới được ngoài `unsafe`**,
còn trong `unsafe` interpreter dùng nó có chủ đích (comment `1797-1803`); thuộc I4, không I3b.

Tổng cộng **8** chỗ đọc `unsafe_depth_` để chặn kiểm tra. I3b gỡ **5** (B1×4 + B2);
còn lại `2149`/`2411` (C1, `unverified` chạy lại) và `1805` (chờ I4). `1852` không nằm trong 8:
nó đặt cờ `in_unsafe` cho codegen (C2), vẫn giữ nguyên.

### 3.3. Stride viết cứng (lý do P4)

| Record | Stride | Site |
|---|---|---|
| `HExpr` / `HStmt` | 152 / 136 | `hir_builder.vyn:380` / `:383` |
| `AExpr` / `AStmt` | 176 / 136 | `parser.vyn:383` / `:384` |
| `AFunction` | 248 | `parser.vyn:372`, `:399` |
| `BorrowState` / `ActiveRef` | 24 / 32 | `mir_builder.vyn:722` / `:727` |

`sizeof` không tin được ở đây: `selfedgeprobe.vyn:49-54` ghi rõ nó báo thiếu với struct
lồng import. Thêm field mà quên literal → ghi lẫn record kế tiếp, **golden không bắt được**.

---

## 4. Bảng bước

| Mã | Tên | Sản phẩm | Breaking? | Không làm |
|---|---|---|---|---|
| **I0** ✅ | Đóng dấu 0.6 + baseline (tag `0.6.0`) | bump `0.6.0` (`buildinfo.vyn:19` + `build.ps1:52`), tag `0.6.0`, mở `I_NOTES.md` | — | không sửa code |
| **I1** ✅ | Hợp đồng ngôn ngữ 0.7.1 | `spec/vyn07.md` (link) + `spec/dropped.md` nâng *Accepted* (nguồn duy nhất) | có (bind mới) | không implement cả 8 cấu trúc |
| **I1b** ✅ | Bốn lỗi layout lộ ra khi làm I1 | `lower_new` (vptr), guard đệ quy, `layout_struct`, `max_align_t`; 4 fixture | có (`sizeof` của struct kế thừa đổi) | không mở lại base-walk `MStruct.bnames` |
| **I1c** ✅ | Năm lỗ hổng bốn review I1b chỉ ra | `layout_spec` phẳng, `cvis_` theo chỉ số toàn cục, init-list vptr, `new` template-id, depth>64; 4 fixture | có (`sizeof` của specialization đổi) | không đổi ABI `max_align_t`, không sửa `sizeof(A[N])` |
| **I1d-1** | Vtable của specialization trỏ hàm base | cờ `is_virtual`/`vtable_of` cho method spec; 1 fixture | không | không đổi mã mangle, không resolve `detail` của vtable |
| **I1d-2** | `mangle_args` bỏ template argument lồng nhau | mangle đệ quy `<...>`; 2 fixture | có (tên IR + chẩn đoán đổi) | không đổi cách mangle primitive |
| **I1d-3** | Base và field khai báo bằng template-id | `push_base`/`substitute_type` resolve base; member access compose, `resolve_template_struct_type` ở field type; 2 fixture | không | không sửa cách parser đọc `:` |
| **I1d-4** | Init-list đếm theo field riêng, emitter theo danh sách phẳng | danh sách phẳng ở HIR; 2 fixture | không | không hỗ trợ skip-field (C++ cho phép) |
| **I1d-5** | `type_size` thiếu enum/`nullptr_t`/alias mangled | 4 nhánh + tra map; 3 fixture | không | không đổi `sizeof(A[N])`, không đổi ABI `max_align_t` |
| **I1d-6** | Đường specialization không có guard đệ quy | `spc_flat_` + `walk_by_value(gidx)`; 2 fixture | không | không thêm diagnostic mới |
| **I1d-7** | Access-control/`static_cast` thiếu, `.` trên con trỏ, mangle `detail::` | diagnostic nguồn; 4 fixture | có (code đang biên dịch sai sẽ bị từ chối) | không hỗ trợ access-control đầy đủ (`protected`, `friend`) |
| **I1d-8** | Chốt phần để lại (không sửa) | 2 fixture `hir/type/sizeof_*.vyn` pin `sizeof` = cỡ phần tử và ABI `max_align_t` 16/16; mục trong `spec/vyn07.md` | không | không sửa hành vi |
| **I1d-11** | Mangling chưa đi qua specialization: hàm của spec không mangle được, cờ constructor so literal nên `.vym` sinh hàm không tên | ghi + 2 dạng probe trong mục `I1d-11`; mục gạch thứ năm `spec/deferred.md` §2.3 | không (không đổi code) | không đổi tên symbol — việc của **I11** (ABI nguồn) |
| **I2** ✅ | Đo trước khi sửa | `--audit-unsafe`, `--audit-mir-after-hir-error`, `audit_unsafe.ps1`, 3 số trong `I_NOTES.md` | — | không đổi ngôn ngữ, không sửa guard |
| **I3** ✅ | `unverified { }` (đã ship qua `O3` trong 0.7.0) | keyword + block + suppress tại 5 site B | — (thêm mới) | không đổi codegen, không đụng C1/C2 |
| **I3b** | Tước B1/B2 khỏi `unsafe` | gỡ 5 guard + migrate selfhost/std | **có, lớn** | không đụng C1/C2, không đổi `unverified` |
| **I4** | Chốt 3 lỗ hổng (pin hành vi) | `has_mutable`, `check_store`, C2 = nợ có tên | không (chỉ pin/xoá code chết) | không đổi counter, không sửa C2 |
| **I5** | Std ↔ docs khớp | bảng 13 module ↔ trang; cập nhật 2 trang ownership | không | không viết module mới |
| **I6** | Phát hành 0.7.1 | bump `0.7.1`, `CHANGELOG.md`, README, tag | — | không đổi ngôn ngữ sau I3b |

**Thứ tự**: I0 → I1 → I1b → I1c → I2 → I3 → I3b → I4 → I5 → I6.
I1b chen vào ngay sau I1 vì nó sửa đúng đường mà I1 vừa thống nhất; nó độc lập với
I2/I3 nên có thể hoãn, nhưng **phải** xong trước I6. I1c đóng nốt các lỗ hổng mà
bốn review của I1b chỉ ra, nên đứng ngay sau I1b.
**I1d** là tám bước của vòng review thứ hai (bốn model, sau I1c). Chúng độc lập
về phạm vi nên chạy tuần tự từng bước một gate; I1d-2/3/5 là phần thay đổi
ngữ nghĩa, I1d-7 sinh chẩn đoán mới, I1d-8 chỉ pin hành vi. Cả tám đều xong
trước I2 vì I2 đo `unsafe` trên đúng code này. `I1d-11` là phần **ghi lại
không sửa** (mangling spec — thuộc gói ABI `I11`), nên không chen vào thứ tự gate.
I2 **phải** trước I3b: không có số đo thì không biết wave migrate lớn cỡ nào.
I3 **phải** trước I3b: tước B1/B2 khỏi `unsafe` chỉ an toàn khi đã có chỗ để migrate sang.

---

## 5. Chi tiết từng bước

### I0 — Đóng dấu 0.6 và chụp baseline

1. Đóng dấu dòng 0.6 (**của H10**): `buildinfo.vyn:19` và `build.ps1:52` → `0.6.0`,
   kèm comment `build.ps1:23`/`:40` và ví dụ ở `bootstrap/README.md:46`; tag `0.6.0`
   (chỉ khi user đồng ý).
2. `build.ps1 -SelfLink -Golden` → ghi số check, số fixture, SHA self-link, stage1 == stage2.
3. `check_repro.ps1` → ghi kết quả.
4. Tạo `selfhost/I_NOTES.md` (format `H10_NOTES.md`): mỗi mục có số + `file:dòng`.

**Gate**: 4 số khớp §3. **Không làm**: không sửa code, không sửa golden.

### I1 — Hợp đồng ngôn ngữ 0.7.1

**Một nguồn sự thật**: [spec/dropped.md](file:///d:/project/Vyn/ivyc/spec/dropped.md) giữ **danh sách drop**
(nâng *Draft* → *Accepted*, mỗi mục có lý do + thay thế + fixture). `spec/vyn07.md`
**chỉ link** sang, không chép lại nội dung — tránh hai nguồn lệch nhau.

| Cấu trúc | Site | Quyết định | Ghi chú |
|---|---|---|---|
| `static_assert` | `parser.vyn:3617`, `hir_builder.vyn:5317` | **implement** | kiểm tra biểu thức hằng ở HIR; không đụng MIR/codegen |
| trừ con trỏ | `hir_builder.vyn:6970`, `emitter.vyn:3001` | **implement** | năng lực **A**: chỉ trong `unsafe`, kết quả theo phần tử |
| `union` | `parser.vyn:3439`, `:3382` | **drop** | struct có tag + `switch`; mở lại sau 1.0 nếu cần ABI |
| `constinit` | `parser.vyn:3445`, `:3390` | **drop** | `const` + khởi tạo bằng hằng |
| `try`/`catch`/`throw` | `parser.vyn:3560`, `:3407` | **drop** | `expected<T,E>` (`std/expected.vyn`), `optional<T>` |
| `goto` / label | `parser.vyn:3552`, `:3415` | **drop** | tách vòng lặp thành hàm; `break`/`continue`/`return` đã đủ |
| `final` | `parser.vyn:4577` | **drop** | chưa từng tồn tại trong ngôn ngữ ⇒ không có gì để đo; không có devirtualize tường minh ở 0.7.1 |
| `using namespace` | `parser.vyn:4703` | **drop** | `import` tường minh; `using X = ...` vẫn giữ |

`final` và `constinit` **không** còn dòng *đo trước khi quyết*: chúng bị parser từ chối,
nên "đo" là vô nghĩa — chỉ có drop hoặc implement, và cả hai đã chốt ở trên.

Cách làm: dòng *drop* → viết lại câu báo lỗi cho đúng spec (tên tính năng + thay thế)
+ fixture chẩn đoán pin câu đó + một mục trong `dropped.md`. Dòng *implement* → fixture
dương (chạy đúng) + fixture âm (giá trị không phải hằng → lỗi sạch, đúng dòng/cột).

**Ngoài bảng 10 site**: hai cấu trúc bị parser từ chối bằng lỗi chung chứ không có thông điệp
`not supported` — **lambda/closure** và **function pointer** (đo bằng `--hir`: `auto f = []...`
và `int32 (*fp)(int32)` đều dừng ở parse). Cả hai **không phải bị loại**: self-host không cần
nên bị bỏ qua, chưa ai thiết kế. Chúng ghi ở [spec/deferred.md](file:///d:/project/Vyn/ivyc/spec/deferred.md),
tài liệu là *chờ thiết kế*, và quyết định implement thuộc 7.x (§8) — không thêm vào bảng 8 cấu trúc.

**Gate**: mọi site `not supported` còn lại — 11 site cho 6 cấu trúc drop (10 trong
`parser.vyn`: `union`/`constinit` mỗi cấu trúc hai chỗ khai báo + biểu thức, exceptions
và goto mỗi cấu trúc hai chỗ câu lệnh + biểu thức, `final`, `using namespace`; 1 ở
`hir_builder.vyn:6970` cho `p + q`) — đều có dòng trong bảng **và** fixture; hai dòng
*implement* có fixture dương + âm (`static_assert`, `p - q`); `dropped.md` là nguồn duy
nhất; không còn câu nào chứa `yet`.
**Không làm**: không implement cả 8; không đổi cú pháp đang chạy (vì vậy `T a(x)` vẫn
chỉ là mục *chưa thi hành* của `dropped.md` §3).

**Trạng thái (2026-12-01)**: xong — số đo và golden ở [selfhost/I_NOTES.md](file:///d:/project/Vyn/ivyc/selfhost/I_NOTES.md) §I1.

### I1b — Bốn lỗi layout lộ ra khi làm I1

I1 chốt "kích thước struct là layout emitter in ra". Đo lại chính đường đó thì lộ bốn lỗi
**có trước I1** — cùng một số đo trên stage1 của `46979ec` (trước I1) và của `185a495`,
nên không phải regression, nhưng cả bốn nằm đúng trên đường vừa thống nhất (kích thước,
`new`, `sizeof`, `p - q`) và phải đóng trước `I6`.

| # | Lỗi | Mức | Đo được | Gốc | Cách sửa |
|---|---|---|---|---|---|
| 1 | `new T(args)` ghi tham số đầu vào **slot vptr**, object trên heap không có vtable | **BLOCKER** | `new P(5); p->f()` → `-1073741819`; IR: `getelementptr %struct.P, ..., i32 0, i32 0` rồi `store i32 5` | `lower_new` (`emitter.vyn:4337-4360`) lặp index theo `MStruct.fields`, vốn **không có** vptr, còn kiểu in ra thì có; `init_vptr` chỉ chạy ở nhánh `alloca` | cộng 1 vào index khi `sd.is_poly` + `store ptr @_ZTV...` sau `zeroinitializer` |
| 2 | field **by-value tự tham chiếu** làm compiler tràn stack | MAJOR | `struct S { S s; int32 x; }; new S()` → compile `-1073741571` (`0xC00000FD`), IR dở dang `{ %struct.S, i32 }` | `sizeof_type` → `struct_size` (`emitter.vyn:1419`) ↔ `sizeof_align`/`struct_align` (`:1370`/`:1389`) đệ quy không guard, không visited set; HIR thoát được vì đọc mảng đã tính sẵn | chặn ở front end (kiểu chứa chính nó by-value), như C++ — gọn hơn guard trong emitter |
| 3 | `sizeof()` fold vẫn tính **base subobject** | MAJOR | `sizeof(PolyD)` = 32, trong khi `%struct.PolyD` = `{ ptr, i32, i32 }` = 16 | `layout_struct` (`hir_builder.vyn:1550`) cộng dồn base + vptr từng tầng, ngược với kiểu đã flatten | dùng danh sách field đã flatten, cùng nguồn với `%struct` |
| 4 | `max_align_t` in `i8` nhưng sized 8 | MINOR | `struct S { max_align_t m; int8 b; }` → `(&s + 1) - &s` = 0: GEP stride 2, `sdiv i64 ..., 16` | `llvm_type` (`emitter.vyn:1288`) hard-code `i8`, `sizeof_type`/`sizeof_align` coi là 8 | in kiểu thật và cho `sizeof` khớp kiểu đó |

Thứ tự nên làm: **1 → 3 → 4 → 2**. #1 là crash runtime duy nhất trong bốn; #3 là chỗ
duy nhất còn `sizeof` ≠ layout in ra, nên sửa cùng lúc với #4 (cùng một nguồn kích thước);
#2 chỉ là chẩn đoán, không ảnh hưởng layout hợp lệ.

**Gate**: mỗi lỗi một fixture riêng (`codegen/256`…`258`) — #1, #3, #4 là fixture dương
(chạy đúng), #2 là fixture âm (lỗi sạch, đúng dòng/cột); `build.ps1 -SelfLink -Golden` xanh,
mỗi fixture `codegen/` liên kết thêm 13 record và 14 check. #3 bless lại các fixture có
`static_assert(sizeof(...))` trên struct kế thừa; #4 bless lại record của fixture duy nhất
nhắc `max_align_t` và `std-vym` nếu kiểu đổi.
**Không làm**: không mở lại `MStruct.bnames` (base không phải subobject của kiểu in ra —
I1 round 4 đã chốt); không đổi layout của struct **không** kế thừa; không đụng `unsafe`/borrow
(I3b).

**Trạng thái (2026-12-01): xong** — bốn lỗi đã đóng, số đo và golden ở
[selfhost/I_NOTES.md](file:///d:/project/Vyn/ivyc/selfhost/I_NOTES.md) §I1 (round 6); mục
*Caveats* của PR #2 đã gỡ bốn mục này. Fixture: `codegen/256_new_poly_args.vyn`,
`257_sizeof_layout.vyn`, `258_max_align_t.vyn`,
`hir/type/e_56_struct_contains_itself.vyn`; gate `13404` check / `1134` fixture,
`298` link. Chín fixture cũ bless lại `-Reason I1b` (tám fixture `new` + `15_sizeof_struct_virtual_base`).

### I1c — Năm lỗ hổng bốn review I1b chỉ ra

Bốn review độc lập — DeepSeek V4.1 Flash, GPT-6 Luna, Claude Haiku 5.5,
DeepAI Cyber (`reasoning_effort=medium`) — đều kết luận I1b *needs work*.
Ba lỗi được ≥2 model chỉ ra và đo lại được trên stage1 của `77ccb3b`; hai lỗi
còn lại chỉ đọc code. Không fixture I1b nào phủ chúng: round 6 chỉ đo
`layout_struct` và `new` không template.

| # | Lỗi | Đo được | Gốc | Cách sửa |
|---|---|---|---|---|
| 1 | `layout_spec` cộng nguyên base subobject | `sizeof(D<int32>)` = 32, stride = 16 | `layout_spec` (`hir_builder.vyn:9446`) tự lặp base + field riêng | dựng `flat_off_`/`flat_align_` rồi `add_flat_fields(gidx, 0)` như `layout_struct` |
| 2 | `cvis_` cấp `nstructs+1` nhưng index bằng `nstructs+k` | spec thứ hai ghi quá khối (đọc code) | `find_struct` trả `n+k` (`:2087`); `walk_by_value` ghi `cvis_[fi]` | cấp `nstructs + ntoks + 17`, zero cùng dải (`:446`) |
| 3 | Init-list ghi phần tử 0 vào slot vptr | `P p = {5}`: `p.id()+p.x` = 7, `x` mất | `lower_init_list_into` (`emitter.vyn:4415`) không `init_vptr`, GEP index 0 | gọi `init_vptr` sau `zeroinitializer`, cộng `slot_base` khi `is_poly` |
| 4 | `new Box<int32>(7)` giữ kiểu chưa resolve | type error `Box<int32_t>*` ← `Box*` | `build_new` (`hir_builder.vyn:7569`) copy `a.type` | `resolve_alias` + `resolve_template_struct_type` trước khi tăng `ptr_depth` |
| 5 | Cạnh base trỏ lại struct trên đường đi; depth>64 cắt im lặng | đọc code: `st != 0` return (`:1646`); `:1599` | như cột gốc | `st == 1` → `err_struct_contains_itself`; depth>64 → `err_struct_nests_too_deep` (`:1043`) |

**Không làm**: không đổi `max_align_t` (đã ghi ABI MSVC 8/8 vào `spec/vyn07.md`
§3), không sửa `sizeof(A[N])` — lỗi cũ, tách khỏi phạm vi I1c; không đổi layout
struct không template.

**Gate**: bốn fixture mới — `codegen/259_new_template_args.vyn`,
`260_sizeof_spec_layout.vyn`, `261_init_list_poly.vyn`,
`hir/type/e_57_cycle_via_spec.vyn`; cuối cùng `13457` check / `1138` fixture /
`301` link, stage1/2/self-link `F0EF4FF5…669F`.

### I1d — Mười lỗi vòng review thứ hai chỉ ra

Bốn model — DeepSeek V4.1 Flash, GPT-6 Luna, Claude Haiku 5.5, DeepAI Cyber
(`reasoning_effort=medium`) — review lại `487fbb1` (sau I1c). Mười lỗi đã được
đo trên stage1 của chính commit đó. DeepSeek và Cyber còn tái hiện các mục của
mình trên stage1 `i1b5`, nên không mục nào do I1c gây ra — I1d-4 là phần còn
sót của fix `slot_base`, không phải hồi quy. Chúng lọt qua bốn vòng I1/I1b/I1c vì
mỗi vòng chỉ đo một nhánh: struct thường, hoặc specialization không lồng, hoặc
không có base template-id.

Chia tám bước, mỗi bước một fixture đo được và một lần gate. Không bước nào phụ
thuộc bước sau, nên thứ tự 1→8 là an toàn nhất: 1–2 sửa vtable và tên (nền cho
3), 3 sửa kiểu (nền cho 6), 4 và 5 độc lập, 6 dùng lại mangle của 2, 7 gom các
chẩn đoán đo được nhưng không phải layout, 8 chốt phần cố ý để lại.

| Mã | Lỗi | Đo trên `487fbb1` | File:line |
|---|---|---|---|
| **I1d-1** | Method của specialization không được đánh `is_virtual`/`vtable_of`, MIR chỉ đưa method vào vtable khi có cờ, nên vtable của spec chỉ toàn slot base | `PB& r = d; r.f()` → **1** (base) thay vì 2; `@_ZTVD_int32_t_` trỏ `PB::f` (tên symbol là ABI tự chế — xem ghi chú dưới bảng) | `hir_builder.vyn:9869` (thiếu khối như `:4014-4019`); MIR `4086` |
| **I1d-2** | `mangle_args` chỉ ghi `a.base`, bỏ argument lồng nhau, nên `H<W<int32>>` và `H<W<int64>>` dùng chung một specialization | cùng lúc khai báo hai cái: IR chỉ có `%struct.H_W_ = { %struct.W_int32_t_, i32 }`; `W<W<int32>>` → `%struct.W_W_ = type { %struct.W_W_ }` → LLVM `is recursive` | `hir_builder.vyn:8881`; biểu thức `W<W<..>>` ở `:9701`/`map_set` |
| **I1d-3a** | Base khai báo bằng template-id làm mất base im lặng | `struct X : D<int32> { int32 z; }` → `%struct.X = type { i32 }`; `sizeof(X)` = 4; `x.a` → `no member 'a'` | parser `parser.vyn:4596` (`push_base(bt.base)`); `hir_builder.vyn:9719` không có `tpl_args` để resolve |
| **I1d-3b** | Field khai báo bằng template-id không resolve khi truy cập | `Holder{Box<int32> b;}`; `h.b.v = 2` → `'Box' is not a struct type` | `hir_builder.vyn:5648` trả `resolve_alias` |
| **I1d-4** | Init-list đếm theo field *riêng*, emitter ghi theo danh sách *phẳng* base-trước | `DD : B {a,a2,b,b2}`; `DD x = {7}` → `a`=7, `b`=0 (exit 1); `{.b=7}` ghi vào `a`; `{1,2}` → `too many initializers` | HIR `4709`/`4792` (`sd.nfields`, `sd.fields[target]`); emitter `4460` (`MStruct.fields`) |
| **I1d-5a** | `type_size` không có nhánh enum, mọi enum là 4 byte | `sizeof(E8:int8)` = **4**; `struct{int8;Small}` `sizeof` 8 nhưng stride **2**; `sizeof(E8)+sizeof(int8)` = **5** (phải 2) | `hir_builder.vyn:1525-1572` (emitter có nhánh ở `1341`) |
| **I1d-5b** | `type_size` không có `nullptr_t`: 4 byte trong khi là `ptr` | `sizeof(nullptr_t)` = **4**; `struct NS{nullptr_t;int32}` `sizeof` 8 nhưng stride **16** | cùng bảng |
| **I1d-5c** | Tên specialization mangled không resolve được trong `type_size`/`type_align`, nên field kiểu spec có thể rơi về 4 | đọc code; cùng gốc với I1d-5a/b | `find_struct` (`:2105-2129`) bỏ qua `spc_*` |
| **I1d-6** | Đường specialization không đi qua `walk_by_value` và `add_flat_fields` không phải reentrant, nên (a) spec tự chứa lọt tới LLVM, (b) sub-spec đang layout đọc size 0 → 4 | `Node<T>{Node<T> next;}` → LLVM `struct.Node_int32_t_ is recursive`; `A{i64; W<W<i32>>}` → `contains itself by value` (chặn nhầm) | `hir_builder.vyn:9486-9490` (`flat_off_` dùng chung), `:1638` (`cvis_`), `:9765` không gọi `walk_by_value` |
| **I1d-7a** | `private`/`protected` không được kiểm | `o.x` và `o.p()` trên member `private` biên dịch và chạy | AST có `is_private` (`ast.vyn:236`); `find_struct_range` (`:2146`) gắn vào `empty_struct()` (`:2166-2182`) |
| **I1d-7b** | `static_cast<D*>(pb)` không compile khi `D : PB` | `cannot convert` ở cả struct thường lẫn spec | nhánh `static_cast` trong `build_cast` |
| **I1d-7c** | `.` trên một con trỏ được HIR chấp nhận, emitter in GEP sai kiểu | `Cnt* p; p.v` → LLVM `invalid getelementptr indices` (`i32 0, i32 0` trên `ptr`) | `hir_builder.vyn:5626-5633`; `emitter.vyn:2685` |
| **I1d-7d** | Method có thân nằm trong `detail::` không được mangle/emit | method `private` lồng namespace → `LNK2001: unresolved external symbol` | `hir_builder.vyn:5648-5649` + danh sách `MStruct.nmethods` |
| **I1d-8** | Không sửa: `sizeof(A[N])` = size phần tử; `max_align_t` = 16/16 (LLVM x64) vs MSVC 8/8 | `sizeof(xs)` cho `int32 xs[3]` = 4 (dạng `sizeof(int32[3])` parser từ chối); đã ghi caveat ABI | `emitter.vyn:1349-1357`, `hir_builder.vyn:1629-1633` (thứ tự struct trước array) |

#### I1d-1 — Vtable của specialization trỏ hàm base

`instantiate_struct_template` tạo method bằng `add_function_at` rồi
`finish_function`, không copy khối `isv` của `build_method_signature`
(`:4007-4019`): `is_virtual`/`pure`/`vtable_of` giữ 0/`""`. MIR chỉ đưa một hàm
vào vtable khi `is_virtual != 0 && seq(vtable_of, hs.name)` (`mir_builder.vyn:4086`),
nên vtable của spec đúng bằng các slot copy từ base (`:4057-4079`) — override
của spec không bao giờ vào, và `struct.vn` vẫn > 0 nên call vẫn dispatch, vào
hàm base. Symptom phụ: pure virtual trong template → slot trỏ hàm chưa định
nghĩa → `LNK2001`; destructor của spec cũng không vào vtable.

- Sửa: khối cờ sau `finish_function` (`hir_builder.vyn:9943-9973`) đặt
 `is_virtual`/`is_pure`/`vtable_of` của method spec như `:4007-4019`, cộng nhận
 override **thiếu `virtual`**: `spec_overrides_base` (`:9694`) đi chuỗi base của
 template, so tên trần và kiểu tham số AST (`spec_same_params`, `:9655`). Thứ tự
 slot không đổi — `vtable_put` thay slot cùng tên trần rồi mới nối thêm.
- Fixture: `codegen/262_spec_dispatch.vyn` — `D<T> : PB` có `virtual`, `E<T> : PB`
 không có, `F<T> : PB` chỉ có method không override (`extra`) và overload khác
 tham số (`id(int32)`).
- Gate: `sizeof`/layout không đổi; vtable của `F` vẫn đúng hai slot base.

**Trạng thái (2026-12-02): xong** — `@_ZTVD_int32_t_` slot 0 từ `PB::id` thành
`D_int32_t_::id`, `E` như vậy dù không viết `virtual`, `F` vẫn `[PB::id, PB::val]`
nên `extra`/`id(int32)` không chiếm slot. Golden: +13 record của fixture mới;
`13471` check / `1139` fixture / `302` link, stage1/2/self-link
`24F70AAFCB4892E7E7E07D52805AB26DA913AAAB8D18DC37B73588789EEA0188`.

#### I1d-2 — Mangle bỏ template argument lồng nhau

`mangle_args` (`:8918`) in `a.base` rồi `unsigned`/`const`/`*`, không in
`a.tpl_n`/`a.tpl_args`, nên argument là template-id bị cắt còn tên trần:
`W<Box<int32>>` và `W<Box<int64>>` cùng thành `W_Box_`; `find_spec` (`:9656`)
trả cache của cái tạo trước. Hệ quả: một `%struct.` cho hai kiểu khác kích
thước — ghi 8 byte vào field 4 byte, không chẩn đoán. Biến thể cùng gốc:
`W<W<int32>>` → tên `W_W_`, field `T v` tra map ra chính spec đang dựng →
`%struct.W_W_ = type { %struct.W_W_ }` → LLVM `identified structure type ... is
recursive` (không có diagnostic ở mức nguồn).

- Sửa: `mangle_one` (`:8883`) in `a.base`, rồi `<`…`>` lồng khi `tpl_n > 0`,
  rồi mới tới `unsigned`/`const`/`*`; `mangle_args` gọi nó cho từng
  argument. Dạng phẳng của primitive giữ nguyên.
- Hai chỗ tra map (`resolve_alias` `:1840`, `substitute_type` `:8962`) chỉ
  thay entry khi type **không** có argument (`tpl_n == 0`): `Box` trần là
  injected-class-name của spec đang dựng, còn `Box<int32>` là kiểu khác và
  phải giữ argument. Một spec chứa chính nó (`Box<T> other` trong `Box<T>`)
  được `resolve_template_struct_type` (`:10083`) trả về tên spec qua stack
  `bld_` (`:9848` push) thay vì instantiate lại — nếu không thì đệ quy vô
  hạn, vì `find_spec` chưa có entry khi các field đang dựng.
- Fixture: `codegen/263_spec_mangle_nested.vyn` (hai `H<W<i32>>`/`H<W<i64>>`
  cùng tồn tại, `sizeof` 8/16, ghi/đọc giá trị 64-bit) và
  `264_spec_nested_spec.vyn` (`W<W<int32>>`, `sizeof` = 4).
- Gate: tên mangled trong `--llvm` của fixture mới; ba fixture cũ dùng
  template-id lồng đổi tên trong dump — `hir/template/05_nested_specialization.vyn`
  (`Box<Box>` → `Box<Box<int32_t>>`), `codegen/212_template_struct_nested.vyn`
  và `codegen/h10_P1_nested_template_id.vyn` (cùng `Wrap<Box<int32_t>>`); cả
  ba được re-bless, mọi fixture còn lại không đổi.
- Rủi ro: `find_spec` cache theo tên — nếu hai tên khác nhau sinh cùng spec
  thì có hai slot; chấp nhận (giống C++), vì tên khác nghĩa là kiểu khác.

**Trạng thái (2026-12-03): xong** — `H<W<int32_t>>`/`H<W<int64_t>>` thành
hai specialization (`%struct.H_W_int32_t__` 8 byte, `%struct.H_W_int64_t__`
16 byte), `sizeof` 8/16 và giá trị 64-bit đọc lại đúng; `W<W<int32_t>>`
cho `%struct.W_W_int32_t__ = type { %struct.W_int32_t_ }` (`sizeof` 4) thay
cho struct tự chứa, `W<W<int64_t>>` tương tự (8 byte). Golden: +13 record
mỗi fixture mới, ba fixture cũ đổi 12 record; `13499` check / `1141`
fixture / `304` link, stage1/2/self-link `418E451D089F32214066EF6599E272DEA33A40584BE0F39513870CBAC7E3B618`.

#### I1d-3 — Base và field khai báo bằng template-id
Parser giữ `bt.tpl_args` trong `AType` nhưng `bpool_` (`:224`) là `long*` và
`push_base`/`base_at` (`:2120`) chỉ đi qua `const char*`, nên bảng base của
AST rơi về tên trần `D`. `build_structs` (`:4067`) tra `find_struct` với tên
trần, không có struct `D`, nên `walk_by_value` không thấy base: `%struct.X`
chỉ còn field riêng (`{ i32 }`), `sizeof` = 4, mọi member kế thừa báo
`no member`. Cùng gốc, field khai báo bằng template-id (`Box<int32> b;`)
được member access (`:5658`) trả `resolve_alias` nên `bt.base` là `Box`;
`h.b.v` báo `'Box' is not a struct type`. Trong
`instantiate_struct_template` (`:9854`) base cũng được chép lại từ
`base_name_` thay vì từ `bpool_`, nên `template <typename U> struct E : D<U>`
mất argument của `U` và `E<int32>` không có field base.

- Sửa 3a: `bpool_` thành `AType*` (48 byte mỗi entry); `push_base(AType)`,
 `base_type_at(long)` (bounds-check, entry rỗng khi ngoài range), `base_at`
 giữ kiểu trả `const char*` cho người đọc cũ, `set_base` ghi lại base đã
 resolve. Call site `:4596` thành `this.push_base(bt);`.
- `build_structs`: trước `walk_by_value(i)` resolve từng base qua
 `substitute_type(resolve_alias(base), gmap_base_)` rồi
 `resolve_template_struct_type` và `set_base` — layout, member lookup và
 base export cùng thấy một tên spec.
- `instantiate_struct_template`: base bắt đầu từ
 `base_type_at(tpl.bstart + bk)` rồi substitute + resolve và `push_base(bt)`;
 base viết bằng tham số template nhận đúng spec.
- Member access: `e.type` của field dùng `resolve_template_struct_type` để
 node giữ tên spec, không cắt còn `Box`; MIR/emitter mới tìm được struct.
- Fixture: `codegen/265_spec_as_base.vyn` (`struct X : D<int32>`, field kế
 thừa, `x.id()`, mảng `X[2]`, `Holder { D<int32> d; }` cho đường field
 template-id) và `codegen/266_template_base_param.vyn` (`E<U> : D<U>`,
 `sizeof(D<int32>)` = 16, `sizeof(E<int32>)` = 24 — 20 byte field, align 8
 → 24, stride mảng 24).
- Gate: `--llvm` của 265/266 có `%struct.D_int32_t_`; mọi fixture cũ không
 đổi; hai fixture mới được re-bless.
- Rủi ro: không đổi cách tính layout, chỉ export đúng kiểu; spec làm base
 vẫn không có RTTI slot theo ghi chú ABI.

**Trạng thái (2026-12-03): xong** — `struct X : D<int32_t_>` có
`%struct.X = type { i32, i32 }` (`sizeof` 8), `x.v` = 5 và `x.id()` = 5, mảng
`X[2]` stride 8; `Holder { D<int32_t_> d; }` cho
`%struct.Holder = type { %struct.D_int32_t_ }` với `h.d.v` = 11;
`E<int32_t_> : D<int32_t_>` cho `%struct.E_int32_t_ = type { i32, i64, i32 }`
(`sizeof` 24 — 20 byte field align 8 —, stride mảng 24, `x.b` đọc lại
9000000000 dạng 64-bit). Golden: +13 record mỗi fixture mới, mọi record cũ
không đổi; `13527` check / `1143` fixture / `306` link, stage1/2/self-link
`22F5FFB7146E7073AA748790A59C805B89E1275EE6DC181944044E5AA8D4F1FD`.

#### I1d-4 — Init-list: danh sách phẳng ở HIR

HIR `build_struct_init` giữ `nf = sd.nfields` và `tf = sd.fields[target]` của
chính struct (`:4709`, `:4792`), còn emitter ghi theo `MStruct.fields`, đã phẳng
base-trước (`push_hfields`, `mir_builder.vyn:3844`). Hai danh sách chỉ trùng khi
struct không có base — đúng điều fixture I1c đo. Với base, `DD x = {7}` ghi 7
vào field của base, `{.b=7}` ghi vào `a`, và `{1,2}` bị báo `too many
initializers` dù còn 2 field.

- Sửa: dựng danh sách phẳng trong HIR (cùng thứ tự `add_flat_fields`: base
  depth-first rồi field riêng) và dùng nó cho cả `nf`, `ilini_` và `sd.fields[target]`.
  Designator tra tên trên danh sách phẳng.
- Fixture: `codegen/267_init_list_base.vyn` (kế thừa 2 field, positional +
  designated, giá trị runtime) và `268_init_list_base_poly.vyn` (base đa hình,
  index +1 đúng).
- Gate: record của hai fixture mới; I1c `261_init_list_poly.vyn` phải giữ nguyên.

**Trạng thái (2026-12-03): xong** — `X x = {5, 7}` cho `x.v` = 5 / `x.k` = 7,
`{.v = 3, .k = 9}` ghi đúng hai field, `{.k = 4}` để `v` = 0; `Q q = {4, 6}`
trên base đa hình ghi `v`/`k` tại GEP index 1/2 và `q.id()` = 4. Golden:
fixture 1143 → 1145, link 306 → 308, +13 record mỗi fixture, không record cũ
nào đổi; gate `13555` check / `1145` fixture, stage 1, stage 2 và self-link
trùng (`E275EE0B...DEB6A1`), CI xanh. I_NOTES round 11; nested init-list
(`H h = {{11}}`) không parse được và thứ tự designator chưa bị ép — ghi ở
Limits, ngoài phạm vi I1d-4.

#### I1d-5 — `type_size` thiếu enum, `nullptr_t`, tên mangled

Ba nhánh thiếu trong bảng kích thước HIR (`:1525-1572`), cả ba làm `sizeof`
lệch `%struct` và bước nhảy con trỏ:

1. **enum** — không có `find_enum`, mọi enum rơi về 4. `enum E8 : int8` → 4
   (phải 1) và `sizeof(E8)+sizeof(int8)` = 5. Emitter đã đúng từ `:1341`.
2. **`nullptr_t`** — là `ptr` (8) nhưng không có nhánh → 4; `struct
   {nullptr_t;int32}` in 16 byte nhưng `sizeof` 8.
3. **tên mangled** — `find_struct` bỏ qua `spc_*`, nên khi field giữ tên đã
   mangled thì `type_size` rơi về 4 (cùng họ với I1d-6b; sửa resolve trước để
   điều kiện này không xảy ra, tra map là hàng rào cuối).

- Sửa: thêm nhánh enum (`underlying`), `nullptr_t` → 8, và `find_struct`/
  `type_size` tra thêm `find_spec` cho tên mangled.
- Fixture: `codegen/269_enum_size.vyn` (`E8`/`E64`, struct chứa enum, stride),
  `270_nullptr_size.vyn` (`sizeof(nullptr_t)`, stride của struct chứa nó).
  (Case 3 không có fixture riêng: sau I1d-3 nó không còn đường tới.)
- Gate: `sizeof` của fixture enum dùng bảng HIR, nên record `--hir` cũng đổi.

**Trạng thái (2026-12-03): xong** — `sizeof(E8 : int8)` = 1,
`sizeof(E64 : int64)` = 8, `sizeof(S { E8; int8 })` = 2,
`sizeof(T { E64; int32 })` = 16, `sizeof(nullptr_t)` = 8,
`sizeof(N { nullptr_t; int32 })` = 16; `S[2]` stride 2, `N[2]` stride 16.
Case 3 không cần code: `find_struct` (`:2179`) đã quét `spc_name_` từ I1d-1
(`sizeof(W<int64>)` = 16, `sizeof(H { W<int64> w; int32 k; })` = 24), nên thêm
`find_spec` vào `type_size` là code chết — ghi ở I_NOTES round 12. Golden:
1145 → 1147, link 308 → 310, +14 check mỗi fixture, không record cũ nào đổi;
gate `13583` check / `1147` fixture, stage 1, stage 2 và self-link trùng
(`AA78EF51...484F7E`), CI xanh.

#### I1d-6 — Guard đệ quy cho specialization

`walk_by_value` chỉ chạy trong `build_structs` trên struct AST (`:4057`), không
chạy cho `spc_*`, và `add_flat_fields` (`:1598`) dùng **một** cặp
`flat_off_`/`flat_align_` dùng chung nên không reentrant: sub-spec đang được
layout đọc `spc_size_`=0 (hoặc 4), và spec tự chứa không bị phát hiện. Hai
biểu hiện đã đo: (a) `Node<T>{Node<T> next;}` tới LLVM rồi chết `is recursive`;
(b) `struct A { int64 a; W<W<int32>> w; }` bị báo `contains itself by value`
nhầm (qua gốc mangle I1d-2).

- Sửa: `spc_flat_` là **mảng** theo `gidx` (hoặc đẩy offset/align thành tham
  số), mỗi lời gọi `layout_spec` dùng cục bộ của mình, và gọi
  `walk_by_value(gidx)` trước `layout_spec` — `cvis_` đã cấp cho dải `n+k` từ
  I1c, base/field của spec resolve được cùng một hàm.
- Fixture: `hir/type/e_58_self_spec.vyn` (`Node<T>` tự chứa → `contains itself
  by value` ở mức nguồn) và `codegen/271_spec_field_spec.vyn` (spec lồng trong
  spec, `sizeof` = 16, ghi/đọc).
- Điều kiện xong: (a) probe `W<W<int32>>` và `Node<T>` không còn đi tới LLVM;
  (b) `A` ở I1d-6b biên dịch và `sizeof` = 16.

**Trạng thái (2026-12-03): xong** — `layout_spec` (`:9576`) gọi
`walk_by_value(gidx)` trước khi tính size, nên `Node<T> { T v; Node<T> next; }`
báo `struct 'Node<int32_t>' contains itself by value` tại field
(`e_58_self_spec.vyn:8:13`) thay vì đẩy
`%struct.Node_int32_t_ = { i32, %struct.Node_int32_t_ }` tới LLVM; hai probe
`Node<int32>`/`W<W<int32>>` không còn đi tới LLVM. Cặp `flat_off_`/`flat_align_`
được save/restore trong `layout_struct` (`:1825`-`:1829`) và `layout_spec`
(`:9631`-`:9635`) — chọn "mỗi lời gọi dùng cục bộ của mình" thay vì thêm mảng
`spc_flat_`. `W<W<int32>>` = 16, `struct A { int64; W<W<int32>> }` = 24,
`sizeof(Box<int32>)` = 16 (`{ i32, ptr }`), ghi/đọc đủ (fixture 271, 274). Case
(b) không tái hiện trên `3c1345f`: `A` biên dịch, `sizeof` = 16 — sửa
mangle-root I1d-2 đã đóng; ghi ở I_NOTES round 13. `05_own_type_field.vyn` đổi
ngữ nghĩa: `Box<T> other` giờ là lỗi nguồn, 8 record re-bless. Golden: 1147 →
1150 fixture, link 310 → 312; gate `13622` check / `1150` fixture,
stage 1, stage 2 và self-link trùng (`03BC50FE...EF3EF3`), CI xanh.


#### I1d-7 — Chẩn đoán còn thiếu (không phải layout)

Bốn lỗi chỉ sống ở mức chẩn đoán/kiểu, đo được nhưng không đụng `sizeof`:

1. `private`/`protected` không được kiểm (`o.x` trên member `private` chạy
   bình thường). Thông tin đã có: `AField.is_private` (`ast.vyn:236`) và
   `find_struct_range` (`:2146`) chỉ gắn vào bản ghi rỗng.
2. `static_cast<D*>(pb)` cho `D : PB` báo `cannot convert` (cả struct thường).
3. `p.member` với `p` là con trỏ: HIR nhận, LLVM chết `invalid getelementptr
   indices` — phải là diagnostic nguồn `use '->'`.
4. Method có thân trong `detail::` không được emit → `LNK2001`.

Mỗi mục sửa riêng, fixture riêng: `hir/type/e_59_private_member.vyn`,
`codegen/272_static_cast_base.vyn`, `hir/type/e_60_dot_on_pointer.vyn`,
`codegen/273_detail_vtable.vyn`. I1d-7 là breaking với code đang compile sai;
ghi vào `CHANGELOG` của I6.

**Trạng thái (2026-12-03): xong** — `AField` thêm `is_private`/`is_protected`
(`ast.vyn:207-208`), 88 byte (`module_io.vyn:765`, pool `parser.vyn:399`,
`hir_builder.vyn:551`, `:10058` cùng bước 88); `parse_struct_members`
(`parser.vyn:4408`) mặc định `class` là private và đóng dấu từng field
(`:4587-4588`). `build_member` từ chối field ngoài struct khai báo
(`hir_builder.vyn:5866`, `in_member_of` `:4315`): `Box::peek` vẫn đọc
`this.hidden`, còn `main` báo `'Box::hidden' is private` + cascade
`left-hand side of assignment is not assignable` (`e_59`, 4 dòng cho 2 field).
`static_cast` giữa con trỏ lớp liên quan nhận cả hai chiều qua
`is_base_or_derived` (`:2124`, `:7744-7750`), entry `build_cast` (`:7697`);
con trỏ không liên quan vẫn `cannot convert` (`272` chạy 0). `.` trên con trỏ
thành diagnostic nguồn `use '->'` (`:5842-5848`, `e_60`). Mục 4 không tái
hiện: parser không có `namespace`, struct tên `detail` có thân virtual vẫn
link và chạy (`273` trả 0) — ghi ở I_NOTES round 14. Access-control đầy đủ
(`protected` cross-class, `friend`) để I1d-8. Golden: 1154 fixture, 314 link; gate
`13672` check, stage 1/2 + self-link trùng (`A38FAA64...D7A`), CI xanh trên
`33e587c` (cả `pull_request` và `workflow_dispatch`). Breaking của
bước này đã ghi sớm vào
`CHANGELOG.md` §0.7.1 (mục `I1d-7`), theo yêu cầu chấp nhận breaking luôn
thay vì chờ `I6`.

#### I1d-8 — Phần cố ý để lại

Ba chỗ **không** sửa trong I1d, pin bằng fixture để không ai sửa nhầm về sau:

- `sizeof(A[N])` trả cỡ một phần tử (`emitter.vyn:1349-1357`, `hir_builder.vyn:1629-1633`
  đều kiểm struct trước array) — sửa đúng sẽ làm `sizeof` của array field trên
  stack tăng gấp N, phải làm cùng lúc với 
  array-field layout; tách khỏi I1d.
- `max_align_t` = 16/16 (LLVM x64) trong khi MSVC 8/8: caveat ABI đã ghi `spec/vyn07.md`
  §3, giữ nguyên.
- Access-control đầy đủ (`protected` cross-class, `friend`) không thuộc I1d-7.
- ABI nguồn (`_ZTV<struct>`, không RTTI, tên hàm kiểu MSVC trộn tên kiểu Itanium) là
  **vi phạm có chủ ý** cả hai ABI, đã ghi ở `spec/deferred.md` §2.3 và dòng 7.x;
  sửa riêng `_ZTV` thành tên Itanium đúng chuẩn mà không có RTTI chỉ đổi tên
  symbol, không mở được tương thích C++ — nên làm cùng gói ABI, không làm lẻ.

Fixture pin: `hir/type/sizeof_array.vyn` (kỳ vọng = cỡ phần tử, có chú thích
lý do), `hir/type/sizeof_max_align.vyn` (16/16).

**Trạng thái (2026-12-03): xong** — hai fixture pin, không đổi code:
`hir/type/sizeof_array.vyn` (`sizeof(xs)` cho `int32 xs[3]` = **4** = cỡ phần
tử; `sizeof(Pair ps[4])` = 8) và `hir/type/sizeof_max_align.vyn`
(`sizeof`/`alignof` `max_align_t` = 16, `{max_align_t, int8}` = 32). Đo lại
thì thấy dạng ở bảng `:320` — `sizeof(int32[3])` — **không viết được**:
`sizeof(<array type>)` là `expected ')' after sizeof type`, field mảng là
`expected ';' after field declaration`; chỉ biến cục bộ `T name[N]` mang
`array_size`. Fixture pin đúng cái đo được. Hướng khác từng nghi — phần tử
rộng hơn field đầu (`W ws[3]`, `sizeof(W)` = 16) — **không phải** lỗi: IR
là `alloca [3 x %struct.W]` và GEP `{i32 0, i32 k}`, bước nhảy đúng 16, `s8`/
`s9`/`s12` chạy 0. Golden 1154 → 1156 fixture, `314` link không đổi; gate
`13694` check, stage 1/2 + self-link trùng (`AC37335F...B690ED26`), CI
xanh trên `c94b0fe` (cả `pull_request` và `workflow_dispatch`).
Ghi ở I_NOTES round 15.

**Gate cho từng bước**: `build.ps1 -TempRoot <dir> -SelfLink -Golden` sau mỗi
bước; con số `checks`/`fixtures` tăng theo số fixture của bước đó. Chuỗi SHA
stage1/2/self-link phải khác bước trước (mỗi bước đổi code). Cập nhật bảng
này với số đo thật khi bước đó xong, giống cách I1b/I1c đã làm.


#### Bổ sung sau I1d — vòng review trên `3039f56`

Bốn model (luna, haiku, deepseek, cyber) và probe thủ công trên stage1 `i1-static-assert-ptr-sub`
(HEAD `3039f56`) tái hiện thêm các lỗi nằm trong phạm vi I1d-7 nhưng chưa được pin
bằng fixture I1d-7/I1d-8. Mục 2-6 đã sửa ở bước `I1d-9` (xem cuối mục), mục 9-10
là định dạng (đã dọn). Mục 1 đã có quyết định: giữ như C++, không tính offset
(lý do ở dưới). Vòng review thứ hai (năm model, trên `3342a0a`) thêm mục 11-13 —
ba đường ghi field còn lọt access check — đã sửa cùng nhánh này. Vòng review
thứ ba (bốn model trả lời, trên `8b6f71b`) thêm mục 14 — designator chọn field
của base thay vì của chính struct đích — cũng đã sửa.

1. **static_cast/lower_cast giữa pointer kế thừa bỏ qua offset subobject** —
   `hir_builder.vyn:7744-7750` so tên base bằng `is_base_or_derived` nhưng trả
   operand nguyên vẹn (`emitter.vyn:3110-3112`), nên `static_cast<B*>(&d)` cho
   `struct D : A, B` (và cả đơn kế thừa khi derived thêm vptr) để `B*` đứng
   tại subobject `A`, đọc/writes sai byte. Ngoài ra chuỗi `ptr_depth` bị bỏ qua:
   `static_cast<Derived**>(Base**)` được chấp nhận (chuỗi `Base** → Derived**`).
   **Quyết định (chủ dự án):** giữ đúng ngữ nghĩa C++ — phép ép không đổi địa
   chỉ, base coi như ở offset 0; không tính offset, không từ chối; upcast và
   downcast để sau. Cách lý giải đầu tiên ("trong `safe` không cầm được con trỏ
   thô nên không lách được kiểu") **sai** và đã bỏ: `safe` khai báo được `T*` là
   nhờ `unsafe { }`, còn `new` (`hir_builder.vyn:7774-7810`) và `delete`
   (`:7814-7828`) **không** có gate, `->` (`:5835-5841`) cũng không, nên một hàm
   `safe` vẫn tạo và lái được con trỏ mà chưa hề opt-out (ghi ở
   `CHANGELOG.md` §0.7.1, *Giới hạn còn lại*). Bản thân
   `static_cast` giữa hai con trỏ không đòi `unsafe` (`:7744-7762`); chỉ
   `reinterpret_cast`/C-style (`:7713`) và `const_cast` (`:7732`) mới đòi.
   Quyết định vì thế đứng trên ngữ nghĩa C++ (identity cast, base ở offset 0)
   chứ không trên lập luận an toàn của `safe`.
   Hệ quả chấp nhận: `struct D : A, B` (parser nhận danh sách base,
   `parser.vyn:4624-4645`; `add_flat_fields` xếp base lần lượt trên cùng một con
   trỏ offset, `hir_builder.vyn:1664-1697`, nên `B` nằm ở offset > 0) cast xuống
   base thứ hai vẫn trỏ vào `A`; `static_cast<Derived**>(Base**)` vẫn lọt; và
   `static_cast<D*>(42)` cũng lọt (`:7754-7755` gộp mọi `int` → con trỏ, C++ từ
   chối). Upcast/downcast chỉnh offset để sau, cùng lúc với mô hình kế thừa nhiều
   base; `CHANGELOG.md` §0.7.1 giữ nguyên caveat offset.
2. **Clone specialization mất access flag** (đã sửa) — `hir_builder.vyn:10136-10137`
   (copia `AField` chỉ type/name/line/col), nên field `private`/`protected` của struct
   template trở thành public sau specialization: `template <typename T> struct TB{private:T hidden;}; TB<int32> b; b.hidden = 1;` compile 0.
3. **`.vym` mất access flag** (đã sửa) — field từng được ghi chỉ `type:name`
   (`module_io.vyn:331-343`; nay `:344-352` thêm hậu tố `#p`/`#r`), nên import module
   rồi truy cập `private` field vẫn compile 0 (`pub.vym` ≡ `priv.vym`).
4. **Aggregate init không kiểm access** (đã sửa) — `hir_builder.vyn:5001-5007`: `Box b = {1,2,3}` với
   field private/protected được chấp nhận.
5. **Truy cập sai struct** (đã sửa) — access check dùng struct truy cập (`sd.name`), nên
   `D d; d.h` (h private trong B) báo `'D::h' is private`; derived struct đọc base
   private được. Nay kiểm và báo theo struct **khai báo** (`found_in_`). Đường
   aggregate giữ thêm bản ghi struct khai báo của từng field phẳng (`ffown_`),
   vì `flat_fields` chỉ copy `AField` — mục 13.
6. **Method của class từng gọi được từ ngoài** (đã sửa) — access label chỉ áp cho
   field: `class C{int32 x;}; C c; c.x` → `'C::x' is private` (default-private của
   class có hiệu lực) nhưng `class C{int32 secret(){...}}; C c; c.secret()` compile 0
   run 0. Nay nhãn theo cả method: `AFunction` thêm `is_private`/`is_protected`
   (`ast.vyn:201-204`), `push_method_record` nhận tham số `access` (`parser.vyn:4373-4376`),
   `HFunction` chép lại hai cờ (`hir.vyn:158-161`, hai chỗ dựng hàm trong
   `hir_builder.vyn`), và `check_method_access` (`hir_builder.vyn:4364-4396`, gọi ở
   `:6311`) kiểm ngay tại chỗ gọi: `c.secret()` ngoài `C` → `'C::secret' is private`,
   còn `this->secret()` trong member của `C` vẫn chấp nhận. Fixture:
   `e_69_private_method_call` (từ chối), `e_70_private_method_member` (cho phép),
   `e_71_protected_method_call` (từ chối, `protected`).
7. **Citation sai** (đã sửa) — thời điểm `63c9226`, `I_NOTES.md:743`, `PLAN.md:320` và
   comment `sizeof_array.vyn:3` ghi `hir_builder.vyn:1563-1571` cho đo
   struct-trước-array; thực tế ở `:1629-1633` (sau khi thêm `ffown_`).
8. **Số check sai** (đã sửa) — `I_NOTES.md:770` (thời điểm `63c9226`) ghi "+20 checks" trong khi
   `13694 - 13672 = 22`; mỗi fixture non-link tốn 11 check (6 dump + 3 `-c` + 2 `-o`).
9. **Indent 1 space** trong các block mới (đã dọn) — `hir_builder.vyn:5785-5789`,
   `5800-5808`, `2110-2131`, `4291` (thời điểm `63c9226`; nay `:5842-5848`,
   `:5866-5872`, `:2124-2145`, `:4315`) và `parser.vyn:4408-4416`.
10. **Whitespace-only** đổi brace trong `derives_from` tại `hir_builder.vyn:2108`
    (` }` 1 space → `        }` 8 space, khớp mức của `if`). Câu chữ cũ của tài
    liệu ghi **ngược chiều** (`        }` → ` }`).

11. **Ctor member-init của lớp dẫn xuất bỏ qua access** (đã sửa) — `D()` với
    `struct B{private:int32 h;}; struct D:B{D():h(5){}}` ghi được `B::h` vì
    `build_ctor_member_assign` (`hir_builder.vyn:2932-2952`, phép kiểm mới `:2943-2952`)
    chỉ tra `lookup_field` rồi ghi thẳng. Nay chạy cùng phép kiểm
    `in_member_named(found_in_)`, báo `'B::h' is private` (fixture
    `hir/type/e_64_private_ctor_init.vyn`).
12. **Structured binding bỏ qua access** (đã sửa) — `auto [x] = b;` đọc được field
    private vì `build_structbind` (`:4504-4575`) tự dựng lệnh gán thay vì đi qua
    `build_member`. Nay kiểm trên struct khai báo `sd` (`:4570-4573`), báo
    `'Box::hidden' is private` (fixture `e_65_private_structbind.vyn`).
13. **Aggregate báo sai struct khai báo** (đã sửa) — `build_struct_init` tra lại tên
    field bằng `lookup_field` trên struct đích, nên với `struct D:B{int32 h;}` (D
    che tên `h` của B) `D d = {1,2}` báo `'D::h' is private` thay vì `'B::h'`. Nay
    `flat_fields` ghi struct khai báo vào `ffown_` (`:1726-1732`, mảng `:1664-1697`) và
    phép kiểm dùng đúng entry đó (`:5001-5007`), báo `'B::h' is private` (fixture
    `e_66_private_shadow_aggregate.vyn`).
14. **Designated initializer chọn field của base** (đã sửa) — vòng tra designator
    (`:4931-4944`) lấy entry ĐẦU TIÊN khớp tên, mà base đứng trước trong danh sách
    phẳng, nên `struct B{int32 h;}; struct D:B{private:int32 h;}; D d={.h=1}` ghi
    `B::h` và compile 0, còn chiều ngược (base private, `D` public) lại báo
    `'B::h' is private`. Nay lấy entry CUỐI — field của chính `D` che tên base,
    đúng như name lookup — pin bằng `e_67_designator_shadow_derived.vyn`
    (`'D::h' is private`) và `e_68_designator_shadow_base.vyn` (compile 0).

Đã kiểm tra lại khớp (không phải lỗi): `sizeof(int32 xs[3])` = 4 = cỡ phần tử;
`sizeof(int32[3])` và field `int32 a[3]` parser-rejected; `max_align_t` = 16/16;
protected cross-class/friend unimplemented; `_ZTV`/no-RTTI deliberate; store private bị
từ chối ra 2 diagnostics; `sizeof(W ws[3])` stride đúng (không phải lỗi).

Mục 7 và 8 sửa trong commit tài liệu của nhánh này cùng câu 0.7.1 ở
`CHANGELOG.md` (siết lại phạm vi access-control và thêm caveat offset cho
`static_cast`). Mục 9 và 10 là định dạng, làm cùng lúc với việc sửa mã.
Sửa comment trong `sizeof_array.vyn` không làm trôi baseline: preprocessor bỏ
comment nên `out.i` giữ nguyên (đo lại: `-Filter 'sizeof_*'` → 22 check, 0 failure).

**Bước `I1d-9` — access flag đi hết mọi đường** (commit `cd5f1b3`): phép kiểm
tính theo struct khai báo field (`found_in_`, `hir_builder.vyn:215`, `:2394`), clone
specialization giữ `is_private`/`is_protected` (`:10136-10137`), và cả bốn đường ghi
field đều chạy phép kiểm: `build_member` (`:5866-5869`), `build_struct_init`
(`:5001-5007`, khoá trên `ffown_`), `build_ctor_member_assign` (`:2947-2952`),
`build_structbind` (`:4570-4573`). `.vym` mang cờ ở hậu tố `#p`/`#r` (field public
giữ nguyên byte nên không record nào trôi, `.vym` cũ vẫn đọc được). Hệ quả: derived
member không còn đọc field private của base — breaking, ghi ở `CHANGELOG.md` §0.7.1
và `I_NOTES.md` §*Review round 16*. `protected` của base đọc từ lớp dẫn xuất cũng bị
từ chối (chặt hơn C++; kế thừa chưa được mô hình hoá). Fixture mới:
`e_61_private_spec`, `e_62_private_aggregate`, `e_63_private_inherited` (vòng review
1) và `e_64_private_ctor_init`, `e_65_private_structbind`,
`e_66_private_shadow_aggregate` (vòng review 2), `e_67_designator_shadow_derived`,
`e_68_designator_shadow_base` (vòng review 3), `e_69_private_method_call`,
`e_70_private_method_member`, `e_71_protected_method_call` (mục 6), và `I1d-10`
đóng hố `.vym` (xem dưới). Gate: `13815` check / `0` failure / `1167` fixture,
`BOOTSTRAP PASS`, stage1/2/self-link giống nhau
(`94AECED3DED71672E112D39127A942DECED27F4935632281B9978D1D7C5852B4`, `27271168`
byte, đo ở `87bb8c5` với phần sửa chưa commit `I1d-10`).

**Bước `I1d-10` — nhãn method đi qua `.vym`**: `ModMethod` chép
`is_private`/`is_protected` từ `AFunction` (`module_io.vyn:66-79`, `:1222-1223`)
và `VymBuf::method` (`:332-345`) ghi thêm một token nhãn ` #p`/` #r` cho
record private/protected, **sau dấu phân cách hai byte** — `ModLine::tok` gộp
một dãy dấu phân cách thành một byte, nên dấu phân cách đôi là cách duy nhất
trong dải để reader nhận ra token nhãn (`ModLine::more_on_line`, `:476-495`).
Record public giữ nguyên byte nên không record golden nào trôi. Reader
(`read_method`, `:1561-1602`) đọc nhãn ở cuối record, và chỉ chấp nhận dạng
dính liền khi `more_on_line()` bằng 2 — `.vym` cũ tên kết thúc bằng `#p` không
bị cắt. `pipeline.vyn:379-381` chép cặp cờ sang `AFunction` đã merge để
`check_method_access` thấy nhãn của method import.

Còn hở, ghi lại và **không** sửa trong 0.7.1:

- Chưa có fixture golden nào đi qua ranh giới `.vym` **thật**: `e_72`/`e_73`
  (hai file duy nhất của corpus có `import slice;`) đi tới được chỗ import,
  nhưng `slice<int32>` vướng bug codegen không liên quan tới access — tên
  generic mangle thành `slice_int32_t_` sinh hàm không tên nên LLVM từ chối
  module (`invalid redefinition of function '?@slice_int32_t_@@YHAAV@Z'`), và
  interface hỏng đó cũng làm `slice<int32_t>` không có method nào (`len()`
  hỏng y hệt), nên hai fixture **chưa** vào `corpus.txt`. Bằng chứng hiện có:
  interface do stage1 sinh chứa đúng `slice::n_secret … #p` / `slice::n_guarded
  … #r` / `slice::len_revealed`, reader đọc lại đúng nhãn, còn phép chặn
  (`check_method_access`) đã có `e_63`–`e_71`.
- Access specifier của **base** bị parser bỏ qua (`parser.vyn:4624-4645`), nên
  `protected` của base hiện không có đường nào chấp nhận; mô hình kế thừa đầy đủ
  để I1d-8.
- Cờ `#p`/`#r` trong `.vym` (cả field lẫn method) chưa có fixture golden nào đi
  qua ranh giới module thật (probe `pub.vym`/`priv.vym` trước đây là chạy tay,
  không nằm trong `corpus.txt`; lý do `e_72`/`e_73` còn ngoài xem `I1d-10`).

#### I1d-11 — Mangling chưa đi qua specialization (ghi, **không** sửa)

Hai lỗ đo trên stage1 sau `I1d-10`, cùng một gốc: `emit_mangle_type`
(`selfhost/codegen/emitter.vyn:2019-2085`) chỉ biết 26 primitive, enum và `max_align_t`,
còn tên kiểu **của specialization** thì không có nhánh nào — nó rơi vào `fail`
`type mangling is out of scope for H6.2b` (`:2084`). Cờ constructor thì so theo
**literal** (`is_ctor_name`, `:2166-2193`), không so theo cặp ngoặc mangle:

| # | Dạng | Đo được | Chỗ | Cách sửa |
|---|---|---|---|---|
| a | Method của specialization | `template T struct Box { T v; int32 peek(){return 3;} }; Box<int32> b; b.peek();` → `error: type mangling is out of scope for H6.2b` (exit 1). **Cùng** file một `struct Wrap { int32 peek(){...} }; Holder{Wrap w;}; h.w.peek();` → `?peek@Box_int32_t_@@YHAAV@Z` / `?peek@Wrap@@YHAAV@Z`, exit 0 | `emitter.vyn:2084` | `emit_mangle_type`: `%struct.` + escape kiểu `make_struct_type_name` (`:470-500`) |
| b | Method của specialization **sau khi** `import slice;` | `invalid redefinition of function '?@slice_int32_t_@@YHAAV@Z'` — mã kiểu `slice_int32_t_` rơi đúng chỗ tên hàm, nên hàm không có tên và LLVM từ chối module | `emitter.vyn:2084` (cùng nhánh) + `is_ctor_name` `:2166-2193` | như (a), **cộng** cho cờ constructor so với **cặp ngoặc mangle** (`<...>` → `_..._`), không so literal |

Hệ quả lên `I1d-10` (đúng, không phải hồi quy): `e_72`/`e_73` — hai file duy nhất
của corpus có `import slice;` — không chạy được vì `slice<int32>` gọi method nào cũng
hỏng (`s.len()`, `s.len_revealed()` đều exit 1), nên phép kiểm nhãn qua `.vym`
chưa có bằng chứng end-to-end; bằng chứng hiện có dừng ở mức interface + reader
(xem cuối `I1d-9`).

**Vì sao không sửa trong I1d**: cùng loại với dòng **I11** (§8, 0.7.6) — nó là câu hỏi
**ABI nguồn**, không phải cú pháp: mọi tên symbol sinh hôm nay xoá `<`, `>`, `,`, ` `,
`:` thành `_` (`escapeLlvmIdent`, `emitter.vyn:2207-2212`), nên `W<W<int32>>` và
`W<W<int64>>` gặp nhau ở **cùng** một tên. Vì thế bất kỳ cách sửa cục bộ nào cũng
đổi tên symbol của mọi specialization đã có — phải làm cùng gói chốt ABI, kèm
fixture pin tên thật, chứ không phải vá lẻ. Ghi ở `spec/deferred.md` §2.3 (gạch thứ năm) để khi mở `I11` có
sẵn hai dạng probe.

### I2 — Đo trước khi sửa

Theo [spec/ownership.md](file:///d:/project/Vyn/ivyc/spec/ownership.md) §8 mục *0.7.1 — I2*.

1. `--audit-unsafe`: mỗi dòng 4 cột `file:dòng | nhóm (một hoặc nhiều trong A/B1/B2/C1/C2) |
   entry point | ghi chú`, gộp theo site — một site có thể mang nhiều nhóm. Entry point hôm nay
   là `main` (flag chỉ có trên CLI của `main.vyn`; `cgdrive`/`mirdrive` chưa arm), **không** phải
   caller nội bộ. Chạy hàng loạt bằng `selfhost/audit_unsafe.ps1`. Đây là bản đồ wave migrate
   cho I3b.
2. `--audit-mir-after-hir-error`: dưới flag, `main.vyn` không dừng khi HIR lỗi mà vẫn chạy
   `mb_` trên unit đã bị từ chối (`mirdrive.vyn:133` giữ nguyên `if (hd == 0)`; driver đó không
   nằm trong build.ps1 nên đo qua `main`), đếm số lần C1 chạm trên toàn 1116 fixture. Mọi hit
   **bắt buộc** nằm trên unit HIR đã từ chối (tautology): dùng làm control, không dùng để kết luận
   về unit HIR chấp nhận. Kết luận C1 dựa trên probe `for` increment trong §7.4/I_NOTES.
3. Fixture pin C2: `codegen/26_array_unsafe.vyn` đã có record `llvm` trong golden (index trong
   `unsafe` → IR **không** có `icmp`/`__vyn_panic`); bản sao bỏ `unsafe` cho ra check. Không
   thêm fixture mới, chỉ ghi lại phép đo.

**Gate**: 3 số trong `I_NOTES.md`; `build.ps1 -SelfLink -Golden` xanh khi flag tắt.
**Không làm**: không sửa guard, không đổi ngôn ngữ.

### I3 — `unverified { }`

1. **Lexer/parser**: `unverified` là keyword, chỉ dạng block. `unverified fn` → lỗi sạch,
   gợi ý 7.1 (`I7`).
2. **HIR**: block là **stmt kind mới**, không thêm field vào `HStmt` (stride 136,
   `hir_builder.vyn:383`). Không cấp năng lực A: bên trong vẫn `require_unsafe` như thường.
3. **MIR — đây là chỗ dễ code nhầm nhất.** Suppression nằm ở **đúng 4 site B1** (mỗi site gọi
   `diag()` tại chỗ), cộng **1 hook B2** không in gì; không sửa `diag()` dùng chung (sửa `diag()`
   là tắt sạch mọi diagnostic MIR, vi phạm danh sách đóng 4 mục):

   | Site | Hàm | Kiểu trả về | Sửa gì |
   |---|---|---|---|
   | `1273` | `check_borrow` (`1272`) | `bool` | nhánh reject: không in, `return false`, **không** tăng `shared_count`, **không** set `has_mutable` |
   | `1369` | `check_assign_borrow` (`1368`) | `void` | nhánh reject: không in, không đổi state, `return` |
   | `1643` | `check_return` (`1631`) | `void` | như trên |
   | `1755` | `check_ref_binding` (`1754`) | `void` | như trên |
   | `1431` | `register_borrower` (`1429`) | state | bỏ early-return; **không có `diag()` để suppress** — `unverified` **vẫn đăng ký** (B2 chạy), khớp `--audit-unsafe`; đi cặp với `release_borrows_in_scope` để không âm, không rò |

   Dùng helper `in_unverified()` (đọc `unverified_depth_`) bọc **tại chỗ**; nhánh chấp nhận
   chạy y như cũ, kể cả đăng ký. **Không flip guard `unsafe_depth_` nào** trong I3.
4. **Fixture bắt buộc** (6): arena escape hợp lệ; cùng code không `unverified` → fail;
   escape bị reject nhưng suppress → biên dịch, không panic; accounting sau block không âm;
   `unverified { unsafe { } }` và `unsafe { unverified { } }`; use-after-move trong
   `unverified` **vẫn** lỗi — HIR chặn use thường, C1 chặn use ở increment `for`
   (`docs/Ownership/Unsafe_vs_Unverified.md` §3, probe `3:28`).
5. **Slot effect trên `AFn`**: nếu chưa có field trống, thêm 1 slot phải sửa **cả hai**
   literal 248 (`parser.vyn:372`, `:399`) trong cùng commit + chạy lại `selfedgeprobe`.
6. Cập nhật `spec/ownership.md` §7.2/§7.3 nếu câu chữ lệch với 5 site ở trên.

**Gate**: 6 fixture + golden `expected:I3`; cặp âm/dương chứng minh keyword đổi hành vi.
**Không làm**: không đổi codegen, không đổi `unsafe`, không đụng C1/C2, không provenance,
không lint, không `unverified fn`.

### I3b — Tước B1/B2 khỏi `unsafe` (breaking, mục lớn nhất)

Mục tiêu: sau I3b, `unsafe { }` = **A + C2**, hết. Nó không còn quyền tắt borrow/lifetime —
đó là việc của `unverified { }`. Đây là điều khoản §1.0 được dùng thật.

1. **Gỡ đúng 5 guard** trên `unsafe_depth_`: `1273`, `1369`, `1431`, `1643`, `1755`.
   **Giữ**: `2149`, `2411` (C1 — `unverified` chạy lại check move, xem §7.4; đây là chỗ
   migration **siết**, không nới) và `1852` (cờ `in_unsafe` cho C2).
   `1805` (`check_store`) thuộc I4 — không xoá ở đây.
2. **Đo wave**: dùng số từ I2 + `--audit-unsafe`. Đếm tĩnh: corpus 101 file / 104 khối
   `unsafe`; `selfhost` (không corpus) 30 file / 1646 khối; `std` 7 file / 61 khối — vậy
   **37 file compiler / 1707 khối** phải migrate, corpus chỉ re-bless. Bảng site của runner
   (`selfhost/I_NOTES.md`): 102 B1, 30 C2, 0 B2, 5617 A, 5737 site trên **42** file dựng được
   (44 trừ `std/alloc.vyn`, `std/start.vyn` không parse).
   Mỗi chỗ selfhost/std vỡ sau khi gỡ guard là một site phải migrate sang `unverified { }`
   (hoặc `unsafe { unverified { } }` nếu cần cả hai năng lực).
3. **Migrate theo thư mục**, mỗi thư mục một commit (`hir/`, `mir/`, `codegen/`, `app/`,
   `parsing/`, `std/`), mỗi commit chạy `build.ps1 -SelfLink` để stage1 == stage2.
4. **Re-bless golden** `expected:I3b` cho các fixture đổi hành vi; ghi `CHANGELOG.md`
   mục *breaking*: `unsafe` không còn tắt B1/B2 → dùng `unverified { }`.
5. Cập nhật bảng năng lực `spec/ownership.md` §7.1: hàng `unsafe` của B1/B2 thành *không*;
   cập nhật `docs/Ownership/Unsafe_vs_Unverified.md` §3/§5/§6.

**Gate**: stage1 == stage2; `check_golden.ps1` xanh với golden mới; `--audit-unsafe`
báo **0** site còn tắt B1/B2 qua `unsafe`; selfhost + std biên dịch sạch.
**Không làm**: không đụng C1/C2/A; không đổi `unverified`; không nới lỏng kiểm tra nào khác.

**Rủi ro**: đây là mục có thể phình to nhất. Nếu wave vượt dự toán, chia commit nhỏ hơn —
**không** đẩy sang bản sau (để muộn thì breaking càng đau) và **không** âm thầm giữ lại guard nào.

> **Cập nhật 0.7.1 (issue 0002, phương án A):** người dùng chốt đóng nốt lỗ C1 — hai guard
> move-state ở MIR (`mir_builder.vyn:2822`, `:3144`) cũng bỏ điều kiện `unsafe_depth_`, nên
> `C1` chạy cả trong `unsafe` như trong `unverified`. Từ đây `unsafe` = **A + C2** đúng nghĩa,
> không còn ngoại lệ move-state. Fixture `o3_move_c1_rejected.vyn` pin thêm dạng `unsafe`;
> `0.7.0` (tag `3cb3c78`) giữ nguyên hành vi cũ. Đây là thay đổi **breaking** với code dựa vào
> lỗ này — xem `CHANGELOG.md` mục 0.7.1.

### I4 — Chốt ba lỗ hổng (pin hành vi, không sửa)

0.7.1 **pin** hành vi hiện tại; sửa ở `I9`/`I10` (§8). Mỗi mục: fixture + một dòng spec.

1. **`has_mutable` là boolean** (`1256-1284`, release `1432-1445`): không mô hình hoá hai
   mutable borrow lồng nhau. 0.7.1: ghi thành **giới hạn có tên** trong `spec/ownership.md`
   + fixture pin hành vi. **Không** đổi thành counter (đổi sẽ đổi semantics trên toàn 1114
   fixture và có thể đụng `BorrowState`) — counter là **I9** (§8).
2. **`check_store` chết** (`1805`, comment `1797-1803`): xoá cùng guard, ghi lý do
   (*dead by construction*) vào `I_NOTES.md`. Không làm nó "tới được" trong 0.7.1.
3. **C2 thành nợ có tên**: `spec/ownership.md` §7.5 + fixture từ I2; ghi rõ *sửa ở `I10`* (§8).

**Gate**: 2 fixture mới (nested mutable, C2) + 1 dòng spec cho mỗi mục.
**Không làm**: không đổi counter, không sửa `emitter.vyn:953`, không thêm kiểm tra mới.

### I5 — Std ↔ tài liệu khớp

`std/` 13 module: `alloc`, `expected`, `hash_map`, `hash_set`, `io`, `math`, `optional`,
`slice`, `start`, `string`, `unique_ptr`, `vector`, `rt` — `docs/Standard_Modules/` 9 trang.

1. Bảng 13 ↔ 9; `alloc`, `start`, `rt` quyết định *API người dùng* (thêm trang) hay
   *nội bộ runtime* (ghi rõ trong `std/README` nếu có, hoặc đầu file).
2. [docs/Ownership/Unsafe_and_Casts.md](file:///d:/project/Vyn/ivyc/docs/Ownership/Unsafe_and_Casts.md) trỏ sang
   `Unsafe_vs_Unverified.md` (một câu + link).
3. `Unsafe_vs_Unverified.md`: §4 (provenance) đánh dấu **sau 0.7.1 (`I8`)**, §9 tách hàng 0.7.1
   (blocks + `unsafe` mất B1/B2) và 7.x (note + `unverified fn`); trạng thái → *shipped*
   sau I3b, kèm số fixture.

**Gate**: không module nào vừa không có trang vừa không có ghi chú nội bộ; hai trang
ownership link hai chiều; không trang nào còn hứa provenance trong 0.7.1.
**Không làm**: không viết module mới, không đổi API std.

### I6 — Phát hành 0.7.1

1. `buildinfo.vyn:19` → `0.7.1`, `build.ps1:52` → `0.7.1`, comment `:23`/`:40`,
   ví dụ ở `bootstrap/README.md:46`.
2. `CHANGELOG.md` mục `0.7.1`: đã có sẵn mục `I1d-7` (breaking, ghi ở
   `I1d-7`); bổ sung các breaking còn lại (I1 drops, I1b `sizeof` của struct
   kế thừa và `new` trên struct đa hình, I3b) theo dạng *cũ → mới*, kèm
   hướng migrate; mọi tính năng mới (`static_assert`, trừ con trỏ trong
   `unsafe`, `unverified { }`).
3. README + `docs/` index: bỏ mọi câu *chưa có*; ghi rõ lộ trình 7.x (§8).
4. Chạy 7 cổng §6; tag `0.7.1` (khi user yêu cầu).

**Gate**: 7/7 cổng xanh, `I_NOTES.md` đủ 9 mục (I0, I1, I1b, I2, I3, I3b, I4, I5, I6).
**Không làm**: không đổi ngôn ngữ sau I3b; không nhét việc của `I7`+ vào 0.7.1.

---

## 6. Cổng kiểm chứng

| # | Cổng | Lệnh | Điều kiện xanh |
|---|---|---|---|
| G1 | Self-link | `powershell -File selfhost/build.ps1 -SelfLink -Golden` | stage1 == stage2, 1114 fixture × 10 mode, 0 failure |
| G2 | Tái lập | `powershell -File selfhost/check_repro.ps1` | `.obj`/`.vym`/`.exe` byte-identical giữa hai cây |
| G3 | CI dogfood | CI trên `main` | xanh trên checkout **không** có `src/` |
| G4 | Layout | `grep -n '__vyn_alloc(.* \* [0-9]' selfhost` | mọi thay đổi stride nằm trong commit có nêu lý do |
| G5 | Dẫn chứng | review tay | mọi khẳng định có `file:dòng`; ghi rõ *guard* hay *khai báo hàm* |
| G6 | Fixture âm | `check_golden.ps1` | mỗi tính năng mới có ≥ 1 fixture phải **fail** |
| G7 | Breaking | `CHANGELOG.md` + review | mỗi thay đổi hành vi có mục changelog, diagnostic đúng chỗ, selfhost+std migrate sạch |

---

## 7. Quyết định cần user chốt

**Đã chốt (2026-12-07)**:

1. **I0** — ✅ đóng dấu `0.6.0` cho dòng H10 (`buildinfo.vyn:19`, `build.ps1:52`, kèm
   comment `build.ps1:23`/`:40` và ví dụ `bootstrap/README.md:49`) và tag `0.6.0`.
2. **I3b** — ✅ chấp nhận đây là mục có thể phình to nhất: 1707 khối `unsafe` trong
   37 file (`PLAN.md` §3) là **trần trên** của wave migrate. Không đổi scope, chỉ
   chia commit.

Các quyết định trước đây đã chốt và **không** hỏi lại: I1 policy (2 implement + 6 drop),
cắt provenance khỏi 0.7.1 (nay là `I8`), I4 pin hành vi thay vì đổi counter,
`unverified fn` ngoài 0.7.1 (nay là `I7`).

---

## 8. Dòng 7.x — lộ trình hoàn thiện ngôn ngữ

0.7.0 (Olympia) là **bản đầu của dòng 7.x**; **0.7.1** là bản hoàn thiện ngôn ngữ theo kế
hoạch này, không phải bản đóng ngôn ngữ. Mọi việc ngôn ngữ còn lại
vẫn nằm trong 7.x; **0.8 chỉ có thư viện** — không cú pháp, không thiết kế, không đổi ngữ
nghĩa ownership. Mỗi bản 7.x mở **đúng một gói** `I<n>` với cùng kỷ luật §1.0.

| Bản | Mã | Gói | Điều kiện vào |
|---|---|---|---|
| 0.7.0 | O0–O6b | Olympia — trả nợ an toàn + ABI (đã phát hành 2026-12-23) | — |
| 0.7.1 | I0–I6 | đóng ba thứ ở §1.1 (kế hoạch này) | — |
| 0.7.2 | **I7** | `unverified fn` (effect ở chữ ký; slot `AFn` đã chừa từ I3) | có use case FFI/API public thật |
| 0.7.3 | **I8** | provenance side-table + note dataflow + `--warn-unverified-escape` | sau I7 (cần summary callee) |
| 0.7.4 | **I9** | `has_mutable` → counter, borrow lồng nhau đúng nghĩa | I3b đã ổn định ít nhất một bản |
| 0.7.5 | **I10** | C2: `unsafe` thôi tắt bounds check (hoặc định nghĩa lại bằng lời) | chốt ngữ nghĩa `unsafe` cho array |
| 0.7.6 | **I11** | **ABI nguồn**: vtable/RTTI/tên mangled theo **một** chuẩn (Itanium là ứng viên) + fixture ABI. Gồm cả `I1d-11`: mangle function của specialization + cờ constructor so theo cặp ngoặc | có object C++ đa hình đi qua biên giới — xem `spec/deferred.md` §2.3 và §I1d-11 |
| 0.7.n | **I<n>** | lambda/closure + function pointer — **chờ thiết kế**, không phải bị loại (self-host không cần; câu hỏi mở ở [spec/deferred.md](file:///d:/project/Vyn/ivyc/spec/deferred.md)) | thiết kế xong mới mở gói |
| 0.7.n | **I<n>** | mọi thứ ngôn ngữ phát sinh trong lúc làm | ghi vào bảng này, **không** nhét vào bản đang chạy |

Luật của dòng 7.x:

1. 7.x chỉ nhận **ngôn ngữ, ngữ nghĩa, chẩn đoán, tài liệu ngôn ngữ**. Việc thư viện → 0.8.
2. Nếu một việc buộc phải đổi cú pháp/ngữ nghĩa thì nó **thuộc 7.x**, không được đẩy sang 0.8.
3. Mỗi bản 7.x tự đóng: bump `buildinfo.vyn:19` + `build.ps1:52`, mục `CHANGELOG.md`, tag.
4. Số `I` chạy liên tục qua các bản — không đánh lại từ `I0`.
5. Một gói chỉ mở khi bản trước đã xanh đủ cổng §6; không làm song song hai gói ngôn ngữ.

**Điều kiện đóng 7.x (mở 0.8)**: §1.1 đủ ba mục, bảng trên hết dòng `chờ`, và không còn
cấu trúc nào bị từ chối bằng `not supported in the Vyn subset` mà chưa có quyết định.

Việc nhỏ, biết trước là không đáng một bản riêng (`union` mở lại như năng lực A nếu cần ABI;
`check_store` reachability nếu I4 chọn giữ) ghi ở đây, gộp vào bản 7.x gần nhất có liên quan —
không tạo bản chỉ để làm một dòng.

---

## 9. Liên kết

- [OLD_PLAN2.md](file:///d:/project/Vyn/ivyc/OLD_PLAN2.md) — 0.5 (`H0`–`H9`) + 0.6 (H10)
- [spec/vyn05.md](file:///d:/project/Vyn/ivyc/spec/vyn05.md) — spec 0.5, gốc của `vyn07.md`
- [spec/ownership.md](file:///d:/project/Vyn/ivyc/spec/ownership.md) — §7/§8 thiết kế `unsafe`/`unverified`
- [spec/dropped.md](file:///d:/project/Vyn/ivyc/spec/dropped.md) — **nguồn duy nhất** danh sách drop
- [spec/deferred.md](file:///d:/project/Vyn/ivyc/spec/deferred.md) — tính năng **chờ thiết kế** (không phải bị loại)
- [docs/Ownership/Unsafe_vs_Unverified.md](file:///d:/project/Vyn/ivyc/docs/Ownership/Unsafe_vs_Unverified.md)
- [selfhost/app/H10_NOTES.md](file:///d:/project/Vyn/ivyc/selfhost/app/H10_NOTES.md) — format cho `I_NOTES.md`

