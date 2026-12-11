# Olympia — kế hoạch trả nợ sau 0.6.0

- **Trạng thái**: 📋 Đã chốt phạm vi — **chưa mở chiến dịch nào**
- **Cập nhật**: 2026-12-02 (rev 7 — thêm **O6 Demeter** = Olympia mở rộng, ABI tương thích, **bị chặn** ở §2.4; Iris vẫn trước O0; sửa ba câu sai về ABI trong `docs/Interoperability/Cpp_Interoperability.md`)
- **Người tạo**: User + AI
- **Thay thế**: dòng `I*` của [PLAN.md](PLAN.md) — PLAN.md đóng băng tại trạng thái hiện có,
  không xoá; Olympia là dòng kế tiếp cho tới khi đóng nợ xong mới quay lại mở tính năng.
- **Tiền đề**: [OLD_PLAN2.md](OLD_PLAN2.md) (0.5 self-host + 0.6 H10, ✅), [PLAN.md](PLAN.md)
  (0.7.0 + I1…I1d, 🚧 dừng)
- **Mã commit**: `O0`–`O5`. Tên thần trong commit message để đọc dễ, **mã số là thứ grep được**.

---

## 0. Vì sao đóng 0.7.0 và mở Olympia

Ba sự thật đo được ở `HEAD = 6e912dc` (2026-12-02), không phải suy luận:

| Số đo | Giá trị | Nguồn |
|---|---|---|
| Khối `unsafe { }` trong `selfhost/` + `std/` (không corpus) | **1 737** | đếm regex, 44 file |
| `__vyn_alloc` + `__vyn_free` — cấp phát tay | **1 039** call | grep |
| `this.u.<union>` — union không tag | **308**, **toàn bộ** trong `hir_builder.vyn` | grep |
| `(void*)` cast | **102** | grep |
| `->` deref | **529** | grep |
| Chữ ký hàm trả/nhận `T*` | **277** | grep |
| `unverified` trong compiler | **0** | grep |
| `unsafe fn` | **0** | grep |
| `require_unsafe(...)` call site | **16** (chỉ kiểm luật, không cấp năng lực) | `hir_builder.vyn:4037-7801` |
| Commit có sửa `selfhost/` kể từ `0.5-baseline` | **152**, trong đó **60** (~40%) là fix | `git log` |

**Kết luận.** Compiler tự dựng cơ chế bắt `unsafe` (16 điểm `require_unsafe`) rồi dùng
chính nó để thoát `unsafe` 1 737 lần, trong khi cơ chế thay thế (`unverified`) chưa chạy
một dòng nào. Đây là **nợ cấu trúc**, không phải nợ phong cách: ba tính năng thiếu trong
ngôn ngữ và `std/` (arena, tagged union, `T&` thật) đã bị thay bằng `T*` + `unsafe`.

**Vì sao dừng 0.7.0 chứ không mở thêm tính năng.** Nếu mở I3b/I4 theo PLAN.md cũ, mỗi
thay đổi ngữ nghĩa lại phải migrate `selfhost/` ngay trong cùng commit (PLAN.md P9), tức
tái diễn vòng `I1 → I1b → I1c → I1d-1..-11 → 6 commit sửa trích dẫn`. Olympia đảo ngược
thứ tự: **dọn `selfhost/` trước, mở tính năng sau.**

---

## 1. Luật bất biến của dòng Olympia

| # | Luật | Kiểm bằng |
|---|------|-----------|
| **L1** | **Không thêm cú pháp người dùng** trong suốt Olympia. Tagged union, `enum` có payload, `T&` mới — tất cả thuộc 0.8 | review + `git diff spec/` |
| **L2** | **Mỗi chiến dịch một cam kết số.** Không có số đầu ra thì không mở chiến dịch | bảng §3 |
| **L3** | **Đo trước, sửa sau.** Baseline ghi ở O0; không có baseline thì không sửa | `O0` |
| **L4′** | **Mỗi khối `unsafe` phải có lý do.** Dòng comment `// O<n>: <lý do>` ngay trên khối, cùng commit. Khối không có lý do **không được tính** vào cam kết số | `audit_unsafe.ps1 -Explain` |
| **L5** | **Golden-self, không golden-oracle.** Hành vi mới ghi `provenance=expected:O<x>`; record oracle cũ đóng băng vĩnh viễn | `selfhost/golden/manifest.txt` |
| **L6** | **R-ref ≤ 2%.** Số lần compiler từ chối code hợp lệ trên chính `selfhost/` + `std/`; vượt ngưỡng thì sửa **luật**, không sửa **code** | `O0` + mỗi chiến dịch |
| **L7** | **Trật tự `has_mutable` trước `unverified`.** Không đảo — lý do ở dưới | review O2/O3 |
| **L8** | **Audit độc lập là đơn vị nghiệm thu.** Mỗi chiến dịch xong phải qua bộ fixture **không do nó viết**: 57 mục [selfhost/ORACLE_BUGS.md](selfhost/ORACLE_BUGS.md) loại A + corpus âm | §4 mỗi chiến dịch |
| **L9** | **`accepted` phải hết hạn.** Mọi mục `accepted` mang chiến dịch hết hạn (`accepted until O3`). Quá hạn mà vẫn `accepted` → cổng CI đỏ | `selfhost/ORACLE_BUGS.md` |
| **L10** | **`unsafe` là chỉ số định hướng, không phải bằng chứng.** Không chiến dịch nào được nghiệm thu chỉ vì tổng `unsafe` giảm | review cuối mỗi chiến dịch |
| **L11** | **`std/` tuân cùng luật với `selfhost/`.** Không miễn trừ, không "để sau", không hai chuẩn — lý do ở §2.2 | `audit_unsafe.ps1 -Split` |
| **L12** | **Bản đồ ABI đóng băng trước O0.** Tài liệu Iris (ánh xạ ABI Vyn ↔ C++) phải có bản trước khi mở O0; Olympia **chỉ đọc**, không sửa layout class, không sửa mangle, không sửa `max_align_t` — lý do ở §2.3 | `git diff selfhost/codegen/emitter.vyn` + review |

**Vì sao L4′ (chống chơi số).** Cách nhanh nhất để hạ tổng `unsafe` là **gộp khối**:
hai khối liền kề thành một, hoặc bọc `unsafe` quanh cả một hàm. Tổng giảm, nợ không giảm.
Cách khác: **bọc `unsafe` quanh code không cần nó** rồi gộp vào khối đã có. Luật L4′
buộc mỗi khối phải khai **nguyên nhân rời rạc**, nên gộp hai nguyên nhân thành một khối là
**hồi quy**, không phải tiến bộ. Script đếm **số khối có lý do**, không chỉ số khối.

**Vì sao L7.** [spec/ownership.md](spec/ownership.md) §7.3 (dòng 339–355) chọn **không
early-return** trong `unverified` *vì* `has_mutable` là boolean: set `has_mutable = 1` sẽ
đè borrow mutable đang sống ở scope ngoài, release set `= 0` làm borrow ngoài biến mất
khỏi tầm kiểm tra. Nghĩa là chính sách `unverified` hiện tại **được dựng trên bug**.
Làm O3 trước O2 thì O3 phải sửa lại lần hai — đúng loại fan-out cần tránh.

**Vì sao L8/L9/L10.** Tổng `unsafe` đo **độ phủ của máy kiểm tra**, không đo **code đúng**.
Hai chiến dịch cùng hạ 1 737 → 400 có thể khác nhau một trời một vực: một cái xoá cấp phát
tay bằng arena đúng, một cái bọc cả `main()` trong một khối. Tệ hơn, một arena sai một chỗ
có thể làm compiler **chấp nhận** code hỏng ở nhiều chỗ hơn *trong khi* `unsafe` giảm.
Vì vậy nghiệm thu phải dựa trên **audit độc lập** (L8) và **`accepted` hết hạn** (L9).

---

## 2. Bảng chiến dịch

| Mã | Thần | Nội dung | Cam kết đo được | Định hướng `unsafe` | Cần đổi ngôn ngữ? | Trạng thái |
|---|---|---|---|---|---|---|
| **O0** | **Zeus** | Cổng đo: `audit_unsafe.ps1` phân loại theo nguyên nhân + đếm khối **có lý do**; chốt baseline; định nghĩa R-ref; dựng **corpus âm độc lập** và **bảng audit `ORACLE_BUGS.md`** | baseline + **R-ref** + **R-false-accept** + **line coverage của phần đã kiểm** | 1 737 | **Không** | 📋 |
| **O1** | **Prometheus** | `std/arena.vyn` + thay `__vyn_alloc`/`__vyn_free` tay bằng arena | **R-false-accept không tăng**; 0 rò rỉ qua 2 lượt corpus lớn; 57 mục `ORACLE_BUGS.md` không mục nào mới đỏ | ≤ 900 | **Không** | 📋 |
| **O2** | **Athena** | `has_mutable`: boolean → counter; `release_borrows_in_scope` innermost→outermost | Fixture accounting xanh (không âm, không dư); **corpus âm**: borrow lồng nhau bị chặn đúng | — | **Không** | 📋 |
| **O3** | **Themis** | `unverified { }` chạy thật; `unsafe` mất B1/B2; fixture âm/dương | **Toàn bộ fixture dương cũ vẫn chấp nhận**; **corpus âm**: 4 diagnostic B1 + state B2 bắt đúng; `unsafe` = A + C2 | ≤ 800 | **Không** (chỉ đổi ngữ nghĩa `unsafe`) | 📋 |
| **O4** | **Hermes** | Ask 4 của Loki: `expected` must-use + `discard e;` dưới provenance | 0 lần drop `expected` ngầm; `discard` xuất hiện trong provenance output | — | **Có** (`discard`) | 📋 |
| **O5** | **Hephaestus** | `T&` reborrow + NLL-lite, thay `T*` + `unsafe` ở accessor | R-ref ≤ 2%; **R-false-accept không tăng**; **line coverage tăng** | ≤ 400 | **Có** (ngữ nghĩa `T&`) | 📋 |
| **O6** | **Demeter** | **Olympia mở rộng** — ABI tương thích: khoá **một** ABI (Itanium), fixture ABI (`sizeof`/offset `vptr`/thứ tự vtable/ký hiệu), layout `7` kiểu `std/` khớp C++ | ABI fixture xanh trên **hai** nền tảng (Win64 + Linux); C++ gọi được `std/vector` không wrapper; **0 fixture** cũ đỏ | không áp | **Có** (RTTI slot, thunk `this`) | 🚫 **chặn** — lý do ở §2.4 |

> **O6 bị chặn, không phải bị hoãn tuỳ ý.** Lý do ở §2.4 — cần **quyết định nền tảng** (LP64
> hay LLP64) và **một** ABI mục tiêu, mà cả hai đều là câu hỏi dành cho bạn, chưa có đáp án.

**Thứ tự là bắt buộc**: **Iris** → O0 → O1 → O2 → O3 → O5. **O4 có thể chạy song song với O2**
(`expected` không phụ thuộc `has_mutable`) nhưng **không** được chạy trước O2 nếu có ý
định đụng chính sách `unverified`.

**Iris đứng trước O0** (§2.3, luật L12): nó chỉ là **tài liệu**, không sửa compiler, không
re-bless golden — nhưng nó **đóng băng bản đồ ABI** trước khi Olympia làm xáo trộn layout
`std/`. Làm Olympia trước thì Iris phải mô tả một cái đã trôi, và người đọc không phân biệt
được phần nào là ABI cố ý, phần nào là hệ quả phụ của arena.

### 2.1. Ánh xạ Vyn ↔ Rust (nền của O2 và O5)

| Vyn | Rust | Trường borrow checker | Ghi chú |
|---|---|---|---|
| `T&` | `&mut T` | **`has_mutable`** (đúng ra là `mutable_depth`) | O2 sửa counter cho trường này |
| `const T&` | `&T` | **`shared_count`** | `shared_count` **đã là counter** — bất đối xứng với `has_mutable` là **bug**, không phải thiết kế |
| `T*` | `*mut T` | không theo dõi | chỉ trong `unsafe`; FFI cần |
| `T` (giá trị) | `T` | move state | C++ copy semantics + `move(x)` |

**Vì sao bảng này quan trọng.** Nó cho thấy O2 không phải "thêm khái niệm" mà là **làm
cho hai trường đối xứng**: `shared_count` đã đếm nhiều `const T&` từ đầu, còn `has_mutable`
thì không đếm nhiều `T&`. Sửa `has_mutable` thành counter chính là làm cho §3.1 và §3.2
của spec đúng **như đã viết**.

**Đo được: compiler đã bỏ rơi chính kiểu an toàn nó có sẵn.** Trong `selfhost/` + `std/`:

| Dạng | Số lượng |
|---|---|
| Chữ ký hàm dùng `T*` | **277** |
| Khai báo `T&` thật (regex loại `&&`/bitwise) | **19** |
| `const T&` | **~4** |
| Deref `->` | **529** |

Tức compiler **có** `T&` trong ngôn ngữ, **có** `const T&` trong spec, nhưng chỉ dùng **19** lần
so với **277** lần dùng `T*` + `unsafe`. Đây là nợ **thật** mà O5 trả — và cũng là lý do
O5 phải đứng **sau** O3: `T&` chỉ hữu ích khi `unsafe` không còn tắt B1/B2.

### 2.2. `std/` không được miễn trừ (luật **L11**)

| # | Luật | Kiểm bằng |
|---|------|-----------|
| **L11** | **`std/` tuân cùng luật với `selfhost/`.** Mọi chiến dịch O0–O5 áp lên **cả hai** thư mục; con số trong §3 tính trên `selfhost/` + `std/` gộp, và mỗi chiến dịch phải báo **hai dòng riêng** để không có chỗ trốn | `audit_unsafe.ps1 -Split` |

**Vì sao phải ghi thành luật.** `std/` là chỗ **người dùng học theo**. Nếu `selfhost/` viết
`T&` mà `std/` viết `T*` + `unsafe`, thì trình biên dịch *đúng* còn thư viện *dạy sai* — và
người dùng mới sẽ copy `std/`, không copy `selfhost/`. Một luật chỉ áp cho code nội bộ là
luật sẽ chết khi mở 0.8 (giai đoạn **chỉ thư viện**).

**Hệ quả cụ thể cho O5.** 5 trong 19 khai báo `T&` hiện có nằm ở `std/`
(`unique_ptr` 2, `vector` 1, `slice` 1, `hash_map` 1) — tức `std/` **đã** dùng tham chiếu
thật, chỉ là chưa nhất quán. O5 không được để `std/` tụt lại sau `selfhost/`: accessor của
`vector`, `slice`, `hash_map`, `unique_ptr` phải chuyển cùng đợt, và `std/` là nơi **viết
mẫu** cho `const T&` (hiện chỉ **~4** chỗ dùng trên toàn repo).

### 2.3. Iris — bản đồ ABI đóng băng **trước** O0 (luật **L12**)

**Quyết định: Iris bắt đầu và xong** trước khi O0 mở. Iris là **tài liệu**, không sửa
compiler — nên nó rẻ, không có golden nào phải re-bless, và nó **kéo ABI ra ánh sáng trước**
khi Olympia làm xáo trộn `std/`. Làm ngược lại (Olympia trước, Iris sau) có nghĩa: Olympia
định hình layout `std/` một cách **vô thức**, rồi Iris phải sống chung với cái đã trôi.

**Vì sao phải làm trước, không phải sau.** Hiện repo nói **hai điều ngược nhau**:

| Nguồn | Nói |
|---|---|
| `docs/Interoperability/Cpp_Interoperability.md` (cũ) | *"Vyn's ABI **is** C++"*, *"strictly targets the host C++ ABI"* |
| [spec/deferred.md](spec/deferred.md) §2.3 | *"**Không được ghi là tương thích ABI**"* |
| [spec/vyn07.md](spec/vyn07.md) §ABI | *"Object Vyn **không** tương thích Itanium lẫn MSVC"* |

Nếu Iris soạn bảng ánh xạ trên nền `docs/` cũ, nó sẽ dựa vào một lời hứa **không có thật**.
`docs/` đã được sửa ở rev 6 của kế hoạch này (xem §5) để trỏ về `deferred.md`.

**Đầu vào của Iris phải chốt (đo được, không suy đoán):**

| Hạng mục | Hiện trạng (file:line) | Ghi chú |
|---|---|---|
| Data model | `long` **4 byte trên Win64 (LLP64)**, 8 byte trên Linux (LP64) — `spec/types.md` §2.2 đang ghi sai ("8 byte (x64)") | sửa ở O0 |
| Mangle hàm | **MSVC** (`?f@PB@@YHAAV@Z`), `emitter.vyn:2274` | |
| Mangle vtable | **hình dạng Itanium** `_ZTV<struct>`, `emitter.vyn:5435` | **hai hệ trộn** |
| RTTI slot đầu vtable | **không có** | `dynamic_cast`/`typeid` C++ không chạy |
| Thunk `this` đa kế thừa | **không có** | |
| `max_align_t` | **16** (LLVM x64), MSVC là **8** — `vyn07.md:113` | lệch đã biết, chưa sửa |
| Template specialization | **không mangle được** — `emitter.vyn:2084` rơi `fail` | |

**Sản phẩm của Iris** (đủ để Olympia không phải đoán): bảng `kiểu Vyn → kiểu C++ → ký hiệu
mangle → kích thước ≤ LP64/LLP64`; bảng layout class (`vptr` slot 0, thứ tự base, destructor);
bảng **7 kiểu `std/`** chạm ABI (`vector`, `string`, `hash_map`, `hash_set`, `slice`,
`unique_ptr`, `optional`/`expected`, `rt.__vyn_file`).

**Trần của Iris — nó không được phép quyết layout.** Iris **mô tả** cái Vyn đang có (hoặc
đề xuất cho 7.x); nó **không** đổi `sizeof`, không đổi vị trí `vptr`, không thêm RTTI slot.
Lý do: đó là **thay đổi ABI**, và L1 của Olympia + `deferred.md` §2.3 đều đặt nó ở 7.x.
Nếu Iris đề xuất đổi layout, đề xuất đó ghi vào §7.x backlog, **không** vào Olympia.

**Điều Iris phải cam kết ngược lại:** sau Olympia, layout của 7 kiểu `std/` **có thể đã
đổi** (arena, `T&`) — Olympia ghi mỗi lần đổi vào `O_NOTES.md`, và Iris phải đọc log đó trước
khi phát hành bản cuối. Đây là hợp đồng hai chiều, không phải một chiều.

**`max_align_t` (16 hay 8) và layout class thuộc 7.x** — `deferred.md` §2.3 đã đặt chúng
ở đó. Iris **được đề xuất**, Vyn chỉ **chốt** khi mở 7.x. Olympia không trả lời hai câu này.

### 2.4. O6 — Demeter: ABI tương thích (Olympia mở rộng) — **bị chặn**

**Ý đưa vào đúng.** Mốc "trao đổi được object với C++" là mốc có ý nghĩa thật với người dùng
Vyn cấp cao hơn "ít `unsafe`": nó kiểm được bằng máy (gọi `std/vector` từ một file `.cpp`), và
nó là lý do tồn tại của cả dòng `docs/Interoperability/`. Và làm ngay sau O5 là đúng thời
điểm rẻ nhất: `std/` vừa được viết lại, chưa có ai dùng, chưa có ABI nào phải giữ.

**Nhưng nó không thể mở ngay bây giờ**, vì ba việc dưới đây **phải quyết trước** và cả ba
đều thuộc về bạn, không phải Iris:

| # | Câu hỏi | Vì sao chặn | Đáp án mặc định nếu không chọn |
|---|---|---|---|
| 1 | **`long` theo LP64 hay LLP64?** | Quyết định toàn bộ bảng ánh xạ kiểu; `spec/types.md` §2.2 hiện ghi sai ("8 byte (x64)") trong khi Win64 là 4 | LP64 (theo C++/Linux) |
| 2 | **Itanium hay MSVC?** | “Cả hai” là hai vtable khác nhau, hai bộ mangle khác nhau — không cùng tồn tại được trong một build | **Itanium** (`deferred.md` §2.3 đã đề xuất, vì LLVM/clang dùng) |
| 3 | **`max_align_t` = 16 hay 8?** | 16 (LLVM x64) phá by-value với MSVC; 8 phá by-value với LLVM | 16, và **từ chối** truyền by-value sang MSVC |

**Tại sao tôi đề nghị nó đứng ngoài (hoặc gắn nhãn "Olympia mở rộng — bị chặn"), chứ không
phải "chiến dịch thứ 7 của Olympia":**

- **Chi phí O6 lớn gấp mười O1–O5.** Đổi ABI = đổi `sizeof`, vị trí `vptr`, thứ tự vtable —
  `selfhost/golden/manifest.txt` có **844 dòng**; mọi record đụng struct/class phải re-bless,
  và **không** re-bless nào là "sửa cho khớp" — mỗi cái là một quyết định ABI phải chứng minh.
- **Nó đảo ngược "bán kính nổ" (blast radius).** O1–O5 giảm dần: O1 chạm `std/` + cấp phát,
  O5 chạm accessor. O6 chạm **mọi object** trên **mọi nền tảng**.
- **Nó không phải "trả nợ", nó là "mở tính năng".** Nợ đã biết ở `deferred.md` §2.3 là
  *cố ý* — "vi phạm cả Itanium lẫn MSVC là **có chủ ý**". Trả một món nợ cố ý là **tính năng mới**.
  Và luật **L1** của Olympia ghi: trong Olympia không thêm tính năng. O6 nếu mở là **vi phạm chính
  luật của chính nó**.

**Thống nhất đề xuất (đường đi rẻ nhất, không phải đường nhanh nhất):**

1. **Iris xong trước O0** — nó là **bản đồ**: bảng kiểu theo LP64/LLP64, bảng layout class,
   bảng 7 kiểu `std/`. Iris **mô tả**, không quyết (§2.3).
2. **O0–O5 chạy như cũ**, dùng bản đồ đó. Mỗi lần Olympia đổi layout `std/` → ghi vào
   `O_NOTES.md` (đã có ở §2.3).
3. **O6 chỉ mở khi**: (a) câu 1 và câu 2 ở bảng trên **đã có đáp án**, (b) O0–O5 xong, (c) có
   **golden ABI fixture** cho **cả hai** nền tảng trước khi sửa dòng codegen nào.

**Điều kiện tiên quyết cho O6 — nếu là Linux-first thì dễ hơn nhiều.** Hiện repo chỉ build trên
Win64 (LLP64, MSVC). O6 mà làm **Linux-first** (Itanium + LP64) thì: `long` giữ đúng nghĩa
C++ (8 byte), Itanium là ABI LLVM/clang dùng, và **không phải giữ ABI gì của MSVC** — đây là
đường đi mà `deferred.md` §2.3 đã vạch. Làm Windows-first thì phải giải cả ba câu trên cùng lúc.

---

**Không có trong Olympia** (quyết định dứt khoát, ghi ra để không ai mở lại):

- **Tagged union / `enum` có payload** — 308 khối, nhưng là **thay đổi cú pháp**; thuộc 0.8.
  Ghi nhận: O5 xong vẫn còn ~100 khối `this.u.` cho tới 0.8.
- `unverified fn` (spec/ownership.md §7.7 → 0.7.1) — chờ nhu cầu FFI thật.
- Provenance side-table đầy đủ (§7.6) — chỉ land phần `discard` ở O4.
- Toàn bộ `I7`–`I10` của [PLAN.md](PLAN.md) §8.

---

## 3. Cam kết số và điều kiện dừng

### 3.1. Ba chỉ số đo chất lượng (L10: đây mới là bằng chứng)

| Chỉ số | Định nghĩa | Đo ở | Ngưỡng |
|---|---|---|---|
| **R-ref** | % file hợp lệ trong `selfhost/` + `std/` bị compiler từ chối | O0, mỗi chiến dịch | ≤ **2%** |
| **R-false-accept** | Số file trong **corpus âm** (chắc chắn phải lỗi) mà compiler **chấp nhận** | O0, mỗi chiến dịch | **không tăng** giữa hai lần đo |
| **Line coverage** | % dòng logic trong `selfhost/` + `std/` nằm **ngoài** khối `unsafe`/`unverified` | O0, mỗi chiến dịch | **không giảm** |

**Corpus âm độc lập** (dựng ở O0, đóng băng, do **không ai trong chiến dịch đó viết**): use-after-move,
double-free, borrow văng ra ngoài scope, đọc sai tag của union, out-of-bounds do `sizeof` sai,
`return` con trỏ tới biến local. Mỗi file có đầu `//@ expect: reject` và mã chẩn đoán.

**Bảng audit `ORACLE_BUGS.md`** (dựng ở O0): 57 mục loại A, mỗi mục một fixture hồi quy,
cột trạng thái `fixed` / `accepted until O<x>` / `open`.

### 3.2. Định hướng `unsafe` (không phải cam kết)

| Mốc | `unsafe` **có lý do** trong `selfhost/`+`std/` | Ghi chú |
|---|---|---|
| Baseline (O0) | **1 737** khối (1 676 `selfhost/` + **61** `std/`), **0** khối có lý do `// O<n>:` | toàn bộ khối hiện tại không có lý do |
| Sau O1 | kỳ vọng ~900 | chỉ đếm khối có lý do (L4′) |
| Sau O3 | kỳ vọng ~800 | phần A còn lại |
| Sau O5 | kỳ vọng ~400 | R1–R9 che phần lớn `->` |

**Đây là định hướng, không phải nghiệm thu.** Trượt định hướng mà ba chỉ số §3.1 xanh →
chiến dịch **vẫn được nghiệm thu** (và ghi lại vì sao dự tính sai). Ngược lại, đạt định
hướng mà R-false-accept tăng → **trượt**, phải làm lại.

### 3.3. Điều kiện dừng cứng

Trượt bất kỳ điều nào thì đóng Olympia và chuyển sang 0.8 (chỉ thư viện), đúng ranh giới
[PLAN.md](PLAN.md) §0:

1. `check_golden.ps1` xanh trên **golden-self** sau từng chiến dịch (không chỉ ở cuối).
2. `check_repro.ps1` xanh ở các mốc O1, O2, O5.
2b. **L11 vi phạm**: `std/` bị bỏ lại sau một chiến dịch (số `unsafe` hoặc `T*` của `std/`
   giảm chậm hơn `selfhost/`) → dừng, không sang chiến dịch tiếp.
3. **R-false-accept tăng** giữa hai lần đo liên tiếp → dừng, sửa arena/luật trước khi đi tiếp.
4. R-ref ≤ 2% trên corpus `selfhost/` + `std/`; vượt thì **sửa luật**, không nới code.
5. Từ O2 trở đi: `--audit-unsafe` báo đúng số depth, không âm, không dư.
6. **Line coverage giảm** → dừng: `unsafe` nhỏ hơn nhưng logic được kiểm ít hơn là **thua**.
7. Tỉ lệ commit fix / commit code trong 4 tuần gần nhất **không tăng**.

---

## 4. Chi tiết từng chiến dịch

### O0 — Zeus: cổng đo, chốt baseline (làm trước tiên)

**Mục.** Cho mọi chiến dịch sau một số so sánh được. Không có O0 thì mỗi commit chỉ là
cảm giác, và luật P1 của PLAN.md (*đo trước khi sửa*) bị vi phạm ngay chiến dịch đầu.

**Việc.**

- `selfhost/audit_unsafe.ps1`: đếm khối `unsafe { }` trong `selfhost/` + `std/` (trừ
  `corpus/`, `golden/`), phân loại theo **nguyên nhân** thay vì theo file:

  | Nhóm | Dấu hiệu | Số call hôm nay | Chiến dịch xử lý |
  |---|---|---|---|
  | **N1** cấp phát tay | `__vyn_alloc`, `__vyn_free` | **1 039** (457+582) | O1 |
  | **N2** union không tag | `this.u.` | **308** | 0.8 |
  | **N3** cast xoá kiểu | `(void*)` | **102** | O1 |
  | **N4** deref raw | `->` | **529** | O5 |
  | **N5** kiểm luật | `require_unsafe` | **16** | giữ nguyên |

  (N1 và N4 chồng lấp một phần — script phải báo **cả hai** cách đếm: theo dòng và theo khối.)
- **`-Explain` (L4′)**: đếm riêng số khối có dòng `// O<n>: <lý do>` ngay trên. Baseline
  hôm nay là **0/1 737** — con số này là mẫu số thật của Olympia, không phải 1 737.
- **`-Split` (L11)**: mọi con số báo **hai dòng** `selfhost/` và `std/` tách riêng, cộng tổng.
  Baseline `std/`: **61** khối `unsafe`, **4** khai báo `T&`, **~4** `const T&`. Không có
  chế độ này thì `std/` sẽ trôi khỏi cam kết mà không ai thấy.
- **`-Coverage`**: tính **line coverage của phần đã kiểm** — số dòng logic nằm ngoài mọi khối
  `unsafe`/`unverified` chia cho tổng dòng logic, theo từng file và toàn bộ.
- **R-ref**: biên dịch lại `selfhost/**/*.vyn` + `std/**/*.vyn` ở trạng thái hiện tại, đếm
  số file bị từ chối làm **mẫu số**; sau này cùng phép đo trên trạng thái mới.
- **Corpus âm độc lập** — `selfhost/corpus/negative/` (mới), mỗi file một chẩn đoán kỳ vọng:

  | Nhóm | Ví dụ | Chẩn đoán kỳ vọng |
  |---|---|---|
  | use-after-move | đọc biến sau `move(x)` | (đã có ở `corpus/hir/move/44`, kiểm lại) |
  | double-free | `__vyn_free(p); __vyn_free(p);` | phải reject |
  | borrow văng scope | `T&` sống qua scope của owner | reject |
  | union sai tag | ghi tag A, đọc field của B | (0.8 mới kiểm được) |
  | `sizeof` sai | `sizeof(T) * n` khi T có padding | chạy sai kết quả |
  | trả con trỏ local | `T* f() { T x; return &x; }` | reject |

  Corpus này **đóng băng sau O0**, chỉ thêm khi có bug thật, và **không được sửa** trong
  chính chiến dịch đang dùng nó để nghiệm thu (L8).
- **Bảng audit `ORACLE_BUGS.md`**: 57 mục loại A, mỗi mục một fixture hồi quy + cột trạng
  thái `fixed` / `accepted until O<x>` / `open`. Đây là **đầu vào của L9**.
- Ghi baseline vào `selfhost/O_NOTES.md` (mới), cùng format `H9_NOTES.md`/`H10_NOTES.md`.

**Không làm.** Không sửa compiler. Không đụng `spec/`. Không re-bless golden.
**Không** đặt `accepted until` — việc đó thuộc về chiến dịch chạm tới mục đó.

**Xong khi.** Script chạy < 30 s; bảng N1–N5 khớp số đếm tay ở §0 (sai ≤ 2%); in được
**5 con số**: tổng khối, khối có lý do, R-ref, R-false-accept, line coverage.

---

### O1 — Prometheus: arena, xoá 1 000 khối

**Mục.** Nợ lớn nhất là cấp phát tay. Compiler là chương trình cấp-và-bỏ-theo-pha: HIR
sống đến hết codegen, MIR sống đến hết emit. Rust viết việc này bằng `TypedArena`/
`bumpalo` với **0 `unsafe` ở tầng dùng**; `selfhost/` làm bằng malloc/free tay nên mỗi
`free` là một khối `unsafe`.

**Việc.**

- `std/arena.vyn`: `arena_alloc<T>`, `arena_alloc_array<T>`, `arena_free_all()`,
  `arena_reset()`. **Không** free từng phần tử. **Không** cần `unsafe` ở tầng dùng.
- Đổi theo thứ tự file có `alloc`+`free` nhiều nhất (đo trước khi làm):

  | File | alloc | free |
  |---|---|---|
  | `mir/mir_builder.vyn` | 86 | 86 |
  | `hir/hir_builder.vyn` | 87 | 84 |
  | `parsing/preprocessor.vyn` | 31 | 63 |
  | `mir/interpreter.vyn` | 41 | 48 |
  | `codegen/codegen.vyn` | 19 | 46 |
  | `parsing/parser.vyn` | 37 | 36 |
  | `codegen/emitter.vyn` | 43 | 34 |
  | `app/main.vyn` | — | 30 |

- Mỗi file một commit; đo lại **cả 5 con số** của O0 sau từng commit, không chỉ tổng khối.
- `std/rt.vyn` (24 khối) đi kèm — deallocator của nó là một phần của arena.
- **L11**: `std/` đi cùng đợt, không để sau. `std/` có **61** khối `unsafe` trong tổng 1 737;
  nó nhỏ nhưng **dạy học**, nên `std/` phải hết `__vyn_alloc`/`__vyn_free` tay **trong O1**,
  không phải mục riêng cho 0.8.
- **Arena không lộ quyền sở hữu ra ngoài (luật ABI, §2.3).** Arena sở hữu và tự free
  **toàn bộ**; **không** trả con trỏ, không `arena_release()` công khai, không header cho
  người dùng. `__vyn_alloc`/`__vyn_free` **vẫn giữ trong runtime** cho FFI — chỉ **ngừng
  dùng nội bộ**. Đây là ngả rẽ duy nhất giữa Olympia và **Iris**: nếu arena trả ownership ra
  biên FFI thì nó đã thành một **quyết định ABI**, đúng thứ `spec/deferred.md` §2.3 hoãn tới
  7.x. Không lộ ownership → ABI Vyn↔C++ không bị đụng dù một byte.

**Nghiệm thu (L8, L10).** Không nghiệm thu bằng tổng `unsafe`. Phải có:

1. **R-false-accept không tăng** trên corpus âm (arena sai vòng đời là kiểu bug dễ sinh nhất
   ở chiến dịch này — double-free và use-after-free sẽ lộ ra đây, không lộ qua `unsafe`).
2. 0 rò rỉ: chạy corpus lớn hai lượt, so RSS đỉnh; chênh > 5% là trượt.
3. 57 mục `ORACLE_BUGS.md` **không mục nào chuyển từ xanh sang đỏ**.
4. Line coverage **không giảm**.
5. **ABI không đổi**: `git diff` không thêm một chữ ký `extern "C"` nào và không thêm một
   symbol `__vyn_*` mới; arena không xuất hiện trong bất kỳ header công khai nào. Đây là
   cách kiểm bằng máy cho luật *arena không lộ ownership*.

**Không làm.** Không đụng `this.u.` (union). Không đổi `T*` công khai. Không xoá
`__vyn_alloc`/`__vyn_free` khỏi runtime (FFI vẫn cần) — thứ bị xoá là **cách dùng chúng
nội bộ**, không phải bản thân chúng.

**Xong khi.** Bốn mục nghiệm thu ở trên xanh + `check_golden.ps1` + `check_repro.ps1` xanh.
Tổng `unsafe` **được ghi lại** nhưng **không phải điều kiện** (L10).

---

### O2 — Athena: `has_mutable` thành counter

**Mục.** Sửa defect đã biết từ trước I1 nhưng bị hoãn sang `I9`/0.7.3 (PLAN.md:68) vì
phải migrate `unverified` — mà `unverified` đang là **0 hit**, tức không có gì để migrate.
Đây là việc **thuần kỹ thuật**, không đổi API người dùng, và rẻ nhất khi chưa có ai dùng.

**Chỗ sửa** (`selfhost/mir/mir_builder.vyn`):

| Dòng | Hiện tại | Sau |
|---|---|---|
| 48 | `long has_mutable;` | `long mutable_depth;` |
| 1235 | `has_mutable = 0` (tạo state) | `mutable_depth = 0` |
| 1301, 1332, 1338, 1395 | đọc/ghi boolean | `+= 1` / `-= 1` |
| 1504 | `has_mutable = 0` (release) | `-= 1`, kèm assert `>= 0` |

`has_mutable` là bộ đếm của **`T&`** (`&mut T`); nó nằm cạnh `shared_count` — bộ đếm của
**`const T&`** (`&T`) — trong cùng `struct BorrowState`. §2.1 giải thích vì sao đây là
sửa-lỗi chứ không phải thêm-khái-niệm: `shared_count` đã đếm nhiều từ đầu, chỉ
`has_mutable` là boolean.

**Việc kèm theo (không tách được).**

- `release_borrows_in_scope` (**hiện tìm outermost→outermost, ngược `check_borrow`**):
  đổi sang innermost→outermost cho cùng quy ước, **hoặc** pin sự bất đối xứng bằng một
  fixture nếu nó là chủ ý. Hiện comment tại chỗ gọi nó là *measured asymmetry* — phải
  biến comment thành fixture hoặc sửa code, không để lơ.
- Fixture accounting: fixture mới kiểm `mutable_depth` không âm, không dư sau mỗi block,
  chạy qua `--audit-unsafe`.
- **Đối xứng với `const T&`**: nhiều `T&` lồng nhau ở hai scope khác nhau phải cho
  `mutable_depth == 2`; một `T&` ở scope trong kết thúc → `1`, không phải `0` (đây chính là
  lỗi hiện tại với boolean). Cùng lúc đó nhiều `const T&` vẫn phải cho `shared_count >= 2`
  — fixture cặp cho cả hai chiều.

**Không làm.** **Không** đổi hành vi `unsafe`/`unverified`. **Không** đổi chính sách
early-return của `unverified` (đó là quyết định của O3, sau khi có counter).

**Xong khi.** Borrow mutable lồng nhau đúng; fixture accounting xanh; golden re-bless
chỉ ở record có `--audit-unsafe` (`expected:O2`); `check_repro.ps1` xanh.

---

### O3 — Themis: tách `unsafe` khỏi `unverified`

**Mục.** Hôm nay `unsafe` = A + B1 + B2 + C1 (tắt 4 diagnostic borrow + ghi state)
([spec/ownership.md](spec/ownership.md) §7.1). Sau O3: `unsafe` = **A + C2** (quyền thao
tác thô + bỏ bounds check); `unverified` = **B1 + B2** (bỏ kiểm nhưng **không** cấp A).

**Việc.**

- Parse `unverified { }` (keyword mới — đây là **cú pháp duy nhất** Olympia được phép
  thêm; nằm ngoài L1 vì là điều kiện của chiến dịch, không phải tính năng mới).
- Guard hiện có: `check_borrow` `:1273`, `check_assign_borrow` `:1369`, `check_return`
  `:1643`, `check_ref_binding` `:1755`, `register_borrower` `:1431`; `check_store` `:1805`.
  Mỗi guard phải phân biệt **thoát theo A** hay **thoát theo B1/B2**.
- Fixture âm (phải **reject**) và dương (phải **accept**) cho từng guard — nhưng đây là
  fixture **do chiến dịch này viết**, nên **không đủ** để nghiệm thu (L8). Nghiệm thu dùng
  corpus âm độc lập của O0.
- Docs: [docs/Ownership/Unsafe_vs_Unverified.md](docs/Ownership/Unsafe_vs_Unverified.md)
  đổi trạng thái từ *accepted design, not shipped* sang *shipped ở Olympia/O3*.
- **Sau khi có O2**, quyết định lại: `unverified` có bật early-return không (giờ an toàn
  hơn vì counter đúng), và ghi lý do chọn/bỏ vào `O_NOTES.md`.

**Không làm.** Không đổi C2 (bỏ bounds check còn nguyên, là nợ có tên ở §7.5).
Không làm `unverified fn` (chờ FFI thật).

**Nghiệm thu (L8).**

1. **Corpus âm độc lập (O0) — toàn bộ nhóm borrow/lifetime phải bị reject.** Đây là lần
   đầu máy kiểm tra chạy thật, nên nếu corpus âm vẫn `accept` thì việc **không** chạy
   `check_borrow` trong `unsafe` trước đây đã che lỗi, không phải chỉ che cảnh báo.
2. **Toàn bộ fixture dương cũ vẫn accept** — corpus 1116 fixture; bất kỳ file nào chuyển
   từ accept sang reject là **R-ref tăng**, phải ghi vào `O_NOTES.md` kèm lý do.
3. `unsafe` = A + C2 đo được: `--audit-unsafe` không còn ghi B1/B2 cho khối `unsafe`.
4. Toàn bộ `selfhost/` + `std/` migrate sạch `unverified` (cổng PLAN.md §1.1 *ownership*).
5. Line coverage **không giảm** — dù khối `unsafe` đổi tên thành `unverified`, logic được
   kiểm không được ít đi.

**Xong khi.** Năm mục trên xanh. Tổng `unsafe` được ghi lại, không phải điều kiện.

---

### O4 — Hermes: `expected` có must-use

**Mục.** Ask 4 của Loki, đo lại trên HEAD: `std/expected.vyn` là struct 3 field
(`bool hasValue; T value; E error;`), **không** `must_use`, **không** API, và một
`expected` bị bỏ rơi **compile bình thường** (đã kiểm bằng probe).

**Việc.**

- `discard e;` (hoặc `must_discard e;` — chốt ở chiến dịch), **không** dùng attribute.
- Lint phía HIR: biểu thức kiểu `expected<T,E>` **phải** được dùng hoặc `discard`.
- `discard` phải **nằm dưới provenance** (ident→ident whitelist của §7.6), không phải
  một lint bên cạnh — nếu không, provenance sẽ ngụ ý *không ai bỏ qua lỗi*, là sai.
- Bổ sung API tối thiểu cho `expected`: `has()`, `value_or()`, `map()` — **bắt buộc**,
  vì must-use trên struct trần chỉ bắt người ta viết `if (r.hasValue)` tay.

**Không làm.** Không làm provenance side-table đầy đủ (§7.6 → 0.8). Không đụng `promise`.

**Xong khi.** Fixture drop `expected` ngầm bị **reject**; fixture `discard` xanh;
`discard` xuất hiện trong provenance output.

---

### O5 — Hephaestus: `T&` reborrow, thay `T*` + `unsafe`

**Mục.** 277 chữ ký hàm dùng `T*`, 529 deref `->`, và toàn bộ accessor của compiler là
`T*` + `unsafe`. `T&` đúng nghĩa (reborrow + NLL-lite, tức Ask 2 của Loki) là thứ cho
phép xoá chúng mà **không** thêm khái niệm mới cho người dùng.

**Ràng buộc cú pháp (L1).** Vyn giữ **cú pháp C++**, không theo Rust. Hai dạng tham chiếu
của C++ **đã đủ** để diễn đạt hai chế độ mượn của Rust — xem bảng §2.1:

| Vyn (cú pháp C++) | Rust tương đương | Nghĩa |
|---|---|---|
| **`T&`** | **`&mut T`** | borrow **exclusive** — một tại một thời điểm, được ghi qua nó |
| **`const T&`** | **`&T`** | borrow **shared** — nhiều cái cùng lúc, chỉ đọc |

Nghĩa là Olympia **không cần thêm cú pháp nào**: không `&mut`, không `&T`, không đảo vị trí
`&`. Việc phải làm chỉ là **cho `T&` và `const T&` hoạt động đúng ngữ nghĩa** đã ghi ở
[spec/ownership.md](spec/ownership.md) §3.1–§3.3 (parser đã nhận `const T&` — danh sách
§8 dòng 444 đánh dấu `[x]`). Đây là lý do O5 là chiến dịch **rẻ**, không phải cuộc port
sang cú pháp mới.

Khi đọc Ask 2 của Loki phải dịch ký hiệu: `&T` → **`const T&`**, `&mut T` → **`T&`**. Còn
`&T` trong tài liệu Rust **không** phải cú pháp của Vyn.

**Việc.**

- `T&` (= `&mut T`) giữ exclusive borrow, reborrow ngầm qua method, kết thúc bởi NLL-lite.
- `const T&` (= `&T`) giữ shared borrow — nhiều cái cùng lúc, đúng §3.1 của spec. Trường
  `shared_count` phục vụ đúng việc này và **đã đúng** từ trước O2.
- Chuyển accessor `T* get_x()` → `T& x()` / `const T& x()`, `void set_x(T*)` → `void x(T&)`
  — **chỉ** ở chỗ không phải FFI. Đây là **đổi kiểu**, không đổi cách gọi: `a.x() = 1;`
  vẫn như cũ; `const` thêm vào ở accessor chỉ đọc.
- Giữ `T*` cho: `import c` (**2 file**: `codegen.vyn`, `std/rt.vyn`), runtime, DI. `import cpp`
  hiện **0 file** — chưa có object C++ nào trong build.
- **L11**: accessor của `vector`, `slice`, `hash_map`, `unique_ptr` chuyển **cùng đợt** với
  `selfhost/`. Đây là nơi viết mẫu `const T&` (toàn repo chỉ **~4** chỗ) — `std/` phải có
  ít nhất một `const T&` cho mỗi lần `T&` để người dùng thấy cả hai dạng.

**Không làm.** Không xoá `T*` khỏi ngôn ngữ (FFI cần). Không tagged union (308 khối — 0.8).

**Nghiệm thu.**

1. R-ref ≤ 2% và **R-false-accept không tăng** trên corpus âm (reborrow sai là cách sinh
   borrow-alias bug nhanh nhất — corpus âm nhóm *borrow văng scope* phải bắt được).
2. **Line coverage tăng** — đây là chiến dịch duy nhất kỳ vọng chỉ số này tăng, vì phần
   lớn logic accessor đang nằm trong `unsafe` chuyển sang được kiểm.
3. `check_golden.ps1` + `check_repro.ps1` xanh.
4. **L11**: tỉ lệ `T*` trên `T&` trong `std/` **không cao hơn** `selfhost/`; `std/` không còn
   accessor nào trả `T*` cho code không-FFI.

**Xong khi.** Bốn mục trên xanh. Tổng `unsafe` được ghi lại, không phải điều kiện.

---

### O6 — Demeter: ABI tương thích (Olympia mở rộng) — 🚫 **chặn**

**Trạng thái: bị chặn.** Lý do và ba câu hỏi phải trả lời trước ở **§2.4**. Mục này ghi lại
**kế hoạch nếu mở**, để nó không bị tưởng là "quên" — và cũng để không ai mở nó nửa vời.

**Điều kiện mở (cả ba, không thoả một cái nào thì không mở):**

1. `long` = **LP64 hay LLP64** — đã chốt. `spec/types.md` §2.2 đã sửa cho đúng.
2. ABI mục tiêu = **Itanium** (đề xuất) — đã chốt. Ghi vào `deferred.md` §2.3.
3. O0–O5 xong và audit độc lập (§6) xanh.

**Việc (nếu mở).**

- **Golden ABI fixture trước, sửa code sau.** Fixture hình học (`sizeof`, `alignof`, offset
  từng field, offset `vptr`) cho một bộ kiểu cố định, so với `clang -cc1 -fdump-record-layouts`.
  Không có fixture này thì mọi thay đổi layout là mù.
- Vtable: **thêm cặp RTTI 2 slot đầu** (offset-to-top / typeinfo), đổi tên vtable sang đúng
  Itanium (`_ZTV` đúng chuẩn, không chỉ "hình dạng"), rename mangle hàm từ MSVC sang Itanium
  (`emitter.vyn:2274`).
- Thunk điều chỉnh `this` cho đa kế thừa; `noexcept`; `#pragma pack`.
- `max_align_t`: chốt theo lựa chọn ở §2.4, hoặc từ chối by-value sang nền tảng còn lại.
- Mangle **template specialization** (`emitter.vyn:2084` đang `fail`).
- Layout **7 kiểu `std/`** (`vector`, `string`, `hash_map`, `hash_set`, `slice`, `unique_ptr`,
  `optional`/`expected`, `rt.__vyn_file`) khớp C++ **nếu** Iris chốt được ánh xạ — nếu không
  thì giữ layout riêng và **đổi tên** để không ai tưởng nó là `std::vector`.

**Không làm.** Không đổi cú pháp (vẫn L1 — ABI là **ngữ nghĩa máy**, không phải cú pháp). Không
thêm `dynamic_cast`/`typeid` (đó là 7.x, cần RTTI đầy đủ). Không đổi `std/` layout nếu Iris
chưa chốt.

**Nghiệm thu (nếu mở).**

1. Một file `.cpp` thuần gọi được kiểu tương đương `std::vector` của Vyn **không wrapper**,
   chạy đúng trên **Win64 và Linux**. Một hàm ảo gọi được từ C++ qua vtable.
2. Golden ABI fixture xanh trên **cả hai** nền tảng, so với `clang` layout.
3. **Không fixture nào cũ đỏ** — nếu có, mỗi cái phải được ghi lý do, không re-bless hàng loạt.
4. `check_repro.ps1` xanh (self-link vẫn đúng sau khi đổi vtable layout).

**Ước lượng.** Đây là chiến dịch **lớn nhất** trong Olympia nếu mở, vì nó chạm mọi object.
`manifest.txt` có **844 dòng** golden; mọi record đụng struct/class đều phải re-bless có lý do.

---

## 5. Nhật ký tiến độ

Năm cột số, không phải một. Cột `unsafe` để **định hướng**; ba cột giữa là **nghiệm thu**.

| Chiến dịch | Commit | `unsafe` (khối / có lý do) | R-ref | R-false-accept | Line coverage | Ngày | Ghi chú |
|---|---|---|---|---|---|---|---|
| **Iris** (tiền O0) | — | — | — | — | — | | Bản đồ ABI Vyn ↔ C++ (§2.3). **Xong trước khi mở O0** |
| — (baseline) | `6e912dc` | **1 737 / 0** | chưa đo | chưa đo | chưa đo | 2026-12-02 | HEAD khi mở Olympia |
| O0 | | | | | | | |
| O1 | | | | | | | |
| O2 | | | | | | | |
| O3 | | | | | | | |
| O4 | | | | | | | |
| O5 | | | | | | | |
| **O6** (Demeter) | | không áp | — | — | — | | 🚫 **bị chặn** — cần §2.4 câu 1–2 trả lời trước |

---

## 6. Audit độc lập — cổng nghiệm thu cuối (L8)

Đây là phần **xoá nỗi lo "ít `unsafe` ≠ ít lỗi"**. Olympia chỉ được coi là xong khi một
**audit độc lập** — do người **không viết chiến dịch nào** trong O0–O5 chạy — xác nhận.

### 6.1. Phạm vi audit

| Việc | Cách chạy | Kết quả ghi vào |
|---|---|---|
| Rà 57 mục `ORACLE_BUGS.md` loại A | fixture hồi quy của O0 | cột trạng thái §6.2 |
| Chạy **corpus âm độc lập** (O0) | `check_negative.ps1` | R-false-accept |
| Đo **line coverage** | `audit_unsafe.ps1 -Coverage` | % đã kiểm |
| Kiểm **không chơi số** (L4′) | `audit_unsafe.ps1 -Explain` | khối không có lý do |
| Chạy full corpus 1116 fixture × 10 mode | `check_golden.ps1` | xanh/đỏ |
| Đo lại `selfhost/` tự biên dịch chính nó (F2) | `build.ps1 -SelfLink` | stage1 == stage2 |

### 6.2. `ORACLE_BUGS.md` — mục `accepted` phải hết hạn (L9)

**Hiện trạng** ([selfhost/ORACLE_BUGS.md](selfhost/ORACLE_BUGS.md) §9, chốt H10.18):
**57** mục loại A — **55 `fixed`**, **2 `accepted`** (M2, P5); ngoài ra **5** mục loại B
`accepted`, **15** gap loại D. Tức hôm nay **7 mục đang `accepted` không có hạn**, trong đó
**2 mục loại A là hành vi *sai* còn sống trong compiler**.

Cách đọc cột **Port** hiện tại: `H10.x` / `H9.x` = đã xử lý. Đây là **tham chiếu lịch sử**,
không phải **hạn sửa**. Olympia đổi sang cột trạng thái có hạn:

Mỗi mục loại A phải rơi vào **đúng một** ô:

| Ô | Nghĩa | Bắt buộc |
|---|---|---|
| `fixed` | đã sửa, có fixture hồi quy xanh | — |
| `accepted until O<x>` | biết sai, cố ý giữ tới chiến dịch `O<x>` | phải có lý do + ngày |
| `open` | biết sai, chưa biết sửa khi nào | **không được có** khi đóng Olympia |

Áp ngay ở O0: **M2** và **P5** phải nhận một `until` (hoặc chứng minh là *không* sai).
Bốn mục loại B `accepted` đi cùng quy tắc.

**Quy tắc**: quá hạn `until` mà vẫn `accepted` → **cổng CI đỏ**. Đóng Olympia khi
**không còn ô `open`** và **không còn mục quá hạn**. Con số mục `accepted` được ghi lại
nhưng **không cần bằng 0** — có hàng vi phạm cố ý (bug-compat) là chấp nhận được **nếu
có hạn**.

### 6.3. Ba câu audit phải trả lời được

1. **Có lỗi nào lộ ra trong O1–O5 không?** (arena đổi vòng đời, `T&` đổi quan hệ mượn —
   hai chỗ dễ sinh bug nhất). Ghi **số bug phát hiện** — đây là chỉ số **tích cực**:
   phát hiện nhiều = corpus tốt, không phải làm ăn kém.
2. **Có khối `unsafe` nào bị gộp để hạ số không?** Đếm khối **có lý do**; khối không lý do
   không được tính.
3. **Code Vyn giờ có *đúng* hơn không, hay chỉ *ít `unsafe`* hơn?** Trả lời bằng
   R-false-accept + line coverage, **không** bằng tổng khối.

### 6.4. Điều audit **không** làm được (ghi ra để không hứa quá)

- **Không** chứng minh code đúng. Corpus âm chỉ bắt được **lớp lỗi đã biết cách viết**;
  lỗi chưa ai nghĩ ra thì vẫn lọt.
- **Không** thay được oracle đã xoá ([H9.9](OLD_PLAN2.md)). Không có bản C++ để đối chiếu
  hành vi — chỉ có golden-self và fixture.
- **Không** đo được lỗi **chỉ lộ khi chạy** (heap corruption, race). Với race: chưa có thread,
  nên đây là **may mắn tạm thời**, không phải bằng chứng an toàn.

---

## 7. Đóng Olympia

Olympia đóng khi **hoặc**:

1. **Audit độc lập (§6) xanh**: không còn `open` trong `ORACLE_BUGS.md`, không mục quá hạn,
   R-false-accept không tăng, line coverage không giảm → mở lại dòng tính năng (0.8 chỉ thư
   viện, đúng PLAN.md §0), và **chỉ khi đó** tagged union mới được xét.
2. Một điều kiện dừng ở §3.3 trượt → đóng sớm, ghi lý do vào §5, chuyển 0.8.

**`unsafe` ≤ 400 không nằm trong điều kiện đóng.** Nếu audit xanh mà tổng còn 700 khối đều
có lý do, Olympia vẫn đóng — vì nợ đã được **khai báo**, không còn **giấu**.

**Kế thừa.** Sau Olympia, `selfhost/` là code **dùng ngôn ngữ như người dùng** — tức
từ đó mọi thay đổi ngữ nghĩa lại có reverse: nếu `selfhost/` vấp, **luật sai**, không
phải code sai. Đó là giá trị thật của việc trả nợ: biến `selfhost/` từ **gánh nặng**
thành **corpus kiểm chứng**.

---

## 8. Liên kết

- [PLAN.md](PLAN.md) — 0.7.0 + `I1`…`I1d` (đóng băng, không xoá)
- [OLD_PLAN2.md](OLD_PLAN2.md) — 0.5 self-host + 0.6 `H10`
- [spec/ownership.md](spec/ownership.md) §7 — năm năng lực, §7.3 lý do không early-return
- [docs/Ownership/Unsafe_vs_Unverified.md](docs/Ownership/Unsafe_vs_Unverified.md)
- [selfhost/O_NOTES.md](selfhost/O_NOTES.md) — nhật ký chiến dịch (tạo ở O0)
- [selfhost/ORACLE_BUGS.md](selfhost/ORACLE_BUGS.md) — 57 mục loại A, đầu vào của L9
- [spec/deferred.md](spec/deferred.md) §2.3 — ABI nguồn, hoãn tới 7.x; nay có ghi chú
  "Olympia không mở ABI" để dự án **Iris** (ánh xạ ABI Vyn ↔ C++) đọc được