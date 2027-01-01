# Kế hoạch Vyn 0.7.x — Hoàn thiện ngôn ngữ, ABI và backend

- **Trạng thái**: ✅ **0.7.7 đã phát hành 2027-01-01** (tag `0.7.7`, GitHub Release `0.7.7` kèm asset compiler Win64/Linux) — **Hướng B — LLVM nhúng**: `W1` ✅ (0.7.6, static LLVM cho bản Linux release; `ldd` không còn `libLLVM.so*`; giữ `--llvm-shared` cho distro) + `W1-fix` ✅ (so hash runtime trong `check_golden.sh`) + `W2` ✅ (0.7.7, giảm phụ thuộc linker: ưu tiên `VYN_LINKER`, dò `lld-link`/`ld.lld` đi kèm hoặc hệ thống trước `clang++`, link COFF/ELF trực tiếp, vẫn cần CRT hệ thống, `import c`/`import cpp` vẫn cần compiler header khi link bằng lld trực tiếp) + `W2-fix` ✅ (pin `VYN_LINKER` + `-Linker clang++` trong `build.ps1`). Seed Win64 `C0136942…` (38 979 072 B) / Linux `9379B0FD…` (42 920 192 B); golden Win64 **1 211 / 14 327 / 0**, Linux **1 227 / 14 509 / 0**. 0.7.5 đã phát hành 2026-12-31 (tag `0.7.5`) — **An toàn bộ nhớ**: `I9` ✅ (borrow graph thật) → `I10` ✅ (C2: bounds check trong `unsafe`) → `I7` ✅ (`unverified fn`) → `Z2` ✅ (kiểm toán âm/dương + `I9-fix`) → `Z2.1`–`Z2.9` ✅ (sửa lỗi/FP kiểm toán độc lập vòng 2–5); seed Win64 `0330376B…` / Linux `809F673F…`. 0.7.4 đã phát hành 2026-12-28 (tag `0.7.4`; `I8` ✅, seed Win64 `9110A9CC…` / Linux `442267DC…`); 0.7.3 đã phát hành 2026-12-28 (tag `0.7.3`; `Z1a`–`Z1d` ✅, seed Win64 `E67CD99E…` / Linux `39D1268B…`); 0.7.2 đã phát hành 2026-12-28 (tag `0.7.2`; 0.7.1 giữ nguyên tag `0.7.1` = `92cbc01`; 0.7.0 Olympia giữ nguyên tag `0.7.0` = `3cb3c78`). Bàn giao **Loki** và **Iris** dùng 0.7.7. Trước `W1`, làm **`V1` — tài liệu + docs site** (không bump version compiler; docs site `https://vynlang.github.io/docs/`, dựng từ `docs/` bằng VitePress, chỉ docs site không landing page; đã deploy/live 2027-01-01 qua Pages repo `vynlang/docs`). Lộ trình sau 0.7.5: **hướng B (nhúng LLVM + phát IR trực tiếp trong bộ nhớ)** trước — `W1` (0.7.6, static LLVM cho bản Linux release) → `W2` (0.7.7, giảm phụ thuộc linker) → `W3` (0.7.8, emitter trực tiếp vào LLVM module); `Y1` dự phòng 0.7.9 (chỉ mở nếu có); `B0`–`B3` (backend C11 + VIB) dời 0.7.10–0.7.13, mã mới đi ngược bảng chữ (`Z` → `Y` → `W` → `V`…).
- **Cập nhật**: 2027-01-01 (rev 31 — **`W2` 0.7.7 phát hành — giảm phụ thuộc linker**: `find_linker`/`link_text` ưu tiên `VYN_LINKER`, rồi `lld-link.exe`/`ld.lld` cạnh driver, rồi `lld-link`/`ld.lld` trên `PATH` (Linux chỉ khi đủ CRT), rồi `clang++`/`clang`/`cc`/`gcc`; thêm nhánh link COFF trực tiếp (`/nologo /Brepro /subsystem:console /out:... /defaultlib:libcmt /defaultlib:oldnames`) và ELF trực tiếp (`--hash-style=gnu --build-id --eh-frame-hdr -m elf_x86_64 -dynamic-linker ... -no-pie`, CRT `crt1.o`/`crti.o`/`crtn.o`, `crtbegin.o`/`crtend.o`, `-lm -lstdc++ -lgcc -lgcc_s -lc`); dò CRT Linux trong `/usr/lib/x86_64-linux-gnu`, `/lib/x86_64-linux-gnu`, `/usr/lib64`, `/lib64`, `/usr/lib`, `/lib`, `gcc|cc|clang|clang++ -print-file-name=crtbegin.o`, fallback `/usr/lib/gcc/x86_64-linux-gnu/{22..10}`; `import c`/`import cpp` với lld trực tiếp dùng compiler header riêng (`clang++`/`clang`, Linux thêm `g++`/`gcc`), thiếu báo lỗi exit 2; `main.vyn` gọi `lk.set_argv0(argv0)`; `linker_probe` thêm `2>nul`/`2>/dev/null`; golden scripts + `bootstrap_smoke.ps1`/`build_link_smoke.ps1` pin/export `VYN_LINKER`; thêm `selfhost/check_linker.ps1`/`.sh` (SKIP nếu không có lld); giới hạn CRT/linker hệ thống + `lld-link.exe` 68 974 080 B (~69 MB) không đóng gói, tài liệu `VYN_LINKER` ở `README.md`/`selfhost/bootstrap/README.md`; seed Win64 refresh `C0136942…` (38 979 072 B) / Linux `9379B0FD…` (42 920 192 B), cả hai báo `vyn 0.7.7 (7f987ac4e6cb)`; `W2-fix` pin `VYN_LINKER` sau khi xác định `$clang` + truyền `-Linker clang++.exe` cho golden; golden Win64 **1 211 / 14 327 / 0**, Linux **1 227 / 14 509 / 0**; gói Win64/Linux 0.7.7; cập nhật §0/§6/G11/§8). 2027-01-01 (rev 30 — **`W1` 0.7.6 phát hành — static LLVM cho bản Linux release**: `selfhost/build.sh` mặc định `llvm-config --link-static --libs x86 passes` + `--link-static --system-libs`, thêm `-no-pie -Wl,--gc-sections -Wl,--as-needed -Wl,-s`; `--llvm-shared` giữ nhánh shared (rpath, export `VYN_LLVM_SHARED=1`) cho distro; self-link `codegen.vyn` đọc `VYN_LLVM_SHARED` và dùng cùng thứ tự cờ; Linux static `ldd` chỉ còn `libm`/`libz`/`libzstd`/`libstdc++`/`libgcc_s`/`libc`/`ld-linux` (không `libLLVM.so*`, `libz3`, `libxml2`), binary `42 903 808 B` (trước strip `62 567 000 B`; shared 0.7.5 `1 439 512 B`); seed Linux refresh `CE44E141…` (`42 903 808 B`, `vyn 0.7.6 (14db72ed5efc)`), seed Win64 giữ nguyên; `LICENSE-LLVM.txt` (Apache-2.0 with LLVM Exceptions) vào repo + package; `update_golden.ps1`/`.sh` nhận `W<n>`/`B<n>`/`-fix`; `W1-fix` sửa `check_golden.sh` so hash runtime không phân biệt hoa/thường; golden Win64 **1 211 / 14 327 / 0**, Linux **1 227 / 14 509 / 0**; gói Linux/Win64 0.7.6 thêm `LICENSE-LLVM.txt`, `PACKAGE.txt` cập nhật; cập nhật §0/§6/G11/§8). 2027-01-01 (rev 29 — **`V1` deploy docs site**: `vynlang/docs` và `vynlang/vynlang.github.io` đã được tạo; bật Pages (`build_type=workflow`, URL `https://vynlang.github.io/docs/`) cho `vynlang/docs`; thêm workflow `.github/workflows/pages.yml` checkout `vynlang/vyn` `main`, chạy `npm ci` + `docs:build` + `docs:check` rồi deploy Pages (trigger push `main`, schedule, `workflow_dispatch`); run `53006932940` **success**; site live trả 200 cho `/docs/`, `Ownership/OOP_Safety.html`, `/docs/icon.svg`; `vynlang/vynlang.github.io` mới chỉ có `LICENSE`, không đụng; sửa số golden stale ở đầu `README.md`; cập nhật §0/§6/G14/§8). 2026-12-31 (rev 28 — **`V1` — tài liệu + docs site trước `W1`, không bump version**: chốt làm V1 trước W1 (0.7.6 vẫn là W1); viết lại trang chuẩn OOP safety + sửa drift tài liệu; dựng docs site VitePress từ `docs/` với `base: '/docs/'`, URL `https://vynlang.github.io/docs/` (chỉ docs site, không landing page), thêm `docs:build`/`docs:check` + CI; cập nhật §0/§4/§6/§7/§8; repo/Pages đích chưa tồn tại nên deploy chờ hạ tầng). 2026-12-31 (rev 27 — **Metadata artifact v1 trong `B0`**: chốt thêm section `.vymeta` trong object (nguồn chuẩn) + sidecar tuỳ chọn, schema riêng, version/commit/target/ABI + danh sách export C định nghĩa trong object; deterministic (không timestamp/đường dẫn tuyệt đối; hash compiler = buildinfo/commit, không phải SHA binary để bootstrap giữ fixed point); công cụ đọc + cổng G13; làm sau `W3`, trước `B1`; cập nhật §0/§4/§6/§7/§8). 2026-12-31 (rev 26 — **Lộ trình sau 0.7.5 theo hướng B — nhúng LLVM + phát IR trực tiếp trong bộ nhớ**: chốt thứ tự `W1` (0.7.6) → `W2` (0.7.7) → `W3` (0.7.8) trước `Y1` (0.7.9, dự phòng) và `B0`–`B3` (0.7.10–0.7.13); static LLVM cho bản phát hành chính thức (Win64 đã static; Linux chuyển static, giữ flag dynamic cho distro), giảm phụ thuộc linker, thay emitter text + `LLVMParseIRInContext` bằng emitter trực tiếp vào LLVM module (giữ `--llvm` byte-exact hoặc re-bless `-Reason W3` có kiểm soát); thêm **quy tắc `-fix`** ở đầu file/§2 (P10): phát hiện lỗi khi làm bất kỳ kế hoạch nào thì sửa ngay, commit ngay với cùng mã mục đang làm kèm `-fix`; cập nhật §0/§4/§6/§7/§8). 2026-12-31 (rev 25 — **0.7.5 phát hành**: bump version `0.7.5` ở `selfhost/app/buildinfo.vyn:19`, `selfhost/build.ps1:52` + comment, `selfhost/build.sh:71` + usage; seed mới dựng từ cây bump trên commit `ed9a74d` (stage0 = stage1 Z2.9): Win64 `0330376B…` (38 970 880 B) / Linux `809F673F…` (1 439 512 B), cả hai báo `vyn 0.7.5 (ed9a74d5dfb2)`, cập nhật `.sha256` + `selfhost/bootstrap/README.md`; cổng trên cây bump với seed mới PASS: Win64 `build.ps1 -SelfLink -Golden` bootstrap PASS, stage1 == stage2 == self-link `0330376B…`, golden **1 211 / 14 327 / 0**; Linux `build.sh --self-link --golden` bootstrap PASS, stage1 == stage2 == self-link `809F673F…`, golden **1 227 / 14 509 / 0**; `check_repro.ps1` **REPRO PASS** (91 artifact: 46 object + 42 `.vym` + 3 executable, stage1 `0330376B…`); `i8`/`o4`/`o2` PASS; `o6a_abi` **87/87**, `o6a_interop` **13/13**, `o6b_m1`/`o6b_m3` PASS, `i11_binding` PASS 4 toolchain; `audit_unsafe` `sites=806 files=1227 failed=444 diagnostics=444 errors=0 crashed=0 A=783 B1=23 B2=0 C1=0 C2=0`; `o0_audit -Check` **CHECK OK** (blocks 2 309 / coverage 58,58 %, không cần rebaseline); `z2_audit` **202 dòng / 193 pass / 0 fail / 9 gap**; cập nhật `PLAN.md`, `CHANGELOG.md`, `README.md`, `spec/ownership.md`, `selfhost/I_NOTES.md`, `selfhost/bootstrap/README.md`; tag `0.7.5` + GitHub Release `0.7.5` kèm asset compiler Win64/Linux). .
- **Người tạo**: User + AI
- **Tiền đề**: 0.5 = `H0`–`H9` ([OLD_PLAN1.md](OLD_PLAN1.md)), 0.6 = `H10` ([OLD_PLAN2.md](OLD_PLAN2.md)), 0.7.0 = `O0`–`O6b` ([OLYMPIA_PLAN.md](OLYMPIA_PLAN.md)).
- **Mã bước**: `I` = ngôn ngữ/ABI/dọn dẹp (tiếp tục số cũ: `I4`–`I11`), `A` = gói sửa từ bàn giao Iris (0.7.1), `L` = đánh giá gói Loki (0.7.1), `B` = backend (C11 + giao thức VIB), `P` = hiệu năng/codegen tối ưu (0.7.2), `Z` = Linux x64 (0.7.3), `W` = hướng B LLVM nhúng (0.7.6–0.7.8: `W1`–`W3`), `V` = tài liệu + docs site (`V1`, làm trước 0.7.6, không bump version). Từ 0.7.3, gói **mới** lấy chữ cái **đi ngược bảng chữ** (`Z` → `Y` → `W` → `V`…, bỏ qua chữ đã dùng) vì các chữ phía trên đã dùng hết; hàng đợi `I7`–`I10`, `B0`–`B3` giữ nguyên mã cũ; `Y` dành cho `Y1` dự phòng (0.7.9). `H`, `O` là các dải đã đóng, không dùng lại.

> **Ghi chú quan trọng — quy tắc `-fix` (chốt 2026-12-31)**: khi làm **bất kỳ** kế hoạch/gói
> nào, nếu phát hiện lỗi (trong lúc code, chạy cổng, kiểm toán hay review) thì **sửa ngay và
> commit ngay lập tức**, message dùng **đúng mã mục đang làm + `-fix`** (ví dụ `W1-fix`,
> `W3-fix`, `Z2.9-fix`), tách thành commit riêng, kèm fixture pin + golden/changelog theo §1.0/§7.
> Không để lỗi đã biết tồn đọng sang gói sau; chỉ hoãn khi fix chạm semantics/ABI lớn hoặc đổi
> thiết kế và phải ghi rõ quyết định.

---

## 0. Bản đồ phiên bản

| Version | Phạm vi | Trạng thái |
|---|---|---|
| **0.5** | Self-host: port compiler sang Vyn, xoá `src/**` (`H0`–`H9`) | ✅ 2026-11-22 |
| **0.6** | Toàn bộ `H10` — bug-compat | ✅ 2026-11-28, đóng dấu `0.6.0` |
| **0.7.0** | **Olympia** — trả nợ `unsafe`/`unverified`, borrow counter, ABI Win64/Linux (`O0`–`O6b`) | ✅ 2026-12-23, tag `0.7.0` = `3cb3c78` |
| **0.7.1** | Đóng nốt ngôn ngữ + sửa 4 finding ABI/layout của Iris + pin 3 lỗ + chạy 56 fixture Loki | ✅ 2026-12-27, tag `0.7.1` |
| **0.7.2** | Hoàn thiện phần quan trọng: `P1` codegen tối ưu + `I11` ABI nguồn/binding C++ trực tiếp + `X1` benchmark & bảng so sánh (`docs/BENCHMARKS.md`, gate G10) | ✅ 2026-12-28, tag `0.7.2` — `P1` ✅ `3e6a52e`, `I11` ✅ `be244a5`, `X1` ✅ `54f4f06` (đo Win64; Linux `chưa đo`); seed Win64 `25A2E611…`, Linux `691501FC…` |
| **0.7.3** | **Linux x64** — `Z1`: đo bộ benchmark X1 trên Linux x64 (Itanium ABI) qua **GitHub Actions CI/CD** (`ubuntu-latest` + đo lại `windows-latest`), hạ tầng bench Linux + đóng G10 hai nền + cổng Linux | ✅ 2026-12-28, tag `0.7.3` — `Z1a` ✅ `7ddc5e9`, `Z1b` ✅ `009815d`/`76c2baf`, `Z1c` ✅ `531a1e2`, `Z1d` ✅; run `52285308117`; seed Win64 `E67CD99E…`, Linux `39D1268B…` |
| **0.7.4** | `I8` — provenance đầy đủ (side-table + summary callee) + lint opt-in `--warn-unverified-escape` | ✅ 2026-12-28, tag `0.7.4` — `I8` ✅ `dbf41cf`; seed Win64 `9110A9CC…`, Linux `442267DC…` |
| **0.7.5** | **An toàn bộ nhớ** — bản cuối 2026: `I9` (borrow graph) → `I10` (C2: bounds check trong `unsafe`) → `I7` (`unverified fn`) → `Z2` (kiểm toán âm/dương) + `I9-fix` + `Z2.1`–`Z2.9` (sửa lỗi kiểm toán độc lập vòng 2–5) | ✅ 2026-12-31, tag `0.7.5` — seed Win64 `0330376B…`, Linux `809F673F…`; golden Win64 1 211/14 327/0, Linux 1 227/14 509/0; `z2_audit` 202 dòng (193 pass / 0 fail / 9 gap) |
| **trước 0.7.6** | **V1 — Tài liệu + docs site** (không bump version compiler): viết lại trang OOP safety + sửa drift tài liệu; dựng docs site VitePress từ `docs/` với base `/docs/` tại `https://vynlang.github.io/docs/` (chỉ docs site, không landing page); kiểm link/build + CI | ✅ hoàn thành — xem §6; deploy live tại `https://vynlang.github.io/docs/` (Pages từ `vynlang/docs`) |
| **0.7.6** | **Hướng B — LLVM nhúng (`W1`)**: static LLVM cho bản Linux release (Win64 đã static), kiểm `ldd` không còn `libLLVM.so`; giữ flag dynamic cho distro packaging | ✅ 2027-01-01, tag `0.7.6` — `W1` ✅ + `W1-fix` ✅; seed Linux `CE44E141…` (static, 42 903 808 B), seed Win64 `0330376B…` (giữ nguyên); golden Win64 1 211/14 327/0, Linux 1 227/14 509/0 |
| **0.7.7** | **Hướng B — `W2`**: giảm phụ thuộc linker (`VYN_LINKER`, ưu tiên `lld-link`/`ld.lld` trực tiếp; vẫn cần CRT hệ thống; `import c/cpp` cần compiler header khi dùng lld trực tiếp) | ✅ 2027-01-01, tag `0.7.7` — `W2` ✅; `W2-fix` ✅; seed Win64 `C0136942…` (38 979 072 B), Linux `9379B0FD…` (42 920 192 B); golden Win64 1 211/14 327/0, Linux 1 227/14 509/0 |
| **0.7.8** | **Hướng B — `W3`**: emitter trực tiếp vào LLVM module trong bộ nhớ, bỏ text round-trip; giữ `--llvm`/`-o .ll` hoặc re-bless có kiểm soát | 📋 chờ mở |
| **0.7.9** … **0.7.n** | `Y1` dự phòng fix (chỉ mở nếu có), rồi `B0`–`B3` (backend C11 + VIB; `B0` kèm **metadata artifact v1** — section `.vymeta` của object + sidecar tuỳ chọn) ở 0.7.10–0.7.13; gói mới sau đó mã đi ngược bảng chữ (`V`…; `Y` = `Y1`, `W` = hướng B) | 📋 chờ mở |
| **0.8** | **Chỉ thư viện** — không cú pháp, không đổi ngữ nghĩa, không backend | 🔒 sau khi 0.7.x đóng |

Version trong code hiện là `0.7.7` (`selfhost/app/buildinfo.vyn:19`, default `-Version` ở
`selfhost/build.ps1:52` và `selfhost/build.sh:79`); bump khi phát hành bản kế tiếp
(`W3` = `0.7.8`, rồi `Y1` / `B0`–`B3`). `V1` (tài liệu + docs site) không bump version;
`W1` đã bump `0.7.6`, `W2` đã bump `0.7.7`.

Dòng 0.7.x gồm bốn nhánh việc, **mỗi bản chỉ mở đúng một gói**:

1. **Ngôn ngữ/an toàn** — `I4`–`I11` (tiếp nối `I0`–`I3b`).
2. **ABI/layout** — gói `A` của 0.7.1 (từ báo cáo Iris 2026-12-26); sau đó `I11` (ABI nguồn).
3. **Backend/LLVM** — hướng B đi trước (`W1`–`W3`): nhúng LLVM, giảm phụ thuộc linker, phát IR trực tiếp trong bộ nhớ; LLVM vẫn là backend mặc định. Sau đó `B0`–`B3`: `B0` gồm cả **metadata artifact v1** (section `.vymeta` trong object + sidecar tuỳ chọn — §6); C11 là backend built-in thứ hai; `codegen_cpp.vyn` là dự án độc lập, backend phụ **ngoài** chính thức, nói chuyện qua `VIB` + C ABI (process mode trước, dylib sau).
4. **Linux x64** — `Z1` (0.7.3): hoàn tất phép đo X1 trên Linux x64 (Itanium ABI) — cột Linux của §1.2/`docs/BENCHMARKS.md` — qua GitHub Actions CI/CD (kèm đo lại bảng Win64 trên CI) và cổng Linux trên cây phát hành.

---

## 1. Mục tiêu

### 1.0. Điều khoản nền: 0.7.x là pre-1.0 — breaking được phép, có kiểm soát

Điều khoản này đứng trên mọi nguyên tắc khác. **Được phép** đổi hành vi đã có, kể cả hành
vi đang được golden đóng băng, **nếu** đủ ba điều kiện:

1. **Có mục changelog** trong `CHANGELOG.md` bản tương ứng, ghi rõ *cũ → mới* và lý do.
2. **Diagnostic chỉ đúng chỗ cần sửa**: code cũ dùng hành vi bị bỏ phải báo lỗi tại đúng
   dòng/cột đó, kèm hướng sửa (`unverified { }`, gán lại biến, …), không báo lan.
3. **Self-host + `std/` migrate sạch trước bản phát hành**, golden được re-bless có
   `provenance=expected:I<x>` (hoặc lý do tương ứng trong `update_golden`).

Golden là **lưới an toàn**, không phải hiến pháp: nó bắt hỏng ngoài ý muốn, không cấm sửa
thiết kế sai. Ngược lại, re-bless không có changelog + diagnostic đúng chỗ là vi phạm.

### 1.1. Bốn thứ cần đóng cho 0.7.x

1. **Bề mặt ngôn ngữ** — mỗi cấu trúc còn bị từ chối phải có quyết định *implement* hoặc
   *drop + thay thế*, kèm fixture; không còn trạng thái lửng `yet`.
2. **An toàn + ABI khớp** — `unverified { }` chạy thật, `unsafe` = **A + C2** (C1 đã đóng
   trong 0.7.1), và năm cổng ABI/layout của Iris xanh trên cả Win64 lẫn Linux.
3. **Nền tảng mở** — hợp đồng VIB v0 + `AbiModel` dùng chung + backend C11 trước khi mở
   backend ngoài; tài liệu luôn khớp compiler (không trang nào mô tả thứ chưa làm).
4. **Kết thúc 0.7.x: link trực tiếp C++ (hoặc C) + bảng so sánh chi phí/thời gian chạy** —
   sau khi đóng các gói `A` và `I`, Vyn phải **link trực tiếp** với C++ (hoặc C tuỳ chọn,
   qua C ABI/C backend) mà không cần wrapper/viết lại thủ công, và có bảng đo thực tế so
   sánh **Vyn–C++**, **Rust–C++**, **Zig–C++** về chi phí build/link và thời gian chạy
   (chi tiết §1.2, mục `X1` §6, gate G10).

### 1.2. Mục tiêu kết thúc: link trực tiếp C++ (hoặc C) và bảng so sánh

Điều kiện kết thúc dòng `I` và `A` là **không chỉ** compiler sạch cổng, mà sản phẩm dùng
được với C++ thật:

1. **Link trực tiếp với C++** (mặc định): object/archive do Vyn sinh ra link và gọi
   **hai chiều** với C++ (Vyn → C++, C++ → Vyn) trên **Win64 (MSVC ABI)** và **Linux x64
   (Itanium ABI)** qua clang++/g++/MSVC, không cần thunk/mirror viết tay cho struct
   by-value, vtable/RTTI, hàm mangled (dựa trên kết quả O6a/O6b, gói `A`, `I11`).
2. **C tuỳ chọn**: cùng khả năng qua **C ABI** (và backend C11 `B1` nếu bật), dùng khi
   đối tác chỉ có C hoặc muốn biên dịch bằng compiler C.
3. **Bảng so sánh chi phí và thời gian chạy**: đo trên **cùng máy, cùng bộ
   benchmark, cùng cờ tối ưu** (`-O2`/MSVC tương đương), ghi phiên bản compiler/linker,
   commit và lệnh; tối thiểu 5 lần chạy/lấy median. Ba cột đối tượng:
   **Vyn–C++** (link trực tiếp), **Rust–C++** (`extern "C"`/FFI), **Zig–C++** (`@cImport`/`extern`).
   Đo: thời gian build+link (một lần sạch), thời gian chạy (wall/CPU trên bộ benchmark),
   kích thước binary, và số bước/glue code phải viết tay.
4. **Bảng hiện năng** (ghi trong `PLAN.md` §1.2 / `docs/BENCHMARKS.md` khi có số): **chỉ ghi số
   đo thật**, ô chưa đo ghi `chưa đo` — không suy đoán, không điền số mẫu.

| Cặp | Cơ chế link | Chi phí build/link | Thời gian chạy | Kích thước / glue tay | Trạng thái |
|---|---|---|---|---|---|
| **Vyn – C++** | trực tiếp (object/archive + C++ ABI, hai chiều) | Linux x64: `extern "C"` clean 245,8 ms / incr 79,4 ms; C++ ABI vtable clean 265,2 ms / incr 83,2 ms. Win64-CI: `extern "C"` clean 742,4 ms / incr 141,9 ms; C++ ABI vtable clean 717,3 ms / incr 129,4 ms (median 5) | Linux x64 (`n`=100M, median 7 vòng): `native_host` 127,6 ms (0,996× C++ `native_cpp`); `host_to_cpp` 155,4 ms (Rust FFI 155,4, Zig 155,4); C++ ABI `cpp_to_host` 155,4 ms (1,000× C++ vtable). Win64-CI: `native_host` 144,5 ms (0,996×); `host_to_cpp` 176,2 ms (Rust FFI 176,2, Zig 177,2); C++ ABI `cpp_to_host` 176,4 ms (1,000× C++ vtable) | Linux exe 24 360 / 24 960 B; Win64 exe 215 040 / 215 552 B; glue tay 4 dòng (`extern "C"`) hoặc interface 3 dòng + 2 shim (vtable), không thunk mangled | ✅ đo Linux x64 + Win64-CI (`docs/BENCHMARKS.md`) |
| **Rust – C++** | FFI `extern "C"` / `cxx` 1.0.206 | Linux x64: FFI clean 287,6 ms / incr 127,4 ms; `cxx` clean 9 748,0 ms / incr 541,6 ms. Win64-CI: FFI clean 852,2 ms / incr 211,5 ms; `cxx` clean 17 190,3 ms / incr 1 176,3 ms | Linux x64: FFI `native_host` 132,0 ms, `host_to_cpp` 155,4 ms; `cxx` `host_to_cpp` 279,7 ms. Win64-CI: FFI `native_host` 145,2 ms, `host_to_cpp` 176,2 ms; `cxx` `host_to_cpp` 211,6 ms | Linux exe 16 592 / 453 712 B; Win64 exe 144 896 / 144 896 B; glue 3 `#[no_mangle] extern "C"` + 1 khối extern (FFI) hoặc bridge 13 dòng + `build.rs` 14 dòng (`cxx`) | ✅ đo Linux x64 + Win64-CI (`docs/BENCHMARKS.md`) |
| **Zig – C++** | `@cImport` / `extern` + link C++ | Linux x64: clean 285,6 ms / incr 118,7 ms. Win64-CI: clean 821,5 ms / incr 235,5 ms | Linux x64: `native_host` 155,4 ms; `host_to_cpp` 155,4 ms. Win64-CI: `native_host` 176,1 ms; `host_to_cpp` 177,2 ms | Linux exe 21 024 B; Win64 exe 144 896 B; glue `@cImport` 3 dòng + 3 `callconv(.C)` export + header 14 dòng | ✅ đo Linux x64 + Win64-CI (`docs/BENCHMARKS.md`) |

Nguồn số: [`docs/BENCHMARKS.md`](docs/BENCHMARKS.md) — đo trên **GitHub Actions CI/CD**, run `52285308117` (2026-12-28, commit `76c2baf`, driver `vyn 0.7.2 (76c2baf0b0e0)`, trước bump 0.7.3): job `bench-linux` (runner `ubuntu26`, clang 21.1.8 gói Ubuntu, g++ 15.2.0, ld 2.46, rustc/cargo 1.100.1, Zig 0.13.0, stage 1 `C1382F1E…`, `rt.o` `1674BA5B…`) và job `bench-win64` (runner `win25-vs2026`, clang 21.1.6, rustc/cargo 1.100.1, Zig 0.13.0, stage 1 `9B5BD6E6…`, `rt.obj` `39E1BF8D…`); checksum khớp `12750000000`/`12326261514825405568` cả hai nền; lệnh tái lập trong doc. Baseline C++ thuần vtable chỉ là tham chiếu nội bộ, không phải một cặp ở bảng trên. Runner CI là VM chia sẻ 2–4 vCPU nên **chỉ so trong cùng bảng CI**; số Win64 local 0.7.2 (i3-1215U, `be244a5`) giữ ở mục "Previous milestones" để đối chiếu, không trộn vào bảng trên.

- **Gate**: fixture link hai chiều C++ + C trên 2 nền (Win64/Linux) xanh; bảng có đủ 3 cặp
  với lệnh tái lập và số đo thật; không có giá trị nào không ghi nguồn đo.
- **Không làm**: không hứa ABI-string/STL bitcast (`S11` để sau); không so sánh với
  C++ thuần; không dùng số benchmark ngoài máy đo.

### 1.3. Ngoài 0.7.x (vẫn thuộc 0.8+)

- `S11` (`string` 32 B `{ptr,len,cap,Arena}` ≠ STL — không bitcast), export
  `rt.__vyn_file`, interop `hash_map`/`hash_set`: **để sau**, chờ quyết định của dự án.
- Lambda/closure + function pointer: chờ thiết kế (xem [spec/deferred.md](spec/deferred.md)),
  không bị loại.
- Overload method theo `const` và chuyển accessor `T*` của compiler sang `T&`/`const T&`:
  thuộc một đợt parser/refactor riêng, không chặn 0.7.1.

---

## 2. Nguyên tắc

| # | Nguyên tắc | Nội dung |
|---|---|---|
| P1 | **Đo trước khi sửa** | Số liệu ghi vào `selfhost/I_NOTES.md`/`O_NOTES.md` (hoặc báo cáo bàn giao kèm commit/checksum), không tạo báo cáo rời |
| P2 | **File + dòng + reachability** | Mọi khẳng định kèm chỗ đọc được **và** đường chạy thật; ghi rõ *dòng guard* hay *dòng khai báo hàm* |
| P3 | **Một mục một commit** | Code + fixture + golden + changelog cùng commit; message `I<x>: <mô tả>` (hoặc `A<x>:`, `B<x>:`) |
| P4 | **Không đổi layout record** | Stride pool viết cứng; thêm field phải sửa **mọi** literal trong cùng commit + chạy `selfedgeprobe` |
| P5 | **Golden có provenance** | Record mới ghi `provenance=expected:<mục>`; re-bless theo §1.0 |
| P6 | **Cột không-làm** | Mỗi mục bắt buộc có dòng *Không làm* |
| P7 | **Tài liệu đi cùng** | Trang chỉ đổi sang *shipped* khi fixture xanh; trang không mô tả thứ chưa có |
| P8 | **Baseline bất động** | So sánh với số chốt ở §3, không so với trí nhớ |
| P9 | **Breaking có kiểm soát** | Ba điều kiện §1.0 cho **mỗi** thay đổi hành vi; không gộp nhiều breaking vào một commit |
| P10 | **Lỗi phát hiện là sửa ngay** | Khi làm **bất kỳ** kế hoạch/gói nào, phát hiện lỗi thì sửa ngay và commit ngay lập tức với **cùng mã mục đang làm + `-fix`** (ví dụ `W1-fix`, `W3-fix`, `Z2.9-fix`); commit riêng, kèm fixture pin + golden/changelog theo §1.0/§7; không để nợ sang gói sau (chi tiết §6) |

---

## 3. Hiện trạng (chốt 2026-12-27)

Nhánh `0.7.1` gồm `I3b` (`493eac2` code C1, `4f45937` fixture+golden, `14f7020` docs), `A1` (layout theo phụ thuộc), `A2` (ABI struct by-value SysV Linux), `A3` (D2 lớp dẫn xuất gọi dtor base trên Linux), `A4` (reader `.vym` tiêu thụ marker `#p`/`#r`; `slice<int32>` Win64/Linux sạch) `A4b` (đổi `slice<T>` → `span<T>`: `std/span.vyn`, module `span`; `span<int32>` Win64/Linux sạch) `I4` (pin nested mutable, `check_store`, C2; không đổi compiler) `I5` (bản đồ std ↔ tài liệu, hai trang ownership link hai chiều), `L1` (chạy 56 fixture Loki trên 0.7.1: 56/56 có kết quả, 0 crash; đo lại 2 238 ms; báo cáo [`selfhost/L1_LOKI_RESULTS.md`](selfhost/L1_LOKI_RESULTS.md)) và `I6` (bump `0.7.1`, chạy đủ cổng §7, tag `0.7.1`).
`0.7.0` giữ nguyên tag `3cb3c78`, chỉ đọc.

| Số liệu | Giá trị | Lệnh/nguồn |
|---|---|---|
| Golden win64 | **1 198 fixture / 14 182 check / 0 lỗi** | `check_golden.ps1` |
| Golden linux | **1 214 fixture / 14 366 check / 0 lỗi** | `check_golden.sh` (WSL) |
| Coverage | **57.82 %** (`logical=49150`, `unsafe_lines=20732`, `unverified_lines=1063`; std 45.16 %, selfhost 58.26 %) | `o0_audit.ps1 -Check` (gate ≥ 56.57 %) |
| Corpus âm | 12 file: 6 accepted / 6 rejected / 0 wrong | `o0_audit.ps1` |
| Audit unsafe (corpus) | 0.7.5 Z2.5: `sites=497` / 1 224 input: A=473, B1=24, B2=0, C1=0, C2=0, `failed=435 diagnostics=435 errors=0 crashed=0` (probe `&x` không tạo borrow node → B1 44→24; 0.7.5 Z2.3: `sites=457` / 1 223 input: A=428, B1=43, B2=0, C1=0, C2=0 (0.7.5 Z2.2: `sites=457` / 1 222 input: A=428, B1=43, B2=0, C1=0, C2=0 (0.7.5 Z2.1: `sites=450` / 1 221 input; 0.7.5 I9+I10+I7: `sites=449` / 1 218 input: A=426, B1=37, B2=0, C1=0, C2=0 (0.7.5 I9+I10: `sites=443` / 1 215 input; 0.7.4: `sites=448` / 1 214 input, C2=5))) | `audit_unsafe.ps1` |
| Audit MIR sau HIR lỗi | 35 C1 hit / 32 fixture / 1 214 input (toàn unit HIR từ chối) | `audit_unsafe.ps1 -MirAfterHir -AllowEmpty` |
| O6a ABI / interop | **87/87** · **13/13** | `o6a_abi.ps1`, `o6a_interop.ps1` |
| O6b Linux | M1 PASS (40/11), M3 PASS (62/29/61/3/17+20) | `o6b_m1.ps1`, `o6b_m3.ps1` |
| Tái lập | **REPRO PASS** — 91 artifact, stage1 SHA `945516B9…`, 27 497 984 B | `check_repro.ps1` |
| Runtime Win64 | `bin/rt.obj` `DAFD7D23…` (11 743 B, không đổi) | manifest golden |

### 3.1. Đã xong trong 0.7.1

- **I3b / issue 0002 (phương án A)**: MIR move guard `C1` chạy cả trong `unsafe` —
  `mir_builder.vyn` bỏ bypass `unsafe_depth_ == 0 || audit_ != 0` ở `ex_ident` và `ex_call`;
  fixture `mir/lifetime/o3_move_c1_rejected.vyn` pin cả `unverified` lẫn `unsafe`; golden
  win64/linux cập nhật. Từ đây `unsafe` = **A + C2** đúng nghĩa. (`CHANGELOG.md` mục 0.7.1.)
- **A1 / S-F1**: layout/sizeof theo phụ thuộc (`hir_builder.vyn`: `slay_`,
  `ensure_layout`/`ensure_layout_deps`); `std8_layout.py --expect fixed` 123/123; fixture
  `279_a1_import_order_layout.vyn`; seed Win64/Linux refresh; golden `expected:A1` xanh
  1 196/14 157 (win64), 1 212/14 341 (linux). (`CHANGELOG.md` mục 0.7.1.)
- **A2 / L-F1 + L-F2**: ABI SysV x86-64 cho struct by-value trên Linux
  (`emitter.vyn`: `byval`/`sret`/`coerce` chunk INTEGER/SSE, struct rỗng, call-site,
  thunk ảo, extern); `abi_fixtures_linux.py` **30/30**, `abi_crosslink_linux.py`
  **30/30**; giữ `o6a_abi` 87/87, `o6a_interop` 13/13, `o6b_m1`/`o6b_m3` PASS; golden
  win64 giữ nguyên, golden linux re-bless `expected:A2`; seed Linux refresh
  (`abbb3971…`), F2 PASS. (`CHANGELOG.md` mục 0.7.1.)
- **A3 / L-F4**: D2 của lớp dẫn xuất trên Linux gọi D2 của các base trực tiếp
  (`emitter.vyn`: `cur_dtor_si_`/`cur_dtor_this_`, `find_struct_dtor`,
  `emit_dtor_base_calls`, hook tại mọi `ret void` của thân dtor); `abi_l2_linux.py`
  **21/21** (giữ 19 kiểm còn lại); giữ `abi_fixtures_linux` 30/30,
  `abi_crosslink_linux` 30/30, `o6a_abi` 87/87, `o6a_interop` 13/13,
  `o6b_m1`/`o6b_m3` PASS; golden win64 giữ nguyên, golden linux re-bless 6 fixture
  `235`–`240` `expected:A3`; seed giữ nguyên, F2 PASS. (`CHANGELOG.md` mục 0.7.1.)
- **A4 / S-F2**: reader `.vym` tiêu thụ đúng marker `#p`/`#r` hậu tố method
  (`module_io.vyn`: `ModLine::take_method_access`); `slice<int32>` Win64 `--llvm`
  exit 0 + đủ `define`, Linux 0 `declare` trùng + clang biên dịch, asm trực tiếp;
  golden giữ nguyên; seed giữ nguyên, F2 PASS. Iris `std8_layout.py` chưa có
  `fixed` cho `sf2:*` (chờ phía Iris). (`CHANGELOG.md` mục 0.7.1.)
- **A4b / đổi tên `slice<T>` → `span<T>`**: `std/slice.vyn` → `std/span.vyn`, module
  `slice` → `span`, `struct slice` → `struct span` / `span<T>` (giữ method `subslice`,
  không alias `slice`); fixture `e_72`/`e_73`, docs, changelog *cũ → mới* + migrate;
  `span<int32>` Win64 `--llvm` exit 0 + 10 `define`, Linux 0 `declare` trùng + clang
  OK + asm trực tiếp; golden win64 giữ nguyên, golden linux re-bless `e_72`/`e_73`
  `expected:A4b`; seed/compiler giữ nguyên. Iris `std8_layout.py` dừng ở bước build module
  (`MODULES` còn `slice`) → cần cập nhật `span` + probe `span<int32>` + mode `fixed`
  cho `sf2:*`. (`CHANGELOG.md` mục 0.7.1.)
- **I4 / pin ba lỗ hổng**: không đổi compiler. `spec/ownership.md` §7.5.1 ghi giới hạn nested
  mutable khác binding (counter `mutable_depth` từ O2, chỉ > 1 qua reborrow O5; `I9` sửa),
  fixture `mir/lifetime/i4_nested_mutable_pin.vyn`; §7.1 giữ `check_store` + guard
  `unsafe_depth_` có chủ đích vì `mir/interpreter.vyn:348-350` (`lenptr.p = &dec_len;`),
  *dead by construction*; §7.5.2 C2 + fixture `codegen/i4_c2_bounds_pin.vyn` (`safe_read` có
  `icmp`+`__vyn_panic`, `unsafe_write` không). Golden win64 **1 198 fixture / 14 182 check /
  0 lỗi**, linux **1 214 fixture / 14 366 check / 0 lỗi** (thêm 2 fixture `expected:I4`);
  `audit_unsafe.ps1` corpus `sites=448` (A=426, B1=31, B2=0, C1=0, C2=5 — C2 +1 do
  fixture mới), `-MirAfterHir -AllowEmpty` `sites=35 C1=35`; coverage **57.82 %** giữ nguyên;
  seed/compiler/`rt.*` giữ nguyên. (`CHANGELOG.md` mục 0.7.1, `I_NOTES.md` I4.)
- **I5 / tài liệu std ↔ module**: thêm `std/README.md` (bảng 14 module: 12 module có trang
  gồm 2 trang mới `docs/Standard_Modules/Alloc.md`, `Arena.md`; `rt`/`start` nội bộ runtime
  ghi rõ tại đây, không thêm trang); `Unsafe_and_Casts.md` ↔ `Unsafe_vs_Unverified.md` link
  hai chiều; `Unsafe_vs_Unverified.md` §4 đánh dấu **sau 0.7.1 (`I8`/0.7.4)**, §9 tách hàng
  0.7.0 / 0.7.1 shipped kèm số gate / 0.7.2 / later / 0.8, §10 thêm `check_store` I4 + link;
  `Expected.md` ghi rõ provenance note cho `unverified` không có trong 0.7.1; `spec/ownership.md`
  `std/slice` → `std/span` (tên cũ trước A4b). Không đổi module/API std; seed/compiler/`rt.*`
  giữ nguyên. (`CHANGELOG.md` mục 0.7.1, `I_NOTES.md` I5.)
- **L1 / 56 fixture Loki trên 0.7.1**: xác minh freeze **58/58 OK** (56 fixture + manifest +
  README); chạy bản sao trong temp bằng driver stage1 Win64 (`--mir`, nếu accept thì thêm
  `--llvm` + `-c -o .obj`). **56/56 có kết quả, 0 crash**; **6 accepted** (`D-M1-2_ok`,
  `D-M3-5_ok`, `D-M5-3_ok`, `D-M2-1_bad`, `D-M3-5_bad`, `D-M5-3_bad`), **50 rejected**.
  Trong 6 accepted: 2 false-accept checker (`D-M2-1_bad` L0101, `D-M3-5_bad` L0140) và 1
  runtime-stage (`D-M5-3_bad` L0190) chưa quan sát được trap (không có `main`, 0.7.1 chưa có
  `L0183`/`L0190`/`UnsupportedFeature`/mã `Lxxxx` của Loki); 4/4 file accepted thử `--run`
  báo `function 'main' not found`. Không sửa gói Loki; seed/compiler/golden/`rt.*` giữ nguyên.
  Thời gian đo lại: **2 238 ms** cho 56 fixture (trung bình 40.0 ms/fixture, max 140 ms; gồm
  `--mir` + `--llvm`/`-c` cho 6 accepted, không gồm `--run`). Báo cáo chi tiết:
  [`selfhost/L1_LOKI_RESULTS.md`](selfhost/L1_LOKI_RESULTS.md). (`CHANGELOG.md` mục 0.7.1, `I_NOTES.md` L1.)

### 3.2. Bàn giao đã đóng băng

- **Iris** — `vynlang/Iris` `main` `9fc820e`, báo cáo `docs/REPORT-VYN-2026-12-26.md`
  (sha256 `cbba1acb506490a83442242159fe5a77149f4b9a0f9d46f46dda222bcd87b4ab`).
  - `std8_layout.py --expect bug`: 123/123; `--expect fixed`: **117/123** (đỏ 6 dòng `sf1:*`).
  - `abi_fixtures.py` (Win64): 0/30 — A1/A2 ngoài phạm vi 0.7.1, giữ làm cổng chặn hồi quy.
  - `abi_fixtures_linux.py`: 0/30 (symbol Itanium 30/30); `abi_crosslink_linux.py`: 28/30
    (chỉ `U24`); `abi_l2_linux.py`: 20/21 (chỉ `dtor_base`).
  - Chốt: sửa trong 0.7.1 **S-F1 → L-F1/L-F2 → L-F4 → S-F2**; L-F3 đóng (giữ mangle
    `int64→l`, `uint64→m`); S11, `rt.__vyn_file`, interop `hash_map`/`hash_set` để sau.
- **Loki** — `vynlang/Loki` `main` `8bb2783` / nội dung `c2577d6`; `FINAL-REPORT.md`;
  gói 56 fixture `fixtures/proposed-upstream/` đã đóng băng:
  manifest `f273a148…`, aggregate `47719a94…`, `FREEZE.sha256` 58/58 khớp.
  Issue 0001/0002 RESOLVED, 0003 ACKNOWLEDGED/FROZEN — không còn issue mở.
  56 fixture đã chạy trên 0.7.1 ở mục `L1` — xem [`selfhost/L1_LOKI_RESULTS.md`](selfhost/L1_LOKI_RESULTS.md).

### 3.3. Mốc 0.7.0 đã ship (tham chiếu)

Olympia: `unverified { }` + tách `unsafe`/`unverified` (`I3`/`O3`), `--audit-unsafe`
(`I2`), `expected` must-use + `discard` (`I8` một phần), accessor `T&`/`const T&` +
NLL-lite/reborrow (`O5`), arena, ABI Win64/Linux (`O6a`/`O6b`), các sửa `I1d`.
Xem [OLYMPIA_PLAN.md](OLYMPIA_PLAN.md) và `CHANGELOG.md` mục 0.7.0.

---

## 4. Bảng bước 0.7.x

| Bản | Mã | Gói | Sản phẩm / nghiệm thu | Breaking? |
|---|---|---|---|---|
| **0.7.1** | `I3b` ✅ | C1 trong `unsafe` (issue 0002) | `493eac2`, `4f45937`, `14f7020` | có (đã ghi changelog) |
| **0.7.1** | `A1` ✅ | S-F1: `sizeof` phụ thuộc thứ tự `import`, field `Arena` = 0 B | `hir_builder.vyn` layout theo phụ thuộc (`slay_`/`ensure_layout`); `std8_layout.py --expect fixed` **123/123**; `--expect bug` đỏ đúng 6 dòng `sf1:*` trên bản sửa; fixture `279_a1_import_order_layout.vyn`; seed refresh; golden win64/linux `expected:A1` | có (đã ghi changelog) |
| **0.7.1** | `A2` ✅ | L-F1 + L-F2: IR struct by-value thiếu `byval`/`sret`/`coerce`/`inalloca`; `U24` hỏng khi link | `emitter.vyn` phân loại SysV x86-64 (Linux); `abi_fixtures_linux.py` **30/30**; `abi_crosslink_linux.py` **30/30** (giữ 13/15 hình dạng); golden linux `expected:A2`; seed Linux refresh | có (ABI Linux; đã ghi changelog) |
| **0.7.1** | `A3` ✅ | L-F4: D2 của lớp dẫn xuất không gọi dtor base | `emitter.vyn` chèn lời gọi D2 base trước `ret void` của thân dtor (Linux); `abi_l2_linux.py` **21/21** (giữ 19 kiểm còn lại); golden linux `expected:A3` (6 fixture `235`–`240`); golden win64 giữ nguyên; seed giữ nguyên | sửa lỗi ABI Linux (đã ghi changelog) |
| **0.7.1** | `A4` ✅ | S-F2: `slice<T>` (nay `span<T>`) mangling Win64 (`emitter.vyn:4464`), Linux `declare` trùng | reader `.vym` tiêu thụ marker `#p`/`#r` (`module_io.vyn`: `take_method_access`, bỏ `strip_method_access`); Win `--llvm` exit 0 + 10 `define`; Linux 0 `declare` trùng + clang OK; `slice<int32>` (nay `span<int32>`) asm trực tiếp; golden giữ nguyên; seed giữ nguyên | sửa lỗi đọc `.vym` (đã ghi changelog) |
| **0.7.1** | `A4b` ✅ | Đổi tên `slice<T>` → `span<T>` (sau A4): `std/slice.vyn` → `std/span.vyn`, module `span`, người dùng C++ hiểu ngay là `std::span<T>` | `std/span.vyn` module `span` (giữ `subslice`, không alias `slice`); fixture `e_72`/`e_73` + docs `Span.md`/`Vector.md`/`test_d3_span.vyn`; golden linux re-bless 2 fixture `expected:A4b` (16 record), golden win64 giữ nguyên; probe `span<int32>` Win exit 0 + 10 `define`, Linux 0 `declare` trùng + clang OK + asm trực tiếp; `update_golden` nhận `A<n>[a-z]`; seed/compiler giữ nguyên; Iris cần cập nhật `std8_layout.py` (`slice`→`span`, probe `span<int32>`, mode `fixed`) | có (đã ghi changelog *cũ → mới* + migrate) |
| **0.7.1** | `I4` ✅ | Pin 3 lỗ: nested mutable khác binding vẫn reject, `check_store` giữ có chủ đích, C2 nợ có tên | 2 fixture `i4_nested_mutable_pin.vyn`/`i4_c2_bounds_pin.vyn` + spec §7.1/§7.5; golden `expected:I4`; không đổi compiler | không |
| **0.7.1** | `I5` ✅ | Std ↔ tài liệu khớp | `std/README.md` bảng 14 module ↔ 11 trang (thêm `Alloc.md`, `Arena.md` cho `alloc`/`arena`); `rt`/`start` nội bộ ghi trong `std/README.md`; hai trang ownership link hai chiều; `Unsafe_vs_Unverified.md` §4/§9/§10 + `Expected.md` ghi 0.7.1 không có provenance note (`I8`/0.7.4); `spec/ownership.md` `std/slice` → `std/span` | không |
| **0.7.1** | `L1` ✅ | Chạy 56 fixture Loki trên 0.7.1 | [`selfhost/L1_LOKI_RESULTS.md`](selfhost/L1_LOKI_RESULTS.md): 56/56 có kết quả, 0 crash; 6 accepted (3 ok + 3 reject: 2 false-accept checker, 1 runtime-stage chưa có trap), 50 rejected (chẩn đoán 0.7.1 khác mã Loki); thời gian đo lại 2 238 ms (trung bình 40.0 ms); freeze 58/58 OK; không sửa gói Loki/golden/seed | không |
| **0.7.1** | `I6` ✅ | Phát hành 0.7.1 | bump `0.7.1` (`buildinfo.vyn:19`, `build.ps1:52`, `build.sh:71`, docs); changelog đủ breaking; README/docs cập nhật; chạy đủ cổng §7; tag `0.7.1` | không |
| **0.7.2** | **P1** ✅ | Codegen tối ưu: SSA/mem2reg + loop opts | LLVM `default<O2>` qua `LLVMRunPasses` + C default argument promotions (vararg); `native_host` ngang `native_cpp` (1,006×; 0.7.1 1,829×), `host_to_cpp` 0,518×, `cpp_to_host` C++ ABI 0,976× C++ vtable; golden 1 198/14 182/0 (win64) + 1 214/14 366/0 (linux); self-link + repro xanh; số đo chi tiết ở `selfhost/I_NOTES.md`, X1 đưa vào `docs/BENCHMARKS.md`; re-bless `expected:P1` cho object/dump và các fixture UB/vararg (xem CHANGELOG) | không (chất lượng mã; có sửa hành vi UB/vararg đã ghi changelog) |
| **0.7.2** | **I11** ✅ | ABI nguồn + binding C++ trực tiếp | mangling MSVC đúng chuẩn (`A`/`QEBA`/`QEAA`/`??0`/`??1`/`PEAU`), free function không module-qualify; `extern "C++"` cho khai báo C++ tường minh (thay `import cpp`, xem sai khác §6); Win64 aggregate ABI + Linux `C1`/`D1`/`D0`; `.vym` giữ `#v/#o/#u`; fixture `selfhost/abi/i11_binding_*` + `selfhost/i11_binding.ps1` PASS 4 toolchain (Win64 clang++/MSVC, Linux clang++/g++), struct by-value, free/member/ctor/dtor, vtable/RTTI, không thunk tay; `o6a_abi` 87/87, `o6a_interop` 13/13; golden win64 **1 198/14 184/0**, linux **1 214/14 366/0** | có (ABI; đã ghi changelog + migrate) |
| **0.7.2** | **X1** ✅ | Benchmark + bảng so sánh 0.7.x | `bench/` (6 arm: vyn, vcpp, cpp_vtable, rust_ffi, rust_cxx, zig) + `bench/run_bench.py`; `docs/BENCHMARKS.md` có 3 cặp Vyn–C++ / Rust–C++ / Zig–C++ + nhánh Vyn C++ vtable + baseline C++ vtable nội bộ, median/min/max 7 vòng xen kẽ `n`=100M, chi phí build/link 5 lần, checksum khớp cả 6 arm, phiên bản compiler/linker, OS/CPU, commit, lệnh tái lập; bảng §1.2 đã điền số Win64, Linux `chưa đo`; gate G10 | không (bổ sung harness + tài liệu) |
| **0.7.3** | **Z1** ✅ | Linux x64: hạ tầng bench Linux + workflow GitHub Actions đo X1 trên Linux x64 (Itanium ABI) **và đo lại Win64** + đóng G10 hai nền + cổng Linux | `Z1a` ✅ `7ddc5e9`, `Z1b` ✅ `009815d`/`76c2baf`, `Z1c` ✅ `531a1e2`, `Z1d` ✅: `bench/run_bench.py` có nhánh Linux; workflow `bench.yml` run `52285308117` thành công cả 2 job (`ubuntu-latest` clang 21.1.8 gói Ubuntu + `windows-latest` LLVM 21.1.6; Rust/cargo 1.100.1 + `cxx` 1.0.206, Zig 0.13.0, stage 1 từ `build.sh`/`build.ps1`) chạy 6 arm, 7 vòng xen kẽ, `n`=100M, checksum khớp `12750000000`/`12326261514825405568`, JSON upload artifact; `docs/BENCHMARKS.md` có bảng Linux x64 + Win64-CI + lệnh tái lập; bảng §1.2 điền số Linux + Win64 CI (số local 0.7.2 giữ ở mục cũ); cổng 0.7.3: golden win64 **1 198/14 184/0** (self-link `E67CD99E…`), linux **1 214/14 366/0** (self-link `39D1268B…`), `check_repro` REPRO PASS, `o6a_abi` 87/87, `o6a_interop` 13/13, `o6b_m1`/`o6b_m3` PASS, `i11_binding` 4 toolchain PASS, `o0_audit -Check` OK (57,86 %), `audit_unsafe` 448/435; bump `0.7.3` + seed Win64/Linux | không (harness + CI + tài liệu; không đổi ngôn ngữ/ABI/golden/`rt.*`) |
| **0.7.4** | **I8** ✅ | Provenance đầy đủ + `--warn-unverified-escape` | `dbf41cf` ✅: side-table `pv_*` (§7.6 spec ownership) + summary callee fixed point + note dataflow đủ/nested; side-table chẩn đoán MIR cho subject B1; `--audit-provenance` chỉ thêm note; `--warn-unverified-escape` opt-in (default off) chỉ đổi hiển thị — không đổi exit code/HIR/borrow checking; fixture `selfhost/i8/` (7) + gate `i8_provenance.ps1` PASS, `o4_provenance` PASS; `o0_audit` rebaseline blocks 2 150, coverage 58,00 %; cổng 0.7.4: golden win64 **1 198/14 184/0** (self-link `9110A9CC…`), linux **1 214/14 366/0** (self-link `442267DC…`), `check_repro` REPRO PASS, `o6a_abi` 87/87, `o6a_interop` 13/13, `o6b_m1`/`o6b_m3` PASS, `i11_binding` 4 toolchain PASS, `audit_unsafe` 448/435; bump `0.7.4` + seed Win64/Linux | không (không đổi ngôn ngữ/parser/HIR/ABI/golden/`rt.*`; chỉ thêm note/warning opt-in) |
| 0.7.5 | **I9** → **I10** → **I7** → **Z2** | **An toàn bộ nhớ** — bản cuối 2026: borrow graph; C2; `unverified fn`; kiểm toán âm/dương | `I9` ✅ `99ea727`: `mutable_depth` → borrow graph thật, fixture `i4_nested_mutable_pin.vyn` đổi kỳ vọng (breaking, chặt hơn), golden win64 1 199/14 195/0, linux 1 215/14 377/0; `I10` ✅ `54c804f`: `unsafe` thôi tắt bounds check array tĩnh (`emitter.vyn`), fixture `i4_c2_bounds_pin.vyn`/`26_array_unsafe.vyn`/`mir/cfg/05_assign_array_element.vyn` đổi kỳ vọng (breaking), golden win64 1 199/14 195/0, linux 1 215/14 377/0, audit `sites=443 C2=0`; `I7` ✅: `unverified fn` effect ở chữ ký (parser desugar `block { unverified { body } }`), fixture `i7_unverified_fn.vyn`/`i7_unverified_fn_no_a.vyn`/`parser/err/i7_unverified_fn_local.vyn`, golden win64 1 202/14 228/0, linux 1 218/14 410/0, audit `sites=449 B1=37 C2=0`; `Z2` ✅: kiểm toán âm/dương (`selfhost/z2/` 59 fixture + `z2_audit.ps1` + manifest 6 cột TAB), 105 dòng = 96 pass / 0 fail / 9 gap (ghi `Y1` §6), tìm ra 4 lỗ lifetime/borrow → `I9-fix` (fixture pin `i9fix_member_ref_bind.vyn`/`i9fix_lifetime_gaps.vyn`, golden win64 1 204/14 250/0, linux 1 220/14 432/0, audit `sites=449 files=1220 B1=37 C2=0`); `Z2.1` ✅: sửa 5 nhóm lỗi lifetime từ kiểm toán độc lập `Z2` (`sc_ext_`, `place_is_external`/`place_is_temp`/`synth_ret_danger`, ternary/chain), fixture pin `z21_lifetime_gaps.vyn`, golden win64 1 205/14 261/0, linux 1 221/14 443/0, audit `sites=450 files=1221 B1=37 C2=0`; `Z2.2` ✅: sửa lỗi borrow/alias từ kiểm toán độc lập `Z2` (call-site alias, cast/deref không rửa alias, `move(r)` tiêu thụ handle tham chiếu, user-defined `move` shadow builtin, destructor skip), fixture pin `z22_borrow_gaps.vyn` + `30_builtin_beats_user_function.vyn` đổi luật, golden win64 1 206 / 14 272 / 0, linux 1 222 / 14 454 / 0, audit `sites=457 files=1222 A=428 B1=43 C2=0`; `Z2.3` ✅: sửa const/rvalue ref từ kiểm toán độc lập `Z2` (`check_const_bind_l`/`check_rvalue_ref_l`/`expr_is_rvalue_arg_l`, overload MIR `rank_hfn_call_l`), fixture pin `z23_const_rvalue_ref.vyn`, manifest `g03` gap → err, golden win64 1 207 / 14 283 / 0, linux 1 223 / 14 465 / 0, audit `sites=457 files=1223 failed=440 A=428 B1=43 C2=0`; `Z2.4` ✅: siết runner `z2_audit.ps1` + manifest + tài liệu (trùng `id`/`(file, mode)`, kiểm `file` chẩn đoán, warning/dòng lỗi lạ, separator `;;`, object mode `c`, 31 dòng `ok` pin toàn output, đổi id 3 dòng, `p02` → gap EOF, note `c03`/`c04`, Low17 docs), `z2_audit` 105 dòng / 96 pass / 0 fail / 9 gap, không đổi golden/bootstrap; `Z2.5` ✅: sửa 6 lỗi compiler kiểm toán độc lập vòng 2 + fix review vòng 3 (const-drop return, alias cha/con, deref raw pointer + probe `&x`/phạm vi function/`this`/place qua con trỏ/const xuyên base/`unverified`, cast ternary/rvalue/const), fixture pin `z25_audit_round2.vyn` + 16 `selfhost/z2/z25_*`, manifest 146 dòng, golden win64 1 208 / 14 294 / 0, linux 1 224 / 14 476 / 0, bootstrap Win64 `454E0EA8…` / Linux `ED30A33F…`, audit `sites=497 files=1224 failed=435 diagnostics=435 errors=0 crashed=0 A=473 B1=24 B2=0 C1=0 C2=0`; `Z2.6` ✅: dọn `I_NOTES.md` runner (mô tả Z2.4), header manifest (`c ok detail empty (object checked); c err giữ line:col:regex`), đổi id `g03_call_ref_rvalue_gap/hir` → `g03_call_ref_rvalue_err/hir`, không đổi compiler/golden/bootstrap; `Z2.7` ✅: sửa 8 finding kiểm toán độc lập vòng 3 (Gemini/Antigravity) — call-site alias truy origin pointee (pointer/member/deref/ternary), receiver `pp->m` nhận pointee (hết FP `pp->m(pp)`), place path root→leaf cho parent/child, const pointee xuyên cast/deref/index, chuỗi con trỏ 256 mắt, cast/ternary depth 128; fixture pin `z27_audit_round3.vyn` + 9 `selfhost/z2/z27_*`, manifest 161 rows (152 pass / 0 fail / 9 gap), golden win64 1 209 / 14 305 / 0, linux 1 225 / 14 487 / 0, bootstrap Win64 `A593D0A0…` / Linux `D9F7AA86…`, `o0_audit` rebaseline blocks 2 259 / coverage 58,41 %, audit `sites=592 files=1225 failed=436 diagnostics=436 errors=0 crashed=0 A=568 B1=24 B2=0 C1=0 C2=0`; `Z2.8` ✅: sửa 8 finding kiểm toán độc lập vòng 4 + 3 nhóm FP phụ (Gemini/Antigravity) — root con trỏ chuẩn hoá cho `**pp`/`(*pp)->m`, đa origin nhả hết origin, origin base offset + receiver ternary, const qua place ternary, `p[0]` dùng chung path với `*p`, ternary 17 root (layout path mới), chuỗi 65 cast trả local, const pointee xuyên cast/số học con trỏ (vòng lặp + stack), hết FP `pp->p(pp)`/`h.p->p(h.p)`; fixture pin `z28_audit_round4.vyn` + 7 `selfhost/z2/z28_*`, manifest 180 dòng (176 rows: 167 pass / 0 fail / 9 gap), golden win64 1 210 / 14 316 / 0, linux 1 226 / 14 498 / 0, bootstrap Win64 `4D95A7C7…` / Linux `713418E6…`, `o0_audit` rebaseline blocks 2 283 / coverage 58,51 %, audit `sites=725 files=1226 failed=437 diagnostics=437 errors=0 crashed=0 A=701 B1=24 B2=0 C1=0 C2=0`; mỗi gói một chuỗi commit riêng; quy tắc fix + ngân sách §6; sau 0.7.5 `unsafe` chỉ còn raw operations (A) | có (I9, I10, I7 đều breaking/mới) |
| trước 0.7.6 | **V1** (tài liệu + docs site) | Tài liệu OOP + docs site, **không bump version** | viết lại `docs/Ownership/OOP_Safety.md` + liên kết chéo; sửa drift `Unsafe_vs_Unverified.md`/C–C++ interop/typo `Language_Fundamentals`/link `file:///`; VitePress từ `docs/` (`base: '/docs/'`, sidebar/search), `docs:build` + `docs:check` + CI workflow; URL đích `https://vynlang.github.io/docs/` | không (chỉ docs/site, không đổi compiler) |
| 0.7.6 | **W1** (hướng B) | LLVM nhúng — static LLVM cho bản Linux release | Linux build static (`llvm-config --link-static --libs x86 passes` hoặc LLVM static), `ldd` không còn `libLLVM.so`; giữ flag dynamic cho distro packaging; `strip`/`--gc-sections` + license LLVM; Win64 giữ nguyên | không (đóng gói/link) |
| 0.7.7 | **W2** (hướng B) | Giảm phụ thuộc linker (`clang++`/lld) | ưu tiên `VYN_LINKER`/lld đi kèm hoặc phát hiện linker hệ thống; kiểm `i11_binding` 4 toolchain, `o6a_abi`/`o6a_interop`, `o6b_m1`/`o6b_m3`; ghi rõ vẫn cần linker/CRT trừ khi đóng gói lld | không (đóng gói/link) |
| 0.7.8 | **W3** (hướng B) | Emitter trực tiếp vào LLVM module | bỏ text round-trip (`emitter.vyn` 466 KB → `LLVMParseIRInContext`), giữ đường `--llvm`/`-o .ll` byte-exact hoặc re-bless có kiểm soát (`-Reason W3`); đo lại thời gian golden + kích thước object/exe | không (chất lượng mã; object có thể đổi byte) |
| 0.7.9 | **Y1** (dự phòng) | Fix tồn đọng ngoài chủ đề (chỉ mở nếu có) | danh sách fix pin ở §6 | không |
| 0.7.10 | **B0** | MIR target/layout + hợp đồng VIB v0 + **metadata artifact v1** | `MUnit` mang target, dump ghi target, `AbiModel` dùng chung; **metadata v1 trong section `.vymeta` của object** (schema/version/commit/target/ABI + export C định nghĩa; sidecar tuỳ chọn; deterministic) + công cụ đọc, cổng G13; đặc tả `VIB` (process mode) + C ABI; `codegen_cpp.vyn` tách thành dự án ngoài | không (nội bộ; object hash đổi — re-bless `-Reason B0`) |
| 0.7.11 | **B1** | Backend C (C11) built-in thứ hai | chạy bằng `--backend c`; fixture hello/struct/enum/control flow; LLVM vẫn mặc định | không (thêm lựa chọn) |
| 0.7.12 | **B2** | Backend ngoài qua VIB — process mode | driver gọi tiến trình ngoài qua VIB + C ABI, round-trip object/asm; không cần sửa frontend | không |
| 0.7.13 | **B3** | Backend ngoài qua VIB — dylib mode | nạp thư viện động, cùng hợp đồng VIB | không |

Nếu **không** mở `Y1`, `B0`–`B3` chuyển lên **0.7.9–0.7.12** (`W1`–`W3` vẫn giữ 0.7.6–0.7.8).

Thứ tự trong 0.7.1: **A1 → A2 → A3 → A4 → A4b → I4 → I5 → L1 → I6** (A1–A4 là P0/P1 của Iris,
làm trước để có ABI nền sạch; I4/I5 là tài liệu/pin; L1 sau I4/I5; I6 cuối).
Thứ tự **0.7.2** đã chốt (§6): **P1 → I11 → X1** (ba gói con, mỗi gói một commit/đợt; cùng đích 0.7.2 vì cả ba là điều kiện của G10/§1.2). **0.7.3** đã chốt: **`Z1`** (Linux x64, §6). **0.7.4** = `I8`; **0.7.5** = **`I9` → `I10` → `I7`** (An toàn bộ nhớ, bản cuối 2026; mỗi gói một chuỗi commit riêng, quy tắc fix + ngân sách §6); **0.7.6–0.7.8** = **hướng B (LLVM nhúng)**: `W1` (static LLVM Linux) → `W2` (giảm phụ thuộc linker) → `W3` (emitter trực tiếp vào LLVM module, bỏ text round-trip); sau đó `Y1` dự phòng 0.7.9 (chỉ mở nếu có) và `B0`–`B3` dời 0.7.10–0.7.13 (hoặc 0.7.9–0.7.12 nếu không mở `Y1`); gói **mới** lấy chữ cái đi ngược bảng chữ (`Z` → `Y` → `W` → `V`…), hàng đợi `I7`–`I10`, `B0`–`B3` giữ mã cũ; `B0` phải xong trước `B1`/`B2` (MIR target/layout + `AbiModel` là điều kiện chung).

---

## 5. Chi tiết 0.7.1

### I3b ✅ — C1 trong `unsafe` (issue 0002, phương án A)

Đã xong (`493eac2`, `4f45937`, `14f7020`): hai guard C1 ở `mir_builder.vyn` (`ex_ident`,
`ex_call`) bỏ điều kiện `unsafe_depth_`; `audit_site("C1")` riêng trong `unsafe` bị bỏ;
fixture `o3_move_c1_rejected.vyn` pin cả `unverified` lẫn `unsafe`; golden win64 + linux
cập nhật; `spec/ownership.md`, `Unsafe_vs_Unverified.md`, `CHANGELOG.md`, `I_NOTES.md`,
`O_NOTES.md` cập nhật. **Không làm**: không đổi HIR check, C2, `check_store`.

### A1 ✅ — S-F1 (P0)

Đã xong: nguyên nhân `build_structs` duyệt pool struct theo thứ tự nguồn trong khi
struct của module `import` được nối sau nguồn → field kiểu struct import có layout 0.
`selfhost/hir/hir_builder.vyn`: thêm `slay_` (state 0/1/2) + `ensure_layout` /
`ensure_layout_deps` để layout theo phụ thuộc (base và field by-value) trong cả
`build_structs` lẫn `layout_spec`.

- **Đo**: `theory/std8_layout.py --expect fixed` **123/123** (Win64 + Linux, 0 đỏ);
  `--expect bug` trên binary đã sửa đỏ **đúng 6 dòng `sf1:*`** (24/32/24/32/8/16 so
  với 32/32/32/32/16/16) — mode `bug` pin hành vi 0.7.0 nên đây là kỳ vọng, không
  phải hồi quy. `InterpreterControl` 64 → 72 B (`alloc_raw` trong `interpreter.obj`
  64 → 72).
- **Fixture / golden**: `corpus/codegen/279_a1_import_order_layout.vyn` pin
  `sizeof(Arena)=8`, `sizeof(Holder)=16` (0.7.0 trả 2); golden win64/linux
  `expected:A1`; `update_golden.ps1`/`.sh` nhận reason `A<n>`.
- **Seed**: refresh Win64 `92122FE9…` / Linux `75b3982a…`; stage1 == stage2 ==
  self-link; `check_repro.ps1` REPRO PASS.
- **Không làm**: không đổi quy tắc layout khác; không nới `std` API; không đổi HIR/
  parser.

### A2 ✅ — L-F1 + L-F2 (P0)

Đã xong: `selfhost/codegen/emitter.vyn` phân loại struct by-value theo SysV x86-64 trên
Linux (`platform_ == 1`; nhánh Win64 giữ nguyên). Struct rỗng `E` → không tham số, trả
`void` (`struct_size(E)=1`); >16 B hoặc unaligned/cắt qua ranh giới chunk → `MEMORY`:
tham số `ptr byval(%struct.X) align N`, trả về `void` + `ptr sret(%struct.X) align N
%arg0`; còn lại tối đa 2 chunk INTEGER/SSE (INTEGER thắng), INTEGER rộng `i{bytes*8}`
(`struct_size` nếu chunk 0 và size ≤ 8, nếu không theo byte cuối thực tế), SSE
`double`/`<2 x float>`/`float`, 2 chunk trả `{ t0, t1 }`. Call-site (thường, ctor,
ảo, extern/unresolved), prologue, return, declaration và thunk ảo đi qua cùng đường;
struct rỗng zero-init; `sret` cấp slot + load lại giá trị struct.

- **Đo**: `abi_fixtures_linux.py` **30/30**, `abi_crosslink_linux.py` **30/30** (0 đỏ);
  `o6a_abi` 87/87, `o6a_interop` 13/13, `o6b_m1`/`o6b_m3` PASS; golden win64 không
  đổi; golden linux re-bless `expected:A2` (1 212 fixture / 14 341 check / 0 lỗi).
- **Seed**: refresh `selfhost/bootstrap/linux/vyn-stage0` (`abbb3971…`, 1 735 112 B) vì
  A2 đổi ABI nội bộ; `stage1 == stage2` (`build.sh` PASS); seed Win64 giữ nguyên.
- **Không làm**: không sửa `abi_fixtures.py` Win64 (A1/A2 ngoài phạm vi — giữ cổng chặn
  hồi quy); không đổi mangle; không đổi HIR/parser.

### A3 ✅ — L-F4 (P0)

Đã xong: `selfhost/codegen/emitter.vyn` (chỉ Linux, `platform_ == 1`; nhánh
Win64 giữ nguyên) thêm field `cur_dtor_si_`/`cur_dtor_this_` (reset mỗi
function), nhận diện thân destructor trong `lower_function` (phần cuối tên bắt
đầu `~` + tham số receiver `p0` là struct qua `find_struct`), helper
`find_struct_dtor(si)` (ưu tiên bản có thân) và `emit_dtor_base_calls()` chèn
trước mọi `ret void` của thân destructor (return tường minh nhánh `inst.kind ==
3`, fallthrough `lower_block`, thân rỗng). Base duyệt ngược thứ tự khai báo,
con trỏ `this` chỉnh qua `vt_adjust_ptr`, gọi symbol D2
(`it_dtor_kind_ = 0`).

- **Đo**: `abi_l2_linux.py` **21/21**, 0 đỏ (`dtor_base OK got=1 want=1`; giữ
  19 kiểm còn lại). `abi_fixtures_linux.py` **30/30**,
  `abi_crosslink_linux.py` **30/30**; `o6a_abi` 87/87, `o6a_interop` 13/13,
  `o6b_m1`/`o6b_m3` PASS.
- **Golden**: golden linux re-bless 6 fixture `235`–`240` (`inherit_*`:
  `--llvm`, `-c`, `link/stdout` của 235) `provenance=expected:A3`; full pass
  **1 212 fixture / 14 341 check / 0 lỗi**. Golden win64 **1 196 fixture /
  14 157 check / 0 lỗi** (giữ nguyên).
- **Seed / tái lập**: seed giữ nguyên (Win64 `92122FE9…`; Linux `abbb3971…`
  vẫn cho `stage1 == stage2` SHA `76248913…`, 1 739 320 B); `build.ps1`
  stage1 `8A13F468…` (27 497 984 B); `check_repro.ps1` **REPRO PASS** (91
  artifact). `o0_audit.ps1 -Check` OK, coverage **57.83 %**; `audit_unsafe.ps1`
  `sites=447` (A=426, B1=31, C2=4), không đổi.
- **Không làm**: không làm D3/base ảo, không đổi thứ tự dtor field, không store vptr trong D2.

### A4 ✅ — S-F2 (P1)

> Ghi chú A4b: các số đo dưới đây lúc A4 đo với tên cũ `slice<T>`; A4b đổi
> tên công khai thành `span<T>` (hành vi tương ứng tên mới `span`).

Đã xong: gốc lỗi ở **reader `.vym`** chứ không phải emitter mangling. `VymBuf::method`
ghi nhãn `private:`/`protected:` thành `#p`/`#r` sau 2 dấu cách; `ModLine::tok()` chỉ
tiêu thụ 1 dấu cách nên byte dôi ra bị đọc thành token kế tiếp → lệch record các
method sau (tên/tham số method bị hỏng), khiến Win64 báo H6.2b khi mangle
`slice<int32>` và Linux phát `declare` trùng.

- `selfhost/parsing/module_io.vyn`: thêm `ModLine::take_method_access()` (sau
  `more_on_line()`): nếu còn dấu tách dôi ra và token kế đúng `#p`/`#r` (có boundary)
  thì tiêu thụ, trả 1/2; `read_method` gọi sau khi đọc `op`/`op_symbol` để set
  `is_private`/`is_protected`; bỏ khối `strip_method_access` cũ và hàm chết này.
  Writer `.vym` không đổi → định dạng không đổi.
- **Đo**: Win64 `--llvm` trên `slice<int32>` exit 0, đủ 10 `define` method MSVC
  (`?0slice_int32_t_@…`, `?len@…`, `?operator[]@…`, `?subslice@…`) + `takes`/`makes`/
  `slen`/`sub`; Linux exit 0, 10 `define` Itanium (`_ZN5sliceIiEC2Ev`, `...E3lenEv`,
  `...EixEm`, `_ZNK5sliceIiEixEm`, `...E8subsliceEmm`), **0** `declare` trùng; clang
  `-c` cả hai nền exit 0; asm `-O2` Linux `takes` đọc len `%rsi`, `makes` trả
  `%rax`/`%rdx`, `slen` trả `%rsi` → `slice<int32>` dùng asm trực tiếp, không cần
  mirror `slicep`.
- **Iris `std8_layout.py`** (chạy từ `theory/`): `--expect fixed` **110/123** (13 đỏ:
  10 dòng Linux ABI + 3 `sf2:*`); 3 dòng `sf2:*` đã đổi hành vi đúng (Win exit 0 +
  define; Linux 0 `declare` trùng; clang không còn `invalid redefinition`). Iris cần
  thêm chế độ `fixed` cho `sf2:*` (không sửa từ repo này — ghi chú bàn giao; A4b đổi
  tiếp probe sang `span<int32>`).
- **Golden**: win64 **1 196 fixture / 14 157 check / 0 lỗi**; linux **1 212 fixture /
  14 341 check / 0 lỗi** (giữ nguyên). `e_72`/`e_73` vẫn báo `module 'slice' not found`
  (không có `slice.vym` trong include path).
- **Seed / tái lập**: seed giữ nguyên (Win64 `92122FE9…`, Linux `abbb3971…`);
  `build.ps1` stage1 `558F7C67…` (27 497 984 B); `build.sh` stage1 `C6612A73…`
  (1 739 312 B); stage1 == stage2; `rt.obj`/`rt.o` không đổi; `check_repro.ps1`
  REPRO PASS.
- **Cổng**: `abi_fixtures_linux.py` 30/30, `abi_crosslink_linux.py` 30/30,
  `abi_l2_linux.py` 21/21, `abi_fixtures.py` (Win64 baseline) 0/30 không đổi,
  `o6a_abi` 87/87, `o6a_interop` 13/13, `o6b_m1`/`o6b_m3` PASS, `o0_audit.ps1 -Check` OK
  (coverage **57.82 %**), `audit_unsafe.ps1` `sites=447` (A=426, B1=31, C2=4), không đổi.
- **Không làm**: không đổi mangle primitive (L-F3 giữ `l`/`m`); không đổi tên mangled đã
  chốt; không đổi HIR/parser/cú pháp/`std` API.

### A4b ✅ — Đổi `slice<T>` → `span<T>` (sau A4)

Đã xong: đổi tên công khai của kiểu view `{ptr, len}` từ `slice<T>` sang `span<T>`
cho khớp `std::span<T>` (C++20).

- **Code**: `git mv std/slice.vyn std/span.vyn`; `export module span;`; comment
  `vyn::span<T>` / "A span holds ..."; `struct span`; ctor `span()`,
  `span(T*, uint64)`, copy `span(span<T>)`; `operator[]` + `operator[] const`
  panic `"span index out of range"`; `span<T> subslice(...)` panic
  `"span subslice range out of range"` và trả `span<T>(subPtr, subLen)`. Giữ tên
  method `subslice` (đổi probe Iris tối thiểu); **không** thêm alias `slice`;
  không đổi HIR/parser/cú pháp hay mangle primitive.
- **Fixture**: `e_72_private_method_imported.vyn`,
  `e_73_private_method_imported_member.vyn` đổi `import slice;` → `import span;`,
  `slice<int32>` → `span<int32>` (comment theo tên mới). `std/` không còn
  module/kiểu `slice` (`git ls-files std` không có `slice.vyn`); đã xoá
  `std/slice.obj` generated cũ; compile std vào temp nên không sinh `.vym`/`.obj`
  trong repo.
- **Tài liệu**: `docs/Standard_Modules/Slice.md` → `Span.md`,
  `docs/Standard_Modules/Vector.md` (mục 8), `examples/test_d3_slice.vyn` →
  `test_d3_span.vyn` đổi tên kiểu/module; `update_golden.sh`/`.ps1` mở rộng regex
  provenance nhận `A<n>[a-z]` (`A4b`); changelog *cũ → mới* + migrate
  (`CHANGELOG.md`).
- **Đo** (compile `std/span.vyn` vào temp): `span.vym` 545 B + `span.obj` (Win 306 B,
  Linux 488 B), exit 0, không ghi vào `std/`. Probe `span<int32>`: Win64 `--llvm`
  exit 0, 10 `define` method MSVC (`?0span_int32_t_@…`, `?len@…`, `?n_secret@…`,
  `?n_guarded@…`, `?len_revealed@…`, `?operator[]@…` ×2, `?subslice@…`) +
  `takes`/`makes`/`slen`/`sub`; 0 `declare` span; clang `-c` exit 0. Linux exit 0,
  10 `define` Itanium (`_ZN4spanIiEC2Ev`, `...EC2EPim`, `...EC2ES0_`, `...E3lenEv`,
  `...E8n_secretEv`, `...E9n_guardedEv`, `...E12len_revealedEv`, `...EixEm`,
  `_ZNK4spanIiEixEm`, `...E8subsliceEmm`), 0 `declare` span; clang `-c` exit 0; asm
  `-O2` `takes` đọc len `%rsi`, `makes` trả `%rax`/`%rdx`, `slen` trả `%rsi` →
  `span<int32>` dùng asm trực tiếp, không cần mirror.
- **Golden**: win64 **1 196 fixture / 14 157 check / 0 lỗi** (không đổi); linux
  **1 212 fixture / 14 341 check / 0 lỗi** — re-bless 16 record của 2 fixture
  `e_72`/`e_73` (`provenance=…|expected:A4b`; `manifest.txt` `updated_reason=A4b`);
  hai fixture giờ báo `module 'span' not found` (không có `span.vym` trong include
  path).
- **Iris `std8_layout.py`** (chạy từ `theory/` với bản copy `std/` trong temp):
  `--expect fixed` **exit 2** — dừng ngay bước build 10 module vì `MODULES` còn
  `"slice"` (`std/slice.vyn` đã đổi tên), chưa tới 123 dòng. Iris cần: `MODULES`
  `slice`→`span`, probe `span<int32>`, thêm mode `fixed` cho `sf2:*` (không sửa từ
  repo này — bàn giao). Các cổng Iris ABI không đổi.
- **Cổng / tái lập**: `o0_audit.ps1 -Check` CHECK OK, coverage **57.82 %**
  (`logical=49150`, `unsafe_lines=20732`, `unverified_lines=1063`; std 45.16 %,
  selfhost 58.26 %); `audit_unsafe.ps1` `sites=447` (A=426, B1=31, C2=4) không đổi;
  `audit_unsafe.ps1 -MirAfterHir -AllowEmpty` `sites=35 C1=35` không đổi;
  `abi_fixtures_linux.py` 30/30, `abi_crosslink_linux.py` 30/30, `abi_l2_linux.py`
  21/21, `abi_fixtures.py` 0/30 baseline, `o6a_abi` 87/87, `o6a_interop` 13/13,
  `o6b_m1`/`o6b_m3` PASS; seed/compiler giữ nguyên (`check_repro.ps1` REPRO PASS —
  91 artifact, stage1 Win64 `C817AB32…` 27 497 984 B; `build.sh --self-link` PASS
  stage1 Linux `AB9CE28F…` 1 739 312 B; hai SHA này khác A4 `558F7C67…`/
  `C6612A73…` vì A4 build gắn `-GitHash e2b4fe7`, nay gắn HEAD `b6d238a`).
- **Không làm**: không thêm alias `slice`; không đổi tên method `subslice`; không đổi
  HIR/parser/cú pháp/API khác của `std/`; không bump version/tag (`I6`).

### I4 ✅ — Chốt ba lỗ hổng (pin hành vi, không sửa)

0.7.1 **pin** hành vi hiện tại; sửa ở `I9`/`I10`. Không đổi compiler/codegen:

1. **Nested mutable khác binding vẫn reject** — `has_mutable` boolean đã thành counter
   `mutable_depth` từ O2, nhưng B1 vẫn so `> 0` tại mỗi binding; `mutable_depth` chỉ > 1 qua
   reborrow O5 (một exclusive borrow dùng chung). Ghi **giới hạn có tên**
   `spec/ownership.md` §7.5.1, fixture `mir/lifetime/i4_nested_mutable_pin.vyn` pin cả hai
   (nested `int32& b = x` bị reject `cannot create a second mutable reference to 'x'`;
   reborrow `int32& s = a` được nhận). **Đã sửa ở `I9` (0.7.5)**: nested mutable khác binding
   trong block lồng được nhận, sibling reborrow/call ref trên biến thường bị reject (theo borrow
   graph); xem §7.5.1 `spec/ownership.md`.
2. **`check_store` giữ có chủ đích** — đọc lại `mir/interpreter.vyn:348-350`
   (`lenptr.p = &dec_len;` trong `unsafe`): bỏ guard sẽ từ chối chính runtime; còn `check_store`
   là *dead by construction* với chương trình tới được MIR (`mir_builder.vyn:2469-2476`). Quyết
   định **giữ** guard + hàm, không làm nó tới được; ghi `spec/ownership.md` §7.1 và
   `selfhost/I_NOTES.md` mục I4. `I9` đã xét lại và giữ nguyên quyết định.
3. **C2 nợ có tên** — `spec/ownership.md` §7.5.2; fixture
   `codegen/i4_c2_bounds_pin.vyn`: `safe_read` có `icmp` + `__vyn_panic`, `unsafe_write` trong
   `unsafe` không có bounds check; **đã đóng ở `I10` (0.7.5)**: cả hai hàm giờ đều có bounds
   check, `unsafe` chỉ còn A.

- **Golden**: thêm 2 fixture vào win64/linux (`corpus.txt`, record đầy đủ 10 mode),
  `provenance=expected:I4`, `updated_reason=I4`; các record cũ không đổi.
- **Không làm**: không đổi counter, không sửa `emitter.vyn` bounds check, không thêm kiểm tra mới.

### I5 ✅ — Std ↔ tài liệu khớp

`std/` 14 module: `alloc`, `arena`, `expected`, `hash_map`, `hash_set`, `io`, `math`,
`optional`, `rt`, `span`, `start`, `string`, `unique_ptr`, `vector` —
`docs/Standard_Modules/` 9 trang.

1. Bảng 14 ↔ 9; `alloc`, `arena`, `rt`, `start` quyết định *API người dùng* (thêm trang)
   hay *nội bộ runtime* (ghi rõ trong `std/README` nếu có, hoặc đầu file).
2. `docs/Ownership/Unsafe_and_Casts.md` trỏ sang `Unsafe_vs_Unverified.md` (một câu + link).
3. `Unsafe_vs_Unverified.md`: §4 (provenance) đánh dấu **sau 0.7.1 (`I8`)**; §9 tách hàng
   0.7.0 / 0.7.1 (`I3b` + 0.7.1 đã cập nhật) / 7.x; trạng thái *shipped* kèm số fixture.

- **Gate**: không module nào vừa không có trang vừa không có ghi chú nội bộ; hai trang ownership
  link hai chiều; không trang nào hứa provenance trong 0.7.1.
- **Đã làm (I5)**: `std/README.md` bảng 14 module ↔ 11 trang: 9 trang cũ + `Alloc.md`
  (`alloc`, API người dùng mức thấp) + `Arena.md` (`arena`, API người dùng); `rt` và `start`
  quyết định **nội bộ runtime** — ghi chú tại `std/README.md`, không thêm trang. Hai trang
  ownership link hai chiều (`Unsafe_and_Casts.md` §1 → `Unsafe_vs_Unverified.md`;
  `Unsafe_vs_Unverified.md` §10 → `Unsafe_and_Casts.md`). `Unsafe_vs_Unverified.md`: §4 tiêu
  đề/section đánh dấu **sau 0.7.1 (0.7.4 / `I8`)**; status + §9 tách hàng 0.7.0 / 0.7.1
  (shipped, số gate win64 1 198/14 182/0, linux 1 214/14 366/0, audit `sites=448`) / 0.7.2 /
  later / 0.8; §10 thêm `check_store` (I4 giữ cho interpreter) + link `std/README.md`.
  `Expected.md` ghi rõ provenance note cho `unverified` là 0.7.4, không có trong 0.7.1;
  `spec/ownership.md` `std/slice` → `std/span` (ghi tên cũ trước A4b). Gate I5: 14/14 module
  có trang hoặc ghi chú nội bộ, hai link hai chiều, không trang nào hứa provenance trong
  0.7.1. Không đổi module/API std, seed/compiler/`rt.*` giữ nguyên.
- **Không làm**: không viết module mới, không đổi API std.

### L1 ✅ — Chạy 56 fixture Loki trên 0.7.1

- **Gói**: `D:/project/vyn/fixtures/proposed-upstream/` (`FREEZE.sha256`, manifest
  `f273a148…`, aggregate `47719a94…`); 56 fixture / 28 delta ID; chưa chạy trên Vyn thật.
- **Việc**: chạy từng file với driver 0.7.1 (cả parse/compile/run theo từng fixture), đối chiếu
  kỳ vọng ghi trong manifest/SPEC-DELTA; phân loại pass/fail/crash; gửi kết quả lại Loki.
- **Gate**: 56/56 có kết quả, không crash; khác biệt kỳ vọng ghi rõ lý do (sửa trong 0.7.1 nếu
  thuộc phạm vi, còn lại ghi "để sau").
- **Đã làm (L1)**: xem [`selfhost/L1_LOKI_RESULTS.md`](selfhost/L1_LOKI_RESULTS.md). Freeze **58/58 OK**; 56/56 chạy xong,
  **0 crash**; 6 accepted (3 `ok` + 3 `reject`), 50 rejected (chẩn đoán 0.7.1, không mã
  `Lxxxx`). False-accept checker: `D-M2-1_bad` (L0101), `D-M3-5_bad` (L0140); runtime-stage
  `D-M5-3_bad` (L0190) accepted nhưng trap chưa quan sát được vì fixture không có `main` và
  0.7.1 chưa có `L0183`/`L0190`/`UnsupportedFeature`. Đo lại toàn bộ 56 fixture: **2 238 ms**
  (trung bình 40.0 ms/fixture, max 140 ms). Không sửa gói Loki; không đổi
  seed/compiler/golden/`rt.*`.
- **Không làm**: không sửa gói fixture đã đóng băng; không tự thêm fixture từ đề xuất Loki.

### I6 ✅ — Phát hành 0.7.1

- **Đã làm (I6)**:
  1. Bump `0.7.1`: `selfhost/app/buildinfo.vyn:19`, default `-Version` ở
     `selfhost/build.ps1:52` (và comment `:23`/`:40`), `selfhost/build.sh:71`
     (help `:56`), ví dụ `selfhost/bootstrap/README.md:133`. Driver báo
     `vyn 0.7.1 (<short git hash>)`.
  2. `CHANGELOG.md`: mục `0.7.1 — 2026-12-27 (tag 0.7.1)`; breaking đã ghi *cũ → mới*
     kèm migrate (I3b/C1, A1/A2/A3/A4/A4b); thêm mục gate phát hành.
  3. `README.md`: thay hand-off 0.7.0 bằng 0.7.1; số golden Win64/Linux mới; trạng thái
     *shipped* + lộ trình 0.7.2+; `docs/Interoperability/Cpp_Interoperability.md` ghi
     0.7.1 vẫn chưa tương thích C++ đầy đủ.
  4. Chạy lại đủ cổng §7 trên bản 0.7.1 (xem bảng §7 và `I_NOTES.md` I6): G1/G1b golden,
     G2 tái lập, G3 coverage, G4/G4b ABI, G5–G5c Iris, G6 audit unsafe, G7 giữ kết quả L1;
     G10 (`X1`) ngoài phạm vi 0.7.1 và ghi `chưa đo`.
  5. Annotated tag `0.7.1` trên commit phát hành; **chưa push** (chờ user yêu cầu).
- **Gate**: các cổng §7 xanh (trừ cổng chặn hồi quy đã biết là đỏ có chủ đích: G5
  `std8_layout.py` exit 2 do Iris còn `slice`; G5c `abi_fixtures.py` 0/30 baseline;
  G10 ngoài phạm vi); `I_NOTES.md` có đủ mục I3b (0.7.1), A1–A4, I4, I5, L1, I6.
- **Không làm**: không đổi ngôn ngữ sau `I5`; không nhét việc của `I7`+ vào 0.7.1.

---

## 6. Lộ trình 0.7.x (sau 0.7.1)

Mỗi bản mở **đúng một gói** với cùng kỷ luật §1.0; số thứ tự bản có thể dời nếu có gói chen
ngang (ghi vào bảng này, không nhét vào bản đang chạy). Ngoại lệ có chủ đích: **0.7.2** gồm ba
gói con theo thứ tự **P1 → I11 → X1** (mỗi gói một commit/đợt, cùng đích 0.7.2) vì cả ba là điều
kiện của G10/§1.2; **0.7.5 = An toàn bộ nhớ** gồm **`I9` → `I10` → `I7` → `Z2`** (mỗi gói một
chuỗi commit riêng; `Z2` kiểm toán âm/dương kèm `I9-fix` — quy tắc fix + ngân sách ở §6). Từ **0.7.3**, gói mới lấy chữ cái **đi ngược
bảng chữ** — `Z` cho 0.7.3, `W` cho hướng B (0.7.6–0.7.8: `W1`–`W3`), `V` cho **`V1` — tài liệu + docs site** (làm **trước 0.7.6**, không bump version), `Y` dành cho `Y1` dự phòng (0.7.9) — vì các chữ phía trên đã
dùng hết (`A`, `B`, `H`, `I`, `L`, `O`, `P`, `X`); hàng đợi cũ `I7`–`I10`, `B0`–`B3` giữ nguyên
mã: `I8` ở 0.7.4; `I9`/`I10`/`I7` ở 0.7.5; **hướng B (LLVM nhúng)** `W1`–`W3` ở 0.7.6–0.7.8; `Y1` dự phòng 0.7.9; `B0`–`B3` từ 0.7.10 (hoặc 0.7.9 nếu không mở `Y1`).

### 0.7.3 — Linux x64 (mã `Z1`, chốt 2026-12-28; ✅ phát hành 2026-12-28, tag `0.7.3`; đo qua GitHub Actions CI/CD)

**Lý do**: 0.7.2 (`P1`/`I11`/`X1`) phát hành với phép đo và cổng chính trên **Win64**; bảng
§1.2 và `docs/BENCHMARKS.md` để toàn bộ cột **Linux x64 (Itanium ABI)** là `chưa đo`, còn
`bench/run_bench.py` và 6 arm gắn cứng toolchain Win64 (`-target x86_64-pc-windows-msvc`,
`.exe`, `CC/CXX = clang-cl` cho Rust `cxx`, `-target x86_64-windows-msvc` cho Zig). Máy local
không còn đủ dung lượng để cài thêm toolchain Linux (rustc/cargo, Zig) và đo cục bộ, nên 0.7.3
chuyển phép đo sang **GitHub Actions CI/CD**: thêm workflow chạy trên runner GitHub (Linux
`ubuntu-latest` + Win64 `windows-latest`), dựng stage 1 từ cây phát hành, đo lại cùng bộ
workload + chi phí build/link cho cả hai nền, điền số thật vào bảng §1.2 /
`docs/BENCHMARKS.md` và đóng nốt G10 cho hai nền.

**Gói `Z1` — Linux x64: benchmark X1 trên CI + parity (một commit/đợt, cùng đích 0.7.3)**:

1. **Z1a — hạ tầng bench Linux**: thêm nhánh Linux cho `bench/run_bench.py` và 6 arm, giữ
   nguyên workload/checksum/format output, nhánh Win64 không đổi (chọn theo host hoặc
   `--platform`): clang++ `-O2 -std=c++17` (không `-target ...-msvc`), exe không đuôi
   `.exe`, Vyn `--target itanium` + `-c -o host.o` (driver stage 1 Linux + `rt.o`),
   Rust FFI/`cxx` build native Linux (`CC/CXX` là clang++/g++, `cxx` 1.0.206; trên CI có
   mạng nên bỏ `--offline` hoặc vendor), Zig `-target x86_64-linux-gnu` (hoặc native) thay
   đuôi Windows; `--runtime` nhận cả `rt.obj`/`rt.o`.
2. **Z1b — workflow GitHub Actions đo benchmark**: thêm workflow mới (vd
   `.github/workflows/bench.yml`, `workflow_dispatch` + `push`/`pull_request` khi đổi
   `bench/`), hai job:
   - **`bench-linux`** (`ubuntu-latest`, x64): cài LLVM 21.1.6 đầy đủ (clang++/`llvm-config`
     21 — `selfhost/build.sh` cần, bản apt của runner có thể chỉ 18/20), Rust/cargo + `cxx`
     1.0.206, Zig 0.13.0, Python 3; dựng stage 1 bằng `selfhost/build.sh` + `rt.o` từ `std/rt.vyn`;
   - **`bench-win64`** (`windows-latest`, x64): LLVM 21.1.6 đầy đủ + cache như
     `selfhost-dogfood.yml`, Rust/cargo + `cxx` 1.0.206, Zig 0.13.0; dựng stage 1 bằng
     `selfhost/build.ps1` + `rt.obj`.
   Cả hai chạy `python bench/run_bench.py --rounds 7 --n 100000000` (cùng commit, cùng script),
   in/ghi thông tin runner (OS image, CPU, phiên bản clang/g++/linker/rustc/Zig, runner
   labels, run URL), upload JSON kết quả bằng `actions/upload-artifact`; không đưa số đo vào
   repo trước khi review.
3. **Z1c — tài liệu**: `docs/BENCHMARKS.md` thêm bảng **Linux x64** và **Win64 đo lại trên
   GitHub-hosted runner** (môi trường + runtime + build/link + glue + tóm tắt + lệnh tái
   lập qua workflow/artifact); bảng §1.2 điền số Linux + cập nhật số Win64 theo cùng lần đo
   CI; giữ bảng Win64 local của 0.7.2 (`X1`, i3-1215U) ở mục "Previous milestones" để đối
   chiếu; ghi rõ phần cứng runner khác máy local nên số chỉ so trong cùng bảng CI; ô nào
   chưa đo được vẫn ghi `chưa đo`, không suy đoán.
4. **Z1d — cổng Linux trên cây phát hành**: `selfhost/build.sh --self-link --golden` (golden
   linux **1 214 / 14 366 / 0**), `o6b_m1`/`o6b_m3` PASS, `i11_binding` linux-clang++/
   linux-g++ PASS, `o6a_abi` 87/87 + `o6a_interop` 13/13, `o0_audit.ps1 -Check` OK; refresh
   seed Linux + bump `0.7.3`; nếu compiler đổi thì chạy lại golden Win64 + self-link +
   `check_repro` Win64.

- **Nghiệm thu**: bảng §1.2 và `docs/BENCHMARKS.md` có số **Linux x64** và **Win64** thật đo
  trên GitHub-hosted runner cho cả 6 arm (median/min/max 7 vòng, 5 lần build+link, checksum
  khớp `12750000000`/`12326261514825405568`, phiên bản compiler/linker/OS/CPU, commit, run
  URL + lệnh tái lập); hết ô `chưa đo` cho Linux; cổng Linux xanh; cổng Win64 giữ nguyên;
  xong bump + seed 0.7.3.
- **Không làm**: không đổi parser/HIR/ABI/layout; không thêm arm/workload; không đo cục bộ/
  WSL cho 0.7.3 (dùng runner CI); không bịa số, không suy đoán từ số Win64 local; không lưu
  artifact đo vào repo.
- **Rủi ro / điều kiện**: runner `ubuntu-latest`/`windows-latest` là VM 2–4 vCPU → số đo
  không so trực tiếp với i3-1215U local (chỉ so trong cùng bảng CI); cần pin/cài **LLVM
  21.1.6** cho Linux (bản có sẵn trên runner có thể cũ hơn) và `cxx` 1.0.206/Zig 0.13.0
  cho cả hai job; cần mạng để cargo tải crate (hoặc vendor); timeout workflow đủ cho 7 vòng
  × 6 arm `n`=100M; nếu một arm không dựng được trên CI thì ghi rõ `chưa đo` thay vì bịa số.

### 0.7.2 — hoàn thiện phần quan trọng (chốt 2026-12-27)

**Lý do**: đo sơ bộ ngày 2026-12-27 (ngoài repo, thư mục tạm
`D:\AppData\Local\Temp\opencode\i6bench\perf`; **chưa phải số chính thức của X1**) cho thấy
Vyn 0.7.1 đúng về ABI C++ (C++ gọi ảo vào Vyn ~1,16× C++ thuần gọi ảo) nhưng chậm vì **codegen**
(`alloca` + load/store stack mỗi vòng, chưa unroll) và **binding C++ trực tiếp còn thiếu**
(mangling MSVC thiếu calling-convention `A`, free function bị module-qualify, `import cpp` chưa
có trong parser selfhost); bảng so sánh §1.2 vẫn `chưa đo`. 0.7.2 đóng đúng ba khoảng này.

**Mốc đo sơ bộ (tham khảo, ngoài repo)** — Win64, clang/clang-cl 21.1.6, MSVC linker
14.51.36231, rustc/cargo 1.97.1, cxx 1.0.206, Zig 0.13.0, driver Vyn 0.7.1 `46ea1107a9c5`;
100M vòng/workload, median 7 vòng xen kẽ (ms); checksum khớp `12750000000` / `12326261514825405568`:

| Nhánh | native_host | native_cpp | host_to_cpp | cpp_to_host | build host (median) | exe |
|---|---:|---:|---:|---:|---:|---:|
| Vyn `extern "C"` | 213,35 | 115,87 | 186,78 | 66,35 | 42,5 ms | 215 552 B |
| Vyn C++ ABI (vtable) | 211,24 | 114,74 | 211,99 | 134,04 | 67,6 ms | 215 552 B |
| Rust FFI (`extern "C"`) | 115,37 | 113,58 | 58,41 | 59,35 | 163,3 ms | 144 896 B |
| Rust `cxx` | 114,69 | 114,60 | 59,51 | 59,52 | chưa đo riêng (clean cargo ~19,5 s; incr 2 014,6 ms) | 137 216 B |
| Zig `@cImport` | 143,62 | 116,29 | 58,24 | 59,32 | 184,9 ms | 144 896 B |
| C++ thuần vtable (baseline) | 116,90 | 117,27 | 123,96 | 121,58 | — | — |

(Startup wall ~21,5–24,6 ms mọi nhánh; clean build Vyn 786,1 ms / Vyn C++ ABI 840,4 ms / Rust FFI
932,4 ms / Zig 950,7 ms; incremental 184,7 / 213,7 / 315,0 / 327,7 ms.)

**Gói con (thứ tự bắt buộc P1 → I11 → X1; mỗi gói một commit)**:

- **P1 — Codegen tối ưu** (mã mới `P`):
  1. **P1a SSA/mem2reg**: bỏ `alloca` + load/store stack cho scalar cục bộ (promote trước/sinh
     SSA trực tiếp); IR vòng lặp không còn `load/store` biến `x`/`sum`/`i`.
  2. **P1b loop opts**: unroll (`-O2`-tương đương, tối thiểu 4× cho vòng đếm được), LICM,
     strength reduction — làm trong emitter hoặc pass LLVM trước khi sinh object.
  3. **P1c thân hàm gọi ảo**: `host_step` không spill prologue; giữ đường gọi vtable không
     wrapper để `cpp_to_host` bám C++ vtable.
  - **Nghiệm thu (mục tiêu)**: `native_host` ≤ ~1,25× `native_cpp`; `host_to_cpp` Vyn
    `extern "C"` ≤ ~1,3× direct call; `cpp_to_host` ≤ ~1,05× C++ thuần vtable; golden giữ
    **1 198/14 182/0** (win64) và **1 214/14 366/0** (linux); self-link + repro xanh.
  - **Không làm**: không đổi parser/HIR/ABI/layout, không re-bless golden hành vi.
  - **Sai khác đã thực hiện (2026-12-27)**: phần "không re-bless golden hành vi" không giữ
    được với `default<O2>`. Bốn fixture UB (41/42/43/172) đổi mã thoát, hai fixture
    vararg double trên Linux (165/226) in đúng `1.5`/`2.5` thay vì `0.0`, hai fixture
    168/171 đổi offset chẩn đoán linker. Đã re-bless đúng các record này với
    `provenance=expected:P1`; cũ → mới và migrate ghi trong `CHANGELOG.md` mục 0.7.2,
    số đo/lệnh tái lập ở `selfhost/I_NOTES.md`. Không đổi parser/HIR/ABI/layout.
- **I11 — ABI nguồn + binding C++ trực tiếp** (✅ 2026-12-28):
  1. **Mangling** ✅: MSVC đúng chuẩn clang/MSVC — calling-convention `A` (`?free@@YAHHH@Z`),
     member const/non-const `QEBA`/`QEAA`, ctor/dtor `??0`/`??1`, pointer-to-struct
     `PEAU`/`PEAV`, free function không module-qualify (mangle từ tên khai báo, không prefix
     module); backref tên/kiểu, template scope, `main` → `vyn_main`; Itanium giữ chuẩn + alias
     `C1`/`D1` + `D0` cho virtual destructor import.
  2. **Khai báo C++ phía Vyn** ✅: `extern "C++"` khối hoặc một khai báo (free/member/ctor/dtor,
     struct/class/enum/using), declaration-only `;` phát LLVM `declare`; `extern "C"` giữ nguyên;
     diagnostic `extern "X"` → `expected 'C' or 'C++' after 'extern'`.
  3. **Thunks/RTTI + `I1d-11`** ✅: vtable/RTTI hai chiều; `I1d-11` đã sửa từ O6a.
  4. **Fixture link hai chiều** ✅: `selfhost/abi/i11_binding_vyn.vyn` + `i11_binding_cpp.cpp` +
     `i11_binding_expected.txt` + `selfhost/i11_binding.ps1` PASS 4 toolchain (Win64
     clang++/MSVC cl+link, Linux clang++/g++); `llvm-nm` kiểm `?host_step@@YA_K_K@Z` /
     `_Z9host_stepm`; không thunk tay.
  - **Nghiệm thu**: fixture PASS 4 toolchain; `o6a_abi` 87/87 + `o6a_interop` 13/13 giữ xanh;
    `o6b_m3` Linux PASS; golden win64 **1 198/14 184/0** (`expected:I11`, 586 fixture; `226`
    hết nondet +2 check link), linux **1 214/14 366/0** (`expected:I11`, 38 fixture); fixed point
    2 nền + seed refresh.
  - **Không làm**: `S11`/STL bitcast, `union`, overload const, virtual base (D3).
  - **Sai khác đã thực hiện (2026-12-28)**: mục `import cpp` (tự parse header C++) + namespace
    `cpp::` không làm trong 0.7.2; I11 dùng khai báo tường minh `extern "C++"` (không cần
    mirror/thunk tay) — ghi `CHANGELOG.md`/`I_NOTES.md`/`spec/deferred.md` §2.3. `I1d-11` đã
    sửa từ O6a. Golden Win64 tăng 2 check (14 182 → 14 184) do `226_structured_binding_mixed`
    từ `link/nondet.txt` thành deterministic (stdout `7 0.00 1`, exit 7, `nondet=0`).
- **X1 — Benchmark + bảng so sánh (G10)**:
  1. Đưa harness + script đo vào repo (5 nhánh: Vyn `extern "C"`, Vyn C++ ABI vtable, Rust FFI,
     Rust `cxx`, Zig + baseline C++ thuần vtable) và `docs/BENCHMARKS.md`.
  2. Đo lại **sau khi P1/I11 xong** và ghi cả mốc trước/sau: `-O2` tương đương, 5–7 vòng xen
     kẽ, median + min/max, checksum, phiên bản compiler/linker, OS/CPU, commit, lệnh tái lập.
  3. Cập nhật bảng §1.2 bằng số thật; ô chưa đo (vd Linux/Itanium) giữ `chưa đo`.
  - **Gate G10**: fixture link hai chiều C++ (+ C) xanh 2 nền; 3 cặp Vyn–C++ / Rust–C++ /
    Zig–C++ (+ nhánh Vyn C++ vtable) có số đo thật, lệnh tái lập rõ; không ô nào không nguồn.
  - **Không làm**: không bịa số, không so sánh với C++ thuần như một cặp chính (chỉ baseline
    nội bộ, ghi rõ nếu đưa vào docs).
  - **Đã thực hiện (2026-12-28)**: `bench/{common,vyn,vcpp,cpp_vtable,rust_ffi,rust_cxx,zig}` +
    `bench/run_bench.py` đã vào repo; đo trên cây commit `be244a5` (stage 1 `BEFFF9E7…`,
    `rt.obj` `39E1BF8D…`, Win64 clang++ 21.1.6 / MSVC linker 14.51.36248.0, rustc/cargo 1.97.1
    + `cxx` 1.0.206, Zig 0.13.0, i3-1215U, Win11 10.0.26300) với `--rounds 7 --n 100000000`.
    Kết quả Win64 (median ms): Vyn `extern "C"` `native_host` 93,5 / `host_to_cpp` 50,1 /
    `cpp_to_host` 49,9; Vyn C++ ABI vtable 97,5 / 104,4 / 102,8 (`cpp_to_host` 0,996× C++ vtable,
    `host_to_cpp` 0,997×); Rust FFI 94,2 / 47,9 / 48,2; Rust `cxx` 94,8 / 50,4 / 50,7; Zig 117,6 /
    48,8 / 49,0; C++ vtable baseline 94,3 / 101,8 / 101,1. Checksum mọi arm:
    `12750000000` (`native_*`) và `12326261514825405568` (gọi chéo). Clean build+link median:
    Vyn 589,0 / Vyn C++ ABI 622,6 / Rust FFI 648,1 / Rust `cxx` 14 128,4 (một cargo clean, offline) /
    Zig 873,2 / C++ baseline 582,7 ms; exe 215 040 / 215 552 / 144 896 / 137 216 / 144 896 /
    145 408 B; glue tay và lệnh tái lập trong `docs/BENCHMARKS.md`. **Sai khác**: chỉ đo Win64;
    Linux x64 (Itanium) giữ `chưa đo`; `bench/rust_cxx/src/main.rs` đã bỏ 3 dòng comment sót
    từ lần chạy nháp; `--out` ghi JSON ra temp, không commit artifact đo.

**Ngoài 0.7.3**:

- **0.7.4 = `I8` — provenance đầy đủ + `--warn-unverified-escape`** ✅ **đã phát hành 2026-12-28 (tag `0.7.4`)**: side-table theo whitelist
  (`spec/ownership.md` §7.6), thêm summary callee, note dataflow; kiểm chứng bật/tắt flag
  không đổi semantics; không breaking. Trước khi làm phải sửa các mốc lịch sử đang lệch (G9):
  `spec/ownership.md` + `docs/Ownership/Unsafe_vs_Unverified.md` (I8 = 0.7.4, I9/I10/I7 = 0.7.5);
  parser message `unverified fn` chỉ sửa khi tới `I7` để không đổi golden sớm.
- **0.7.5 = "An toàn bộ nhớ" — bản cuối 2026, phiên bản lớn nhất của 0.7.x**: hoàn thành nốt
  họ tính năng an toàn bộ nhớ kiểm chứng còn lại, gồm đúng ba gói theo thứ tự
  **`I9` → `I10` → `I7`** (mỗi gói một chuỗi commit riêng):
  - `I9` — ✅ **đã xong** (chưa bump): `mutable_depth`/`has_mutable` → borrow graph thật:
    chấp nhận nested mutable khác binding đúng nghĩa; fixture `i4_nested_mutable_pin.vyn` đổi
    kỳ vọng; **breaking** (chặt hơn: sibling reborrow và call trả ref trên biến thường bị reject).
  - `I10` — ✅ **đã xong** (chưa bump): C2 đóng — `unsafe` thôi tắt bounds check array tĩnh
    (`emitter.vyn` `emit_bounds_check` luôn phát check, bỏ `cur_in_unsafe_`); fixture
    `i4_c2_bounds_pin.vyn`, `26_array_unsafe.vyn`, `mir/cfg/05_assign_array_element.vyn` đổi
    kỳ vọng; **breaking** (chương trình vượt bounds trong `unsafe` giờ panic runtime thay vì
    ghi ngoài mảng).
  - `I7` — ✅ **đã xong** (chưa bump): `unverified fn` effect ở chữ ký — parser desugar
    `unverified fn` / `unverified <type>` / `export unverified` / method/ctor/dtor/operator/
    virtual trong struct thành `block { unverified { body } }` (`wrap_unverified_body`/
    `wrap_fn_body_unverified`, outer compound block giữ root thân hàm là block); HIR kind 15 /
    MIR `st_unverified`; message local fn mới; fixture `i7_unverified_fn.vyn`,
    `i7_unverified_fn_no_a.vyn`, `parser/err/i7_unverified_fn_local.vyn`; golden Win64
    **1 202 / 14 228 / 0**, Linux **1 218 / 14 410 / 0**; bootstrap Win64 `D9D90E8D…` / Linux
    `770EB18A…`; **mới** (`unverified fn` trước đây bị parser từ chối).
  - `Z2` — ✅ **đã xong** (chưa bump): kiểm toán âm/dương (sau `I7`, theo yêu cầu user) — bộ
    kiểm toán riêng `selfhost/z2/` (59 fixture) + `selfhost/z2_audit.ps1` + `selfhost/z2/manifest.txt`
    (6 cột TAB: id / file / mode / expect / expect_detail / note), KHÔNG đặt fixture trong
    `selfhost/corpus/` (không đổi golden). Mode `hir` (`--hir`) / `mir` (`--mir`) / `llvm`
    (`--llvm`) / `c` (`-c -o obj`); `expect=ok` (exit 0 + regex output), `err` (exit != 0, mọi
    dòng `<file>:<dòng>:<cột>: error:` phải khớp đúng một kỳ vọng `dòng:cột:regex` và mọi kỳ
    vọng đều được khớp), `gap` (exit hiện tại `exit=N`, báo GAP vào `Y1`). Nhóm: parser/
    cú pháp `p*`, kiểu/HIR `t*`, A raw ops `a*`, B1 borrow `b*`, I9 borrow graph `i*`, C1 move
    `c*`, I7 `unverified` `u*`, I10 bounds check `n01`, `expected` must-use `e*`, gap `g*`/
    `t05`/`t07`. Kết quả: **105 dòng, 96 pass, 0 fail, 9 gap** (`z2_audit.ps1 -Driver <stage1>`).
    Lỗi tìm thấy đã sửa trong 0.7.5 = nhóm `I9-fix:` (4 fix bên dưới, fixture pin
    `mir/lifetime/i9fix_member_ref_bind.vyn` + `i9fix_lifetime_gaps.vyn`, golden
    `expected:I9`, mục "Sửa lỗi" `CHANGELOG.md`); lỗi ngoài chủ đề ghi hàng đợi `Y1`; commit
    riêng `Z2: ...` (không bump/tag).
  - **`I9-fix` — sửa 4 lỗ lifetime/borrow lộ ra nhờ `Z2`** (chưa bump): (1) `check_ref_binding`
    danh sách kind place ghi nhầm Ternary 10 thay Member 13 → `int32& a = s.x;` bị từ chối nhầm,
    `c ? x : y` lọt; sửa `6 || 7 || 12 || 13`; (2) thêm `is_byval_param` + `check_return` đi ngược
    base Index/Member tới root IdentRef cho `T&` (`isref != 0`, giữ `char* msg()` trả `d.msg`):
    trả tham chiếu tới member/phần tử của local và tham số by-value bị reject `returning a
    reference to a local variable (dangling reference)`; (3) `ex_call` nhánh `move(x)` gọi
    `check_assign_borrow` trước `mark_moved_out` → `cannot assign to 'x' — it is immutably
    borrowed`; (4) `st_decl` nhánh `ik == 12 || ik == 13` đi ngược base tới root rồi chạy
    `find_active_ref_l`/`reborrow_into_l`/`check_borrow_l`/`register_borrower_l` → hai tham chiếu
    cùng phần tử/member bị reject `cannot create a second mutable reference`. Bootstrap Win64
    `C09F36C9…` (38 944 256 B) / Linux `B8285D95…` (1 408 160 B) PASS; golden Win64/Linux
    `expected:I9` (+2 fixture, +20 record mỗi nền — Win64 **1 204 / 14 250 / 0**, Linux **1 220 /
    14 432 / 0**); `o0_audit` CHECK OK (blocks 2 161 = selfhost 2 085 + std 76, logical 50 933,
    unsafe_lines 21 379, coverage 58,03 %); `audit_unsafe` `sites=449 files=1220 failed=438
    diagnostics=438 errors=0 crashed=0 A=426 B1=37 B2=0 C1=0 C2=0`; `i8`/`o4`/`o2` PASS.
  - **`Z2.1` — 5 nhóm lỗi lifetime từ kiểm toán độc lập `Z2`** (Gemini/Antigravity, chưa bump):
    (1) `check_return` local che tham số reference vẫn trả con trỏ stack — local phân loại trước
    tham số, local ref gắn `sc_ext_` được phép escape; (2) member/phần tử của lời gọi tạm
    (`make().x`) bind/return lọt — `place_is_temp` loại khỏi place, `check_return` chain/ternary
    tổng hợp lifetime kind 5, message mới `returning a reference to a temporary value (dangling
    reference)`; (3) FP `return s.p[0]` qua field con trỏ của struct by-value — walk dừng ở base
    `ptr_depth > 0`; (4) FP trả tham số ref qua biến local ref (`int32& r = x; return r;`) —
    `st_decl` gọi `place_is_external` + `mark_local_ext`; (5) ternary trả local/tham số by-value
    (`c ? x : y`) bị từ chối ở MIR (`synth_ret_danger` đệ quy nhánh). Side-table `sc_ext_` theo
    scope cạnh `sc_*` (alloc/resize/zero trong `declare`). Fixture pin
    `mir/lifetime/z21_lifetime_gaps.vyn` (âm+dương, 10 record); golden Win64/Linux `expected:I9`
    (+1 fixture, +11 check mỗi nền — Win64 **1 205 / 14 261 / 0**, Linux **1 221 / 14 443 / 0**);
    bootstrap Win64 `1618A27A…` (38 946 816 B) / Linux `709C00F5…` (1 412 544 B) PASS;
    `o0_audit` CHECK OK (blocks 2 177 = selfhost 2 101 + std 76, logical 51 167, unsafe_lines
    21 472, coverage 58,04 %); `audit_unsafe` `sites=450 files=1221 failed=439 diagnostics=439
    errors=0 crashed=0 A=427 B1=37 B2=0 C1=0 C2=0`; `i8`/`o4`/`o2`/`z2_audit` (96 pass / 0 fail /
    9 gap) PASS.
  - **`Z2.2` — borrow/alias từ kiểm toán độc lập `Z2`** (Gemini/Antigravity, chưa bump): (1)
    `ex_assign` đi theo `place_root_var` → gán member/phần tử của biến đang bị borrow bị reject
    (`cannot assign to 'p' — it is mutably borrowed`); (2) call-site check tham số ref trong
    `ex_call`: từng arg ref (`check_call_borrow_l`, trừ active ref = reborrow) và từng cặp
    ref có một bên mutable (`check_call_alias_l` + `place_same`/`expr_same`/`canon_root_l`) →
    `cannot pass 'x' as multiple references when at least one is mutable`, `cannot pass 'x' by
    mutable reference — it is already borrowed mutably`; method non-const nhận `this` mutable
    nên `p.bump()` khi `p` đang bị borrow cũng bị chặn; check chạy cả trong `unsafe` (audit B1
    khi `unverified`); quy tắc mut-vs-shared tại call site: mutable arg được phép khi chỉ có
    const ref sống (tương thích `248_std_unique_ptr.vyn`); (3) cast/deref không rửa alias:
    `check_return` chỉ bóc cast kind 19 khi `isref != 0`; `check_ref_binding` chỉ nhận place
    (nên `&x` vào `int32*&` bị từ chối); `st_decl` nhánh `ik == 8 || 12 || 13 || 19` dùng
    `place_root_var` + `check_bind_strict_l` cho ik 8/19; `place_is_temp` bóc cast 19; (4)
    `move(r)` trên tham chiếu tiêu thụ handle tham chiếu `r` (`r` moved-out, `x` vẫn hợp lệ);
    (5) user-defined `move` shadow builtin (HIR `count_fns("move") == 0 && find_template("move") < 0`,
    MIR `is_move` kiểm `find_hfn_l(sval_l, an) < 0`); (6) destructor compiler-sinh không phải call
    site: bỏ qua call-site borrow/alias check + `scan_expr_uses` không kéo last-use tới call
    destructor (sửa hồi quy 236/237/238/248/249); (7) không báo trùng khi call-site đã báo lỗi
    (bind kết quả call trả ref không báo lại; `i04`/`i9_borrow_graph` 1 lỗi `7:19`). Fixture
    pin `mir/lifetime/z22_borrow_gaps.vyn` (âm+dương) + đổi `hir/move/30_builtin_beats_user_function.vyn`;
    golden Win64/Linux `expected:I9` (3 fixture re-bless — Win64 1 206 / 14 272 / 0, Linux 1 222 / 14 454 / 0);
    bootstrap Win64 `9E2036E8…` (38 958 080 B) / Linux `23B7713D…` (1 421 224 B) PASS;
    `o0_audit` rebaseline CHECK OK (blocks 2 207 = selfhost 2 131 + std 76, logical 51 580,
    unsafe_lines 21 582, coverage 58,16 %); `audit_unsafe` `sites=457 files=1222 failed=439
    diagnostics=439 errors=0 crashed=0 A=428 B1=43 B2=0 C1=0 C2=0`; `z2_audit` 96 pass / 0 fail /
    9 gap; `i8`/`o4`/`o2` PASS. Low14/Low15 kiểm toán độc lập ghi `Y1`.
  - **`Z2.3` — const/rvalue ref binding từ kiểm toán độc lập `Z2`** (Gemini/Antigravity, chưa
    bump): (1) mut ref không bind const place — `int32& r = x;` với `x` const local/p.tử mảng
    const/member const/tham số `const T&`, và `set(c)` (`const int32 c`) → `check_const_bind_l`
    (`cannot bind a mutable reference to a const value`, audit B1 `mutable reference bound to a
    const value`); (2) tham số `T&` non-const không nhận rvalue — `set(1)`, `take(make_p().x)`,
    `p.bump_by(1)`, `int32& r = get(1);` → `expr_is_rvalue_arg_l` + `check_rvalue_ref_l`
    (`cannot bind a temporary value to a non-const reference`, audit B1 `mutable reference bound
    to a temporary value`); receiver `this` miễn luật rvalue (`make_p().bump()` hợp lệ) nhưng
    vẫn kiểm const; `st_decl` kiểm bind mut ref vào place const; (3) overload resolution ở MIR:
    `rank_hfn_call_l` + `find_hfn_l(name, an, argstart)` xếp hạng cùng tên+arity theo
    const/ref/ptr/array/base như HIR `rank_overload` để chọn đúng `f(int32&)`/`f(const int32&)`.
    Fixture pin `mir/lifetime/z23_const_rvalue_ref.vyn` (8 ca âm + dương); manifest
    `g03_call_ref_rvalue_err/hir` đổi gap → `err` (`5:19`); golden Win64/Linux `expected:I9`
    (+1 fixture, +10 record — Win64 **1 207 / 14 283 / 0**, Linux **1 223 / 14 465 / 0**);
    bootstrap Win64 `35CEDE1A…` (38 960 640 B) / Linux `58C91B7C…` (1 425 576 B) PASS;
    `o0_audit` rebaseline CHECK OK (blocks 2 214 = selfhost 2 138 + std 76, logical 51 759,
    unsafe_lines 21 619, coverage 58,23 %); `audit_unsafe` `sites=457 files=1223 failed=440
    diagnostics=440 errors=0 crashed=0 A=428 B1=43 B2=0 C1=0 C2=0`; `z2_audit` 97 pass / 0 fail /
    8 gap; `i8`/`o4`/`o2` PASS.
  - **`Z2.4` — runner/manifest/tài liệu kiểm toán độc lập `Z2`** (Gemini/Antigravity, chưa bump):
    (1) `selfhost/z2_audit.ps1` siết theo Med13 — fail trước khi chạy nếu manifest trùng `id`
    hoặc trùng `(file, mode)`; `expect=err` so `file` trong chẩn đoán với đúng fixture của dòng
    (relative hoặc absolute), fail khi có warning hoặc dòng lỗi/crash không khớp
    `file:line:col: error: msg` (mode `c`: mọi dòng non-diagnostic fail; `hir`/`mir`/`llvm`:
    cho phép dump in trước lỗi, chỉ fail dòng trông như error/crash); `expect_detail` tách bằng
    `;;` để regex dùng được alternation `|`; mode `c`: `ok` yêu cầu file object tồn tại và
    size > 0, `err` yêu cầu không tạo object; (2) manifest — 31 dòng `ok` hir/mir/llvm pin toàn
    bộ output (`\A...\z`), 4 dòng `c` kiểm bằng object, id `a04/llvm`/`b09/llvm`/`n01/llvm` đổi
    thành `a04_raw_ops_unsafe_ok/llvm`/`b09_member_ref_bind_ok/llvm`/`n01_bounds_unsafe_llvm_ok/llvm`,
    `p02_unclosed_brace/hir` → `gap` `exit=1` (Y1 EOF 0:0), note `c03`/`c04` ghi đúng nguyên
    nhân builtin `move` chỉ nhận identifier (rơi xuống ordinary lookup → `undeclared identifier
    'move'`), note `c` ok ghi "non-empty object file"; (3) Low17 — bỏ dòng `- **Tài liệu**:`
    trùng trong `CHANGELOG.md` (I7) + sửa backtick lỗi ở gate `Z2.2`; `spec/ownership.md` §3.5
    nêu `I9-fix` tham số by-value root IdentRef đi nhánh `ek == 6` và ghi FP `s.p[0]` nhận nhờ
    dừng chuỗi khi base `ptr_depth > 0`. Kết quả `z2_audit` **105 dòng / 96 pass / 0 fail /
    9 gap** (8 gap + `p02`); không đổi compiler/golden/bootstrap.
  - **Kiểm toán độc lập vòng 2 (2026-12-30, Luna/Codex + Gemini/Antigravity, read-only)**:
    xác nhận **8 lỗi** (6 compiler + 1 doc runner + 1 manifest) → giao `Z2.5`/`Z2.6`; **không tính**
    2 mục không phải lỗi: mutable call khi chỉ còn `const T&` sống là luật Z2.2 có chủ đích
    (`spec/ownership.md` §3.5, corpus `248_std_unique_ptr.vyn`), và `n01` không chạy runtime chỉ
    là giới hạn test tĩnh (pin LLVM đã kiểm `icmp uge` + `__vyn_panic` trong `unsafe_write`).
  - **`Z2.5` — sửa 6 lỗi compiler từ kiểm toán độc lập vòng 2** (0.7.5, chưa bump): (1)
    `check_return`/HIR không kiểm const — `int32& f(const int32& p) { return p; }` và
    `int32& f(const P& p) { return p.x; }` exit 0 ở `--hir`/`--mir`/`--llvm`/`-c` → từ chối
    const-drop khi trả `T&` ở cả HIR + MIR, chẩn đoán sạch ngay frontend/MIR; (2) `place_same`
    so khớp đúng kind nên bỏ lọt alias cha/con `g(p, p.x)`, `g(p.x, p)`, `p.m(p.x)`,
    `g(p.q, p.q.z)` → phát hiện overlap parent/child khi ít nhất một bên mutable, kể cả trong
    `unsafe`; (3) `place_root_var` dừng ở biến con trỏ nên `int32& a = x; unsafe { int32* p =
    &x; int32& b = *p; }` lọt B1 (hai ref mutable tới `x`) → truy pointee/storage gốc hoặc
    strict-check mọi borrow sống của pointee, đúng luật “cast/deref không rửa alias” §3.5; (4)
    cast trong ternary (`return c ? (int32&)x : y;`) lọt MIR rồi `--llvm` mới báo
    `expression is not assignable` và in `ret ptr null` → bóc cast trong
    `synth_ret_danger`/`check_return` (nhánh ternary + top-level) để từ chối ở MIR; (5)
    `expr_is_rvalue_arg_l` bóc cast `(int32&)x` thành place nên `set((int32&)x)` /
    `set((int32&)const_param)` lọt và LLVM ghi vào temp bị vứt → coi cast tạo ref tạm là
    rvalue/không phải place, hoặc từ chối cast strip const/rvalue cho tham số `T&` non-const;
    (6) `st_decl` chỉ đọc `is_const` ở node ngoài nên `const int32 x = 1; unsafe { int32& r =
    (int32&)x; }` lọt MIR rồi `--llvm` in `store ptr null` + lỗi → kiểm const sau khi bóc
    cast/place, từ chối ở MIR. Không đổi luật mut-vs-shared tại call site (Z2.2, đã ghi §3.5 và
    pin bởi corpus `248_std_unique_ptr.vyn`); không mở lại Low14/Low15 hay gap `Y1`. Fixture
    pin mới (golden `selfhost/corpus/mir/lifetime/z25_audit_round2.vyn` + fixture
    `selfhost/z2/z25_*` trong manifest, gồm ca dương hồi quy), re-bless `expected:I9`, cập nhật
    `spec/ownership.md` §3.5 + mục "Sửa lỗi" `CHANGELOG.md`, gate `z2_audit`/golden
    Win64+Linux/bootstrap, commit riêng `Z2.5: ...`.
  - **`Z2.6` — dọn manifest/tài liệu kiểm toán sau vòng 2** (0.7.5, chưa bump): (1)
    `selfhost/I_NOTES.md` mục Z2 vẫn ghi `||`-separated và “warnings ignored” — cập nhật đúng
    runner Z2.4 (`;;`, fail warning, kiểm object mode `c`); (2) header
    `selfhost/z2/manifest.txt:4` ghi `c ok/err detail empty` trong khi các dòng `c ... err` có
    `expect_detail` — sửa thành `c ok detail empty (object checked); c err giữ
    line:col:regex`; (3) đổi id `g03_call_ref_rvalue_gap/hir` →
    `g03_call_ref_rvalue_err/hir` (giữ nguyên tên fixture `g03_call_ref_rvalue_gap.vyn`; rà mọi
    tham chiếu id) cho khớp `expect=err`. Không đổi compiler/golden/bootstrap; gate `z2_audit`
    vẫn PASS; commit riêng `Z2.6: ...`.
  - **`Z2.7` — sửa 8 finding kiểm toán độc lập vòng 3** (0.7.5, chưa bump): Gemini/Antigravity
    xác nhận 7 lỗi soundness + 1 false positive (đã tự tái hiện bằng driver chính thức):
    (1) `place_overlap_l(e1,e2,0)` không truy origin pointee → `f(x,*p)`, `f(p[0],*p)`,
    `g(s,ps->x)`, `g(p.q,p.q.z)` lọt; (2) receiver `pp->m` không resolve pointee →
    `pp->m(s)`, `pq->n(p.q.z)`, `pq->n(pq2->q.z)` lọt; (3) `place_same` so kind chặt →
    `f(p[0],*p)` lọt; (4) `ptr_origin_root_l` ternary chỉ lấy nhánh non-zero đầu → alias nhánh
    sau lọt; (5) const dừng khi base `ptr_depth > 0` -> `*(int32*)s.p` / `((int32*)s.p)[0]`
    lọt const-return; (6) depth 64 → chuỗi 66 mắt lọt; (7) FP `pp->m(pp)` bị từ chối nhầm;
    (8) depth 32 → cast/ternary 33+ lọt const-drop. Sửa trong `mir_builder.vyn`
    (`origins_into`/`ptr_origins_l`/`place_origins_l`/`place_overlap_l`/`place_overlap_deref_l`,
    path chuẩn hoá root→leaf, `ptr_const_l`/`expr_const_l`, depth 256/128) + `hir_builder.vyn`
    (`hir_ptr_const`/`hir_expr_const` depth 128); fixture pin corpus `z27_audit_round3.vyn`
    (chỉ lỗi MIR để MIR thực sự chạy) + 9 fixture `selfhost/z2/z27_*`; manifest 165 dòng
    (161 rows); golden Win64 **1 209 / 14 305 / 0**, Linux **1 225 / 14 487 / 0**; bootstrap
    Win64 `A593D0A0…` / Linux `D9F7AA86…`; commit riêng `Z2.7: ...`.
  - **`Z2.8` — sửa 8 finding kiểm toán độc lập vòng 4 + 3 nhóm false positive phụ** (0.7.5,
    chưa bump): Gemini/Antigravity xác nhận 8 lỗi soundness + 3 nhóm FP phụ (đã tự tái hiện
    bằng driver chính thức): (1) place qua con trỏ đôi `**pp` không quy về root biến được trỏ
    (`g(x, **pp)`, `int32& b = **pp`, `(*pp)->m(s)` lọt); (2) tham chiếu đa origin không
    nhả hết origin (`int32& ax = x` / `ay = y` sau `int32& b = *p`); (3) origin base offset
    + receiver ternary (`pp->mc(c ? s : t)`); (4) const qua place ternary (`gc(b, x)`/`gc(b,
    y)`); (5) `p[0]` khác path `*p`/`p->m`/`(*p).m`; (6) ternary 17 root bị cắt;
    (7) chuỗi 65 cast trả local lọt dangling; (8) const pointee xuyên cast/số học con trỏ
    lọt; FP: `release_early` nhả cả nhóm, receiver tự truyền con trỏ `pp->p(pp)` /
    `h.p->p(h.p)`. Sửa trong `mir_builder.vyn` (`path_add_canon_roots_l`/
    `check_call_borrow_roots_l`/`bind_ref_source_l`, `release_early`, `origins_var_l`/
    `origins_into`, `mconst_c`, `place_path_l`, `place_overlap_deref_l`, `path_overlap_l`
    + layout roots/steps/overflow, iterative `ptr_const_l`/`expr_const_l` + `cs_pstk_`/
    `cs_stk_`, guard 4096/1024, `ex_call` receiver pair skip) + `hir_builder.vyn`
    (`hir_ptr_const`/`hir_expr_const` iterative `he_stk_`/`hp_stk_`); fixture pin corpus
    `z28_audit_round4.vyn` (11 chẩn đoán MIR + ca dương) + 7 fixture `selfhost/z2/z28_*`;
    manifest 180 dòng (176 rows); golden Win64 **1 210 / 14 316 / 0**, Linux **1 226 / 14 498 /
    0**; bootstrap Win64 `4D95A7C7…` / Linux `713418E6…`; commit riêng `Z2.8: ...`.
  - **`Z2.9` — sửa 12 finding kiểm toán độc lập vòng 5** (0.7.5, chưa bump): Gemini/Antigravity vòng 5 xác nhận 12 finding (10 lỗi soundness + 1 crash-risk + 1 false positive; f09 không tái hiện, không sửa), đã tự tái hiện bằng driver chính thức: (1) `release_early` quét ngược qua `ars_` nhả nhầm outer ref bị shadow; (2) `skip_pair` bỏ kiểm alias cho field tự trỏ `s.self->p(s.self)`; (3) `origins_add_l` cắt im lặng origin thứ 65 của ternary (`p[386]` không bật); (4) reborrow `const int32& r = r` lồng nhau bùng nổ O(4^N); (5) helper đa origin khớp theo tên nên dính outer ref bị shadow (FP); (6) `origins_into`/`place_root_var_core` bỏ qua số học con trỏ `+`/`-`; (7) `ptr_const_l`/`hir_ptr_const` không unwrap deref/index nên const mất qua `*(int32**)pp`/`((int32**)pp)[0]`; (8) `origins_var_l` bỏ sót `*pp = &y` và fail-open khi `p = &y`; (10) `this` không là origin (bind ref/assign member/bind `S& r = this`); (11) compound assignment/`++` thiếu kiểm const/UAM/borrow theo place + `in_assign_lhs_` set nhầm cho compound; (12) `check_return`/`synth_ret_danger` bỏ literal/ternary value/call by-value và `st_exprstmt` không cập nhật lifetime cho store qua `*pp`/`s.p`. Sửa trong `mir_builder.vyn` (`release_early` scope/binding, `ex_call` `skip_pair` theo receiver là con trỏ, `origins_add_l` overflow, `bind_ref_source_l`/`path_add_canon_roots_l`/`check_call_borrow_roots_l` innermost, `this_name_`/`var_orig_`, `origins_into`/`place_root_var_core` ptr arith + `this`, `origins_var_l` direct/indirect, `ptr_const_l`/`expr_const_l` deref/index, `ex_unary`/`ex_assign`/`st_exprstmt`, `synth_ret_danger`/`check_return`) + `hir_builder.vyn` (`hir_ptr_const`/`hir_expr_const` deref/index, `build_unary`/`build_assign` const compound/inc, `plain0` cho `in_assign_lhs_`); fixture pin corpus `z29_audit_round5.vyn` (24 chẩn đoán MIR + ca dương) + 13 fixture `selfhost/z2/z29_*`; manifest 206 dòng (202 rows); golden Win64 **1 211 / 14 327 / 0**, Linux **1 227 / 14 509 / 0**; bootstrap Win64 `6F9C572A…` / Linux `7648036C…`; commit riêng `Z2.9: ...`.
  Sau 0.7.5 `unsafe` chỉ còn raw operations (A); hết nợ an toàn bộ nhớ có tên.

  **Quy tắc fix trong 0.7.5 (đã chốt 2026-12-28)**:
  - Fix thuộc chủ đề an toàn bộ nhớ (phát sinh khi làm `I7`/`I9`/`I10`, hoặc lỗ an toàn bộ nhớ
    lộ ra nhờ chúng): gộp 0.7.5, commit riêng `I9-fix:`/`I10-fix:`/`I7-fix:`/`Z2.x:`, có fixture pin +
    golden `expected:I9`/`I10`/`I7`, ghi mục "Sửa lỗi" trong `CHANGELOG.md`.
  - Fix ngoài chủ đề (ABI, parser, std, perf, tooling…): **không** đưa vào 0.7.5; pin fixture
    và ghi danh sách trong "Hàng đợi fix" dưới đây, để `Y1` (nay 0.7.9, đầu 2027) hoặc bản sau.
  - Fix chạm semantics/ABI lớn hoặc đổi thiết kế: quyết định phạm vi — hoãn khỏi 0.7.5 hoặc
    công khai changelog breaking; không âm thầm kéo dài.
  - Bug nghiêm trọng chặn user (crash, sai codegen rõ ràng): được sửa ngay trong 0.7.5 nhưng
    ghi rõ lý do trong `PLAN.md` + `CHANGELOG.md`.
  - Ngân sách: hôm nay 2026-12-28; nếu sát cuối năm mà `I9` chưa xong thì không ép tag 0.7.5 chỉ
    để "kịp 2026" — thà phát hành đầu 2027 còn hơn gộp fix chưa chín.
  - Trước khi tag 0.7.5: rà changelog có mục "Sửa lỗi" riêng; mọi fix có fixture/golden; không
    sửa im lặng.

  **Hàng đợi fix `Y1` (ngoài chủ đề 0.7.5, không sửa trong 0.7.5)**:
  - Gap từ `Z2` (fixture `selfhost/z2/g*`, `t05`/`t07`; audit `-Driver` báo `GAP`):
    - `g01_bool_to_int`: `return true;` trong hàm `int32` được nhận (implicit `bool -> int32`).
    - `g02_float_to_int`: `return 1.5;` được nhận (float literal cắt thành `int32`).
    - `g04_move_loop_backedge`: `move(x)` trong `while` không theo dõi move xuyên backedge
      (`int32 y = x;` vòng sau dùng biến đã move vẫn được nhận).
    - `g05_ref_field`: `struct S { int32& r; }; s.r = x;` được nhận; LLVM sinh
      `store i32 ..., ptr %tmp.0` sai (field tham chiếu cần thiết kế layout/ABI).
    - `g06_div_zero`: `1 / 0` hằng không bị chẩn đoán.
    - `g07_array_field`: `struct S { int32 a[3]; };` bị parser từ chối (`expected ';' after
      field declaration`) — cú pháp/layout field mảng.
    - `t05_break_outside_loop` / `t07_continue_outside_loop`: `break`/`continue` ngoài vòng lặp
      được nhận, codegen ra hàm rỗng `ret void` (cần báo lỗi parser/semantics).
    - Lỗi parser EOF báo vị trí `0:0` (`selfhost/z2/p02_unclosed_brace.vyn`: `0:0: expected '}'
      to close block`) — nên báo dòng/cột cuối file (`p02_unclosed_brace/hir` ghi `gap` `exit=1`
      từ `Z2.4`).
  - Kiểm toán độc lập `Z2` (Low, ngoài chủ đề hoặc sửa rộng): whole-root borrowing từ chối
    nhầm hai borrow tới field/phần tử rời nhau của cùng biến (Low14 — cần place-based tracking);
    HIR abort che chẩn đoán borrow của MIR (Low15 — lỗi hiển thị ở tầng HIR thay vì MIR).
  - `selfhost/o5_borrow.ps1` (tooling, lỗi thời từ 0.7.2/0.7.4 — phát hiện khi chạy cổng
    nhánh `I9`): (a) kiểm tra positive const-overload còn đòi mangle kiểu 0.7.0
    `?get@Box@@YAAVAAV@Z` trong khi từ `I11` (0.7.2) mangle MSVC chuẩn là
    `?get@Box@@QEAAAEAHXZ` / `?get@Box@@QEBAAEBHXZ` (tái hiện cả trên seed 0.7.4);
    (b) vòng R-ref không loại fixture âm `selfhost/i8/` (thêm ở 0.7.4, cố tình bị từ
    chối) nên đếm chúng vào refused; R-ref cần `-VymDir` gộp selfhost + std. Mọi kiểm tra
    thuộc phạm vi `I9` của cổng đều PASS.

  **Hàng đợi sau 0.7.5**: **`V1`** (tài liệu + docs site, **trước `0.7.6`**, không bump version) → `0.7.6` = `W1` (static LLVM Linux), `0.7.7` = `W2` (giảm phụ thuộc
  linker), `0.7.8` = `W3` (emitter trực tiếp trong bộ nhớ) — hướng B, §6 dưới; `0.7.9` = `Y1`
  (dự phòng sửa lỗi tồn đọng, chỉ mở nếu có); `B0`–`B3` ở 0.7.10–0.7.13 (hoặc 0.7.9–0.7.12
  nếu không mở `Y1`); `B0` trước `B1`/`B2`.

  **Quy tắc `-fix` chung (chốt 2026-12-31, áp dụng từ 0.7.6 trở đi)**: khi làm **bất kỳ** kế
  hoạch/gói nào, nếu phát hiện lỗi thì **sửa ngay và commit ngay lập tức** với **cùng mã mục
  đang làm + `-fix`** (ví dụ `W1-fix`, `W3-fix`, `Z2.9-fix`); commit tách riêng, kèm fixture pin
  + golden/changelog theo §1.0/§7. Không gộp lỗi đã biết sang gói sau; ngoại lệ duy nhất là fix
  chạm semantics/ABI lớn hoặc đổi thiết kế — phải ghi rõ quyết định vào `PLAN.md`/`CHANGELOG.md`.

### Trước 0.7.6 — V1: Tài liệu + docs site (không bump version; chốt 2026-12-31)

**Vị trí**: làm **trước `W1`**, **không bump version compiler** — `0.7.5` vẫn là version trong
code/seed cho tới khi `W1` bump `0.7.6`. Đây là gói tài liệu + website, không đổi ngôn ngữ,
compiler, ABI hay golden.

**Phạm vi**:
1. **Viết lại trang chuẩn về an toàn OOP** (`docs/Ownership/OOP_Safety.md`) và liên kết từ
   `Ownership_Model.md`, `Structs_and_Classes.md`, `Borrowing_and_Lifetimes.md`,
   `Unsafe_vs_Unverified.md`: một owner, nhiều view; upcast `Derived& → Base&` chỉ đổi view,
   không chuyển ownership; `this` là borrow (`const`/non-`const`); virtual dispatch không kéo
   dài lifetime; downcast/`dynamic_cast`/`as`/`is`; `unsafe` và `unverified`; bảng C++/Java/Rust
   dễ hiểu nhầm + “diagnostic → nguyên nhân → cách sửa” từ chẩn đoán thật.
2. **Sửa drift tài liệu**: trạng thái `0.7.5` đã phát hành (không còn “in progress/not bumped”),
   `import c`/`import cpp` mô tả đúng hiện trạng (header local được biên dịch + link, khai báo
   vẫn phải viết tay; chưa có parser header/`cpp::` namespace), sửa typo thư mục
   `Languag_ Fundamentals` → `Language_Fundamentals`, bỏ link tuyệt đối `file:///d:/...`, link
   ra ngoài `docs/` dùng URL GitHub.
3. **Docs site** dựng **từ chính `docs/`** bằng **VitePress** (không copy nội dung sang nguồn
   khác): `base: '/docs/'`, sidebar/nav/tìm kiếm local, trang chủ docs (không landing page),
   URL đích `https://vynlang.github.io/docs/`.
4. **Kiểm chứng**: build site + kiểm link nội bộ (script `docs:check`), kiểm asset/trang đích
   dùng prefix `/docs/`, workflow CI build/check docs; không chạy lại golden/bootstrap compiler.

**Đích publish**: `https://vynlang.github.io/docs/`. Ngày 2026-12-31 kiểm tra công khai thì hai
repo đích chưa tồn tại; **2027-01-01** `vynlang/docs` và `vynlang/vynlang.github.io` đã được tạo.
Pages bật cho `vynlang/docs` (`build_type=workflow`, URL `https://vynlang.github.io/docs/`);
workflow `.github/workflows/pages.yml` trong repo đó checkout `vynlang/vyn` `main`, chạy
`npm ci` + `docs:build` + `docs:check` rồi deploy artifact Pages (trigger push `main`, schedule
hằng ngày, `workflow_dispatch`). Run `53006932940` **success**; site live trả 200 cho `/docs/`,
`Ownership/OOP_Safety.html`, `/docs/icon.svg`. `vynlang/vynlang.github.io` mới chỉ có `LICENSE`,
không thay đổi; giữ `base: '/docs/'`.

- **Nghiệm thu**: trang OOP safety + liên kết chéo đầy đủ; không còn drift/typo/link `file:///`
  đã liệt kê; `docs:build` PASS (36 trang HTML), `docs:check` PASS (35 file markdown, 52 link nội
  bộ, asset/trang dùng `/docs/`); workflow `.github/workflows/docs.yml` build + check + upload
  artifact đã thêm; deploy qua workflow `pages.yml` của `vynlang/docs` (run `53006932940` success,
  site live trả 200); `PLAN.md`
  giữ CRLF; không bump version/tag/seed/golden.
- **Không làm**: không landing page, không chép nội dung docs ra nguồn thứ hai, không đổi
  compiler/ABI/golden, không bump `0.7.6`, không tạo tag/release mới.
### 0.7.6–0.7.8 — Hướng B: nhúng LLVM + emitter trực tiếp trong bộ nhớ (mã `W1`–`W3`, chốt 2026-12-31; `W1` ✅ 0.7.6, `W2` ✅ 0.7.7, `W3` 📋 chờ mở)

**Lý do**: sau 0.7.5, compiler đã dùng LLVM C API trong cùng tiến trình (`LLVMRunPasses` cho
`default<O2>`, `LLVMTargetMachineEmitToFile`), nhưng còn hai điểm phân phối/hiệu năng:
(1) **Win64** link static LLVM (`vyn.exe` 38 970 880 B, zip 17,85 MB) trong khi **Linux** chỉ link
động `libLLVM.so.21.1` (`vyn` 1 439 512 B, tar 666 149 B) → máy Linux không có đúng LLVM 21
không chạy được; (2) `selfhost/codegen/emitter.vyn` (466 KB) vẫn sinh **IR text** rồi
`LLVMParseIRInContext` parse lại trong bộ nhớ (`codegen.vyn`), tức một vòng text round-trip trên
mọi lần biên dịch. Hướng B (chọn 2026-12-31, **trước A `B0`–`B3`**) xử lý trực tiếp cả hai:
**static LLVM cho bản phát hành chính thức**, giảm phụ thuộc linker, rồi **phát IR trực tiếp vào
`LLVMModuleRef`** trong bộ nhớ. LLVM vẫn là backend mặc định; backend C11/VIB `B0`–`B3` để sau.

**Gói `W1` — static LLVM cho bản Linux release (0.7.6)**:
1. `selfhost/build.sh` link archive LLVM static (`llvm-config --link-static --libs x86 passes`
   hoặc LLVM build static; giữ nhánh shared/`--shared-mode` khi cần) — cùng cách `build.ps1`
   đang link static 38 lib trên Win64; **dynamic chỉ tuỳ chọn cho distro packaging** (rpath +
   `libLLVM.so` hệ thống), không phải mặc định phát hành.
2. Kiểm `ldd <vyn>` **không còn** `libLLVM.so*`; chạy `vyn --version` + bootstrap + golden Linux
   trên máy không cài LLVM cùng phiên bản (hoặc kiểm bằng `ldd` + env tối thiểu); Win64 giữ
   nguyên static hiện có.
3. Giảm kích thước: `strip`/`--gc-sections` (Linux), `/OPT:REF,ICF` nếu phù hợp (Win64); đo
   kích thước trước/sau vào `selfhost/I_NOTES.md`; đưa **license LLVM** (Apache-2.0 with LLVM
   exception) vào gói phát hành khi nhúng static.
4. Seed Linux refresh + bump `0.7.6`; giữ dynamic flag cho distro (không bắt buộc phát hành).

- **Kết quả `W1` (0.7.6, 2027-01-01)**: ✅ xong — `selfhost/build.sh` mặc định link static LLVM (`--link-static --libs x86 passes` + `--link-static --system-libs`) với `-no-pie -Wl,--gc-sections -Wl,--as-needed -Wl,-s`; `--llvm-shared` giữ nhánh shared (rpath, export `VYN_LLVM_SHARED=1`) cho distro; self-link `codegen.vyn` đọc `VYN_LLVM_SHARED` và dùng cùng thứ tự cờ; `ldd` chỉ còn `libm`/`libz`/`libzstd`/`libstdc++`/`libgcc_s`/`libc`/`ld-linux` (không `libLLVM.so*`, `libz3`, `libxml2`); Linux static stage1 == stage2 == self-link `CE44E141…` (42 903 808 B; trước strip 62 567 000 B; shared 0.7.5 1 439 512 B; nhánh `--llvm-shared` PASS 1 329 840 B); golden Linux **1 227 / 14 509 / 0**, Win64 **1 211 / 14 327 / 0**; `LICENSE-LLVM.txt` (Apache-2.0 with LLVM Exceptions) vào repo + cả 2 gói phát hành; seed Linux refresh `CE44E141…` + bump `0.7.6` (seed Win64 giữ nguyên `0330376B…`); `W1-fix` sửa `check_golden.sh` so hash runtime không phân biệt hoa/thường; `update_golden.ps1`/`.sh` nhận `W<n>`/`B<n>`/`-fix`; gói Linux tar.gz ~17,6 MB (0.7.5 shared: 666 149 B), Win64 zip ~17,9 MB (0.7.5: 17 849 606 B), đã kiểm compiler trong gói chạy độc lập (biên dịch + chạy hello). Chi tiết `selfhost/I_NOTES.md`, `CHANGELOG.md` mục 0.7.6.

**Gói `W2` — giảm phụ thuộc linker (0.7.7)**:
1. Driver/`--self-link`: ưu tiên `VYN_LINKER`; dò `lld-link`/`ld.lld` đi kèm hoặc linker hệ
   thống trước `clang++`; không còn cần `LLVM_ROOT\lib` khi static; `find_linker`/`Linker::link_text`
   không đòi `clang++` chỉ để link (trừ khi `import c`/`import cpp` cần compile header — ghi rõ
   trong tài liệu).
2. Ghi rõ giới hạn: static LLVM **không** bỏ yêu cầu linker/CRT hệ thống (Windows: MSVC
   CRT/SDK; Linux: libc/CRT) trừ khi đóng gói kèm `lld` + CRT; nếu có điều kiện thì thêm
   phương án phát hành kèm `lld` (hoặc tài liệu `VYN_LINKER` cho người dùng).
3. Kiểm lại `i11_binding` 4 toolchain, `o6a_abi` 87/87, `o6a_interop` 13/13, `o6b_m1`/`o6b_m3`,
   `check_repro`; thêm kiểm `VYN_LINKER` trỏ `lld`/`ld.lld` (nếu có trên máy) — golden giữ nguyên.

- **Kết quả `W2` (0.7.7, 2027-01-01)**: ✅ xong — Win64 `build.ps1 -SelfLink -Golden`
  **BOOTSTRAP PASS** (stage1 == stage2 == self-link `C0136942…`, 38 979 072 B,
  `vyn 0.7.7 (7f987ac4e6cb)`), golden Win64 **1 211 / 14 327 / 0**; Linux
  `build.sh --llvm-root /usr/lib/llvm-21 --self-link --golden` **BOOTSTRAP PASS**
  (stage1 == stage2 == self-link `9379B0FD…`, 42 920 192 B), golden Linux
  **1 227 / 14 509 / 0**; `check_linker.ps1` **PASS 3/3** (`lld-link`),
  `check_linker.sh` **PASS 3/3** (`ld.lld`); thiếu linker báo `cannot locate a
  linker (lld-link/ld.lld/clang++); set VYN_LINKER or add one to PATH`;
  `o6a_abi` **87/87** (`target=x86_64-pc-windows-msvc`), `o6a_interop`
  **13/13**, `o6b_m1` **PASS** (`constants=40 structs=11
  triple=x86_64-unknown-linux-gnu elf=ok win64_default=ok`), `o6b_m3` **PASS**
  (`layout_constants=62 structs=29 globals=61 thunks=3 mangle=17
  interop_lines=20`), `i11_binding` **PASS 4 toolchain** (win64-clang++,
  win64-msvc, linux-clang++, linux-g++), `check_repro.ps1` **REPRO PASS**
  (91 artifact: 46 object, 42 `.vym`, 3 executable; stage1 == stage2 ==
  self-link `C0136942…`, `GitHash 7f987ac4e6cb`); gói
  `vyn-0.7.7-linux-x64.tar.gz` (~17,7 MB) / `vyn-0.7.7-win64.zip` (~17,9 MB),
  mỗi gói 49 file kèm `LICENSE-LLVM.txt`, compiler trong gói chạy độc lập.

**Gói `W3` — emitter trực tiếp vào LLVM module trong bộ nhớ (0.7.8)**:
1. Chuyển `selfhost/codegen/emitter.vyn` từ sinh text sang **gọi LLVM C API trực tiếp**
   (`LLVMModuleCreateWithNameInContext`, `LLVMAddFunction`, `LLVMBuild*`, ...); đường compile
   thường (`-c`, `--self-link`, golden) **không còn** `LLVMPrintModuleToString` →
   `LLVMCreateMemoryBufferWithMemoryRangeCopy` → `LLVMParseIRInContext`; giữ đường
   `--llvm`/`-o .ll` byte-exact như 0.7.5 nếu giữ nhánh text (khuyến nghị, không re-bless) —
   hoặc nếu in module trực tiếp làm đổi format thì **re-bless có kiểm soát**, chỉ fixture cụ
   thể, `-Reason W3` (mở rộng `update_golden.ps1` nhận `W<n>` và `W<n>-fix`, không `"*"`).
2. Kiểm đối chiếu: mọi fixture golden, `o6a_abi`/`o6a_interop`, `o6b_m1`/`o6b_m3`,
   `i11_binding`, `audit_unsafe`, `z2_audit`; object/exe cùng hành vi (byte có thể đổi — ghi rõ
   trong changelog).
3. Đo và ghi `selfhost/I_NOTES.md`: thời gian golden + biên dịch so với 0.7.5, kích thước
   object/exe; cập nhật changelog/docs.

- **Nghiệm thu**: 0.7.6 Linux `ldd` không `libLLVM.so` + package chạy độc lập; 0.7.7 link bằng
  lld/`VYN_LINKER` (hoặc ghi rõ yêu cầu linker) với 4 toolchain/ABI/interop PASS; 0.7.8 golden
  Win64/Linux xanh không round-trip text trên đường compile, `--llvm` byte-exact hoặc re-bless
  `-Reason W3` có kiểm soát, thời gian biên dịch không tệ hơn baseline; mỗi bản bump + seed.
- **Không làm**: không đổi parser/HIR/MIR/ABI/layout; không đổi semantics/`rt.*`; không xoá
  đường `--llvm`/`-o .ll`; không sửa fixture đại trà; không thêm target kiến trúc khác; không ép
  người dùng cài LLVM; không mở `B0`–`B3` trước khi `W1`–`W3` xong (trừ khi user chốt lại);
  không phát hành dynamic làm mặc định.
- **Rủi ro / điều kiện**: cần archive LLVM static trên Linux (bản cài Ubuntu có thể chỉ có
  `libLLVM.so`; dùng `llvm-config --link-static` hoặc toolchain LLVM static; nhánh LLVM-21
  tarball có thể cần lld/ThinLTO — kiểm trước); static làm tăng kích thước tar Linux (chấp nhận,
  cỡ Win64 ~17 MB); W3 là đợt sửa lớn `emitter.vyn` (466 KB) — nên làm theo bước nhỏ
  (emitter trực tiếp song song + cờ thử nghiệm/đối chiếu từng phần trước khi chuyển mặc định),
  giữ text emitter cho `--llvm`; mọi lỗi phát hiện khi làm `W1`–`W3` theo quy tắc `-fix` (P10).

### Nhánh ngôn ngữ/an toàn

- **I8 — provenance đầy đủ + `--warn-unverified-escape`** (0.7.4): ✅ **đã xong** (`dbf41cf` + phát hành 0.7.4): side-table theo whitelist
  (`spec/ownership.md` §7.6), thêm summary callee, note dataflow; kiểm chứng bật/tắt flag
  không đổi semantics.
- **I9 — `mutable_depth` → borrow graph** (0.7.5, đầu tiên): ✅ **đã xong** (chưa bump):
  side-table `bg_root_`/`bg_mut_`/`bg_parent_`/`bg_scope_`/`bg_live_` + `ar_node_` trong
  `MirBuilder`; `check_borrow_p` (shared/mutable xung đột mọi scope, reborrow chỉ khi mọi node
  mutable live là parent/ancestor, mutable độc lập chỉ khi scope ngoài, call trả ref trên biến
  thường đi `check_borrow_p`); `release_active_ref` theo node; trace/audit dẫn xuất; fixture
  `i4_nested_mutable_pin.vyn` đổi kỳ vọng + `i9_borrow_graph.vyn` mới; `o2_*/`o3_*/`h10_H19_*`
  chỉnh cho luật mới; golden Win64 **1 199 fixture / 14 195 check / 0 lỗi**, Linux **1 215 /
  14 377 / 0**; `o0_audit` rebaseline blocks 2 147 (selfhost 2 071 + std 76), coverage 58,01 %.
- **I10 — C2** (0.7.5, thứ hai): ✅ **đã xong** (chưa bump): `emitter.vyn` `emit_bounds_check`
  luôn phát bounds check cho array tĩnh (bỏ nhánh `cur_in_unsafe_ != 0` + site `C2`; xoá field
  `cur_in_unsafe_` và ba chỗ gán); fixture `i4_c2_bounds_pin.vyn` (cả `safe_read` lẫn
  `unsafe_write` có `icmp`+`__vyn_panic`), `26_array_unsafe.vyn` (panic runtime `index out of
  bounds (line 4)`; exit -1073740791 Win64 / 134 Linux), `mir/cfg/05_assign_array_element.vyn`
  (chỉ LLVM đổi; object `-c` 335 B và C/HIR/MIR không đổi, fixture `#pragma vyn cnumber` có
  `unsafe` bọc cả mảng + ghi chỉ số);
  golden Win64 **1 199 fixture / 14 195 check / 0 lỗi**, Linux **1 215 / 14 377 / 0**;
  `audit_unsafe.ps1` corpus `sites=443 files=1215 failed=435 diagnostics=435 errors=0
  crashed=0 A=426 B1=31 B2=0 C1=0 C2=0` (C2 đóng, -5 site); `o0_audit` blocks 2 147 không đổi,
  logical 50 725, coverage 58,00 %; bootstrap Win64 `3046F437…` (I10 cần 2 vòng: seed 0.7.4 ->
  stage1 mang luật C2 cũ -> stage0 vòng 2 -> fixpoint) / Linux `4DB6A9E2…` PASS.
- **I7 — `unverified fn`** (0.7.5, trước `Z2`): ✅ **đã xong** (chưa bump): parser desugar
  `unverified fn` / `unverified <type>` / `export unverified` / method/ctor/dtor/operator/
  virtual trong struct thành `block { unverified { body } }` (AST compound kind 1 bọc stmt
  `unverified` kind 18; outer block giữ root thân hàm là block — bug đầu tiên làm HIR/MIR chỉ
  thấy block rỗng đã sửa), HIR kind 15 / MIR `st_unverified`, `AFunction` 272 B không đổi;
  message local fn mới; fixture `i7_unverified_fn.vyn`, `i7_unverified_fn_no_a.vyn`,
  `parser/err/i7_unverified_fn_local.vyn` (+ `o3_unverified_fn.vyn` đổi golden); golden Win64
  **1 202 / 14 228 / 0**, Linux **1 218 / 14 410 / 0**; `audit_unsafe.ps1` corpus `sites=449
  files=1218 failed=437 diagnostics=437 errors=0 crashed=0 A=426 B1=37 B2=0 C1=0 C2=0`;
  `o0_audit` blocks 2 149 (selfhost 2 073 + std 76), logical 50 805, coverage 58,01 %;
  bootstrap Win64 `D9D90E8D…` / Linux `770EB18A…` PASS.
- **I9-fix + Z2** (0.7.5, sau `I7`): ✅ **đã xong** (chưa bump): `selfhost/z2/` 59 fixture +
  `selfhost/z2/manifest.txt` (6 cột TAB) + `selfhost/z2_audit.ps1` (`-Driver`/`-Root`/`-VymDir`,
  mode `hir`/`mir`/`llvm`/`c`, `ok`/`err`/`gap`): **105 dòng / 96 pass / 0 fail / 9 gap**.
  `I9-fix` sửa 4 lỗ trong `mir_builder.vyn`: `check_ref_binding` kind Member 13 (bỏ Ternary 10
  sai), `is_byval_param` + `check_return` (member/phần tử của local, tham số by-value), `ex_call`
  `move` gọi `check_assign_borrow`, `st_decl` nhánh Index/Member chạy borrow graph; fixture
  `mir/lifetime/i9fix_member_ref_bind.vyn` + `i9fix_lifetime_gaps.vyn`; golden Win64 **1 204 /
  14 250 / 0**, Linux **1 220 / 14 432 / 0** (`expected:I9`); `o0_audit` CHECK OK (blocks 2 161 =
  selfhost 2 085 + std 76, logical 50 933, unsafe_lines 21 379, coverage 58,03 %); `audit_unsafe`
  `sites=449 files=1220 failed=438 diagnostics=438 errors=0 crashed=0 A=426 B1=37 B2=0 C1=0 C2=0`;
  bootstrap Win64 `C09F36C9…` (38 944 256 B) / Linux `B8285D95…` (1 408 160 B) PASS. Gap còn lại
  (g01/g02/g04–g07, t05/t07, EOF 0:0; `g03` đóng ở `Z2.3`, `p02` là gap EOF) ghi hàng đợi `Y1` §6.
- **Z2.1** (0.7.5, sau `I9-fix` + `Z2`): ✅ **đã xong** (chưa bump): sửa 5 nhóm lỗi lifetime
  từ kiểm toán độc lập Gemini/Antigravity (`mir_builder.vyn`: `sc_ext_` + `local_ext`/
  `mark_local_ext`, `check_return` local trước tham số, `place_is_external`/`place_is_temp`/
  `synth_ret_danger` cho chain/ternary, message temp mới); fixture pin
  `mir/lifetime/z21_lifetime_gaps.vyn`; golden Win64 **1 205 / 14 261 / 0**, Linux **1 221 / 14 443
  / 0** (`expected:I9`); `o0_audit` CHECK OK (blocks 2 177 = selfhost 2 101 + std 76, logical
  51 167, unsafe_lines 21 472, coverage 58,04 %); `audit_unsafe` `sites=450 files=1221 failed=439
  diagnostics=439 errors=0 crashed=0 A=427 B1=37 B2=0 C1=0 C2=0`; `i8`/`o4`/`o2`/`z2_audit` PASS;
  bootstrap Win64 `1618A27A…` (38 946 816 B) / Linux `709C00F5…` (1 412 544 B). Các phát hiện
  còn lại của kiểm toán độc lập → `Z2.3` (const/rvalue ref), `Z2.4` (runner/manifest/docs).
- **Z2.2** (0.7.5, sau `Z2.1`): ✅ **đã xong** (chưa bump): sửa nhóm lỗi borrow/alias từ
  kiểm toán độc lập Gemini/Antigravity (`mir_builder.vyn`: `ex_assign` theo `place_root_var`;
  call-site check tham số ref `check_call_borrow_l`/`check_call_alias_l` + method non-const;
  `check_bind_strict_l` cho cast/deref; `move(r)` tiêu thụ handle tham chiếu; destructor
  compiler-sinh bỏ qua call-site check + NLL-lite không kéo last-use; quy tắc mut-vs-shared;
  không báo trùng; `hir_builder.vyn`: user-defined `move` shadow builtin); fixture pin
  `mir/lifetime/z22_borrow_gaps.vyn` + đổi `hir/move/30_builtin_beats_user_function.vyn`;
  golden Win64 **1 206 / 14 272 / 0**, Linux **1 222 / 14 454 / 0** (`expected:I9`, 3 fixture); `o0_audit`
  rebaseline CHECK OK (blocks 2 207 = selfhost 2 131 + std 76, logical 51 580, unsafe_lines
  21 582, coverage 58,16 %); `audit_unsafe` `sites=457 files=1222 failed=439 diagnostics=439
  errors=0 crashed=0 A=428 B1=43 B2=0 C1=0 C2=0`; `z2_audit` 96 pass / 0 fail / 9 gap;
  `i8`/`o4`/`o2` PASS; bootstrap Win64 `9E2036E8…` (38 958 080 B) / Linux `23B7713D…`
  (1 421 224 B). Low14/Low15 ghi `Y1` §6.
- **Z2.3** (0.7.5, sau `Z2.2`): ✅ **đã xong** (chưa bump): sửa nhóm lỗi const/rvalue ref từ
  kiểm toán độc lập Gemini/Antigravity (`mir_builder.vyn`: `expr_is_rvalue_arg_l`,
  `check_const_bind_l`, `check_rvalue_ref_l`, `ex_call` kiểm arg non-const ref, `st_decl` kiểm
  place const, overload MIR `rank_hfn_call_l`/`find_hfn_l(name, an, argstart)`); fixture pin
  `mir/lifetime/z23_const_rvalue_ref.vyn`; manifest `g03` gap → err; golden Win64 **1 207 /
  14 283 / 0**, Linux **1 223 / 14 465 / 0** (`expected:I9`); `o0_audit` rebaseline CHECK OK
  (blocks 2 214 = selfhost 2 138 + std 76, logical 51 759, unsafe_lines 21 619, coverage
  58,23 %); `audit_unsafe` `sites=457 files=1223 failed=440 diagnostics=440 errors=0 crashed=0
  A=428 B1=43 B2=0 C1=0 C2=0`; `z2_audit` 97 pass / 0 fail / 8 gap; `i8`/`o4`/`o2` PASS;
  bootstrap Win64 `35CEDE1A…` (38 960 640 B) / Linux `58C91B7C…` (1 425 576 B). Phát hiện còn
  lại của kiểm toán độc lập → `Z2.4` (runner/manifest/docs).
- **Z2.4** (0.7.5, sau `Z2.3`): ✅ **đã xong** (chưa bump): siết kiểm toán độc lập `Z2` —
  `z2_audit.ps1` kiểm trùng `id`/`(file, mode)`, so `file` chẩn đoán với fixture, fail warning
  và dòng lỗi/crash ngoài mẫu, separator `;;`, kiểm object mode `c`; manifest 31 dòng `ok`
  hir/mir/llvm pin toàn output, đổi id 3 dòng, `p02` → `gap` EOF 0:0, note `c03`/`c04`; sửa
  Low17 tài liệu (`CHANGELOG.md`, `spec/ownership.md` §3.5); `z2_audit` **105 dòng / 96 pass /
  0 fail / 9 gap**; không đổi golden/bootstrap (Win64 **1 207 / 14 283 / 0**, Linux **1 223 /
  14 465 / 0**).
- **Z2.5** (0.7.5, sau `Z2.4`): ✅ **đã xong** (chưa bump): sửa 6 lỗi compiler từ kiểm toán
  độc lập vòng 2 (const-drop return, `place_same` overlap cha/con, `place_root_var` deref raw
  pointer, cast trong ternary, `expr_is_rvalue_arg_l`/`st_decl` cast const) + fix review vòng 3
  (probe `&x`, phạm vi function/binding id, `this`/receiver `pp->m`, `p[0]`/`p->x`/ternary/chuỗi
  con trỏ, const xuyên base con trỏ, const-drop trong `unverified`); fixture pin corpus
  `z25_audit_round2.vyn` + 16 fixture `selfhost/z2/z25_*`, manifest 146 dòng; golden Win64
  `expected:I9` **1 208 / 14 294 / 0**, Linux **1 224 / 14 476 / 0** (không đổi record);
  bootstrap chính thức Win64 `454E0EA8…` (38 963 200 B) / Linux `ED30A33F…` (1 426 136 B);
  `z2_audit` **142 dòng / 133 pass / 0 fail / 9 gap**; `o0_audit` rebaseline blocks 2 233 /
  coverage 58,33 %; `audit_unsafe` `sites=497 files=1224 failed=435 diagnostics=435 errors=0 crashed=0 A=473 B1=24 B2=0 C1=0 C2=0`; `i8`/`o4`/`o2` PASS.
- **Z2.6** (0.7.5, sau `Z2.5`): ✅ **đã xong** (chưa bump): sửa `I_NOTES.md` runner (mô tả
  runner Z2.4), header manifest (`c ok detail empty (object checked); c err giữ
  line:col:regex`) và id `g03_call_ref_rvalue_err/hir`; không đổi compiler/golden/bootstrap;
  `z2_audit` **142 dòng / 133 pass / 0 fail / 9 gap**.
- **Z2.7** (0.7.5, sau `Z2.6`): ✅ **đã xong** (chưa bump): sửa 8 finding kiểm toán độc
  lập vòng 3 (Gemini/Antigravity; 7 lỗi soundness + 1 false positive) — call-site alias
  truy origin pointee cho place trỏ/member/deref (kể cả `p[0]` vs `*p`, cha–con `p.q` vs
  `p.q.z`), receiver `pp->m` nhận pointee `*pp` và hết FP `pp->m(pp)`, mọi nhánh ternary
  được xét, const pointee xuyên C cast/deref/index, chuỗi con trỏ 256 mắt, cast/ternary
  depth 128; fixture pin corpus `z27_audit_round3.vyn` + 9 fixture `selfhost/z2/z27_*`,
  manifest 161 rows; golden Win64 **1 209 / 14 305 / 0**, Linux **1 225 / 14 487 / 0**;
  bootstrap chính thức Win64 `A593D0A0…` (38 966 272 B) / Linux `D9F7AA86…` (1 435 016 B);
  `z2_audit` **161 dòng / 152 pass / 0 fail / 9 gap**; `o0_audit` rebaseline blocks 2 259 /
  coverage 58,41 %; `audit_unsafe` / `i8` / `o4` / `o2` PASS.
- **Z2.8** (0.7.5, sau `Z2.7`): ✅ **đã xong** (chưa bump): sửa 8 finding kiểm toán độc
  lập vòng 4 + 3 nhóm FP phụ (Gemini/Antigravity) — root con trỏ chuẩn hoá cho `**pp`/
  `(*pp)->m`, đa origin nhả hết origin, origin base offset + receiver ternary, const qua
  place ternary, `p[0]` dùng chung path với `*p`/`p->m`/`(*p).m`, ternary 17 root
  (layout path mới), chuỗi 65 cast trả local (guard 4096), const pointee xuyên cast/số học
  con trỏ (vòng lặp + stack, HIR tương ứng), hết FP `pp->p(pp)`/`h.p->p(h.p)`; fixture pin
  corpus `z28_audit_round4.vyn` + 7 fixture `selfhost/z2/z28_*`, manifest 180 dòng (176
  rows); golden Win64 **1 210 / 14 316 / 0**, Linux **1 226 / 14 498 / 0**; bootstrap chính
  thức Win64 `4D95A7C7…` (38 967 808 B) / Linux `713418E6…` (1 435 288 B); `z2_audit`
  **176 dòng / 167 pass / 0 fail / 9 gap**; `o0_audit` rebaseline blocks 2 283 / coverage
  58,51 %; `audit_unsafe` / `i8` / `o4` / `o2` PASS.
- **Z2.9** (0.7.5, sau `Z2.8`): ✅ **đã xong** (chưa bump): sửa 12 finding kiểm toán độc lập vòng 5 (Gemini/Antigravity) — `release_early` dừng ở scope hiện tại, `skip_pair` không bỏ kiểm field tự trỏ, `origins_add_l` bật overflow `p[386]`, reborrow const shadow tuyến tính + hết FP shadowed ref (khớp innermost), số học con trỏ `+`/`-` trong alias, const pointee xuyên deref/index qua cast (MIR + HIR), gán lại con trỏ trực tiếp/gián tiếp cập nhật origin, `this` là origin riêng, `++`/`--`/compound assignment kiểm const/UAM/borrow theo place, trả literal/ternary value/local qua con trỏ bị từ chối; fixture pin corpus `z29_audit_round5.vyn` + 13 fixture `selfhost/z2/z29_*`, manifest 206 dòng (202 rows); golden Win64 **1 211 / 14 327 / 0**, Linux **1 227 / 14 509 / 0**; bootstrap chính thức Win64 `6F9C572A…` (38 970 880 B) / Linux `7648036C…` (1 439 512 B); `z2_audit` **202 dòng / 193 pass / 0 fail / 9 gap**; `o0_audit -Check` CHECK OK (blocks 2 309 / selfhost 2 233 + std 76, logical 53 029, unsafe_lines 21 965, coverage 58,58 %, không cần rebaseline); `audit_unsafe` `sites=806 files=1227 failed=444 diagnostics=444 errors=0 crashed=0 A=783 B1=23 B2=0 C1=0 C2=0`; `i8`/`o4`/`o2` PASS.
- **I11 — ABI nguồn + binding C++ trực tiếp**: **đã xong trong 0.7.2** (xem chi tiết đầu
  §6): mangling MSVC/Itanium đúng chuẩn, khai báo `extern "C++"` (thay vì `import cpp` tự parse
  header), vtable/RTTI + `I1d-11`, fixture link hai chiều Win64/Linux.

### Metadata artifact — trong `B0` (chốt 2026-12-31; 📋 chờ mở cùng `B0`)

**Vị trí**: không mở bản riêng; là một phần **hợp đồng artifact/ABI của `B0`**, làm **sau
`W3`, trước `B1`** để mọi backend (LLVM, C11 `B1`, VIB `B2`/`B3`) phát cùng định dạng. Metadata
**không** đưa vào `.vym` (`.vym` là interface ngôn ngữ; metadata là provenance của artifact) và
**không** gộp DWARF/debug info (debug để gói riêng sau này).

**Nguồn chuẩn**:
- **Section `.vymeta` trong object file** (ELF `.vymeta`, PE `.vymeta` — tên ≤ 8 ký tự) là nguồn
  chuẩn: đi cùng object/archive và còn sau link. File sidecar `<tên>.vymeta` chỉ **tuỳ chọn**
  cho tiện dụng, không được thay thế nguồn chuẩn.
- Nhiều object → nhiều record (có length/ID); tool đọc được cả object lẫn binary đã link. Kiểm
  section bằng `readelf -S/-x`, `objdump`, `dumpbin /headers` và link thử.

**Nội dung v1** (UTF-8/binary có magic, `schema_version` riêng — không phụ thuộc version compiler):
- `vyn_version` + `compiler_commit` (hash nguồn/buildinfo; **không** phải SHA-256 của binary
  đang chạy — nếu ghi hash binary thì opt-in ngoài chế độ tái lập, để bootstrap `stage1 ==
  stage2` còn fixed point).
- target triple + ABI (`win64-msvc` / `linux-x64-itanium`) + pointer width/data layout nếu cần.
- **Danh sách export C được định nghĩa trong object này**: chỉ hàm/entry `export "C"` thực sự
  định nghĩa (tách rõ `extern "C"` chỉ import), tên symbol thật, tên Vyn/module, chữ ký/ABI
  tóm tắt nếu có; thứ tự canonical.
- Module nguồn (đường dẫn tương đối/tên module, không đường dẫn tuyệt đối) và flag ảnh hưởng
  ABI/format nếu có.
- **Deterministic**: không timestamp, đường dẫn tuyệt đối, tên máy hay thứ tự hash-map ngẫu
  nhiên; cùng input/thông số ⇒ object byte-identical (`check_repro` xanh).

**Việc**:
1. Đặc tả `docs/`/`spec/` cho `.vymeta` v1 (tên section, magic, schema, quy tắc gộp record khi
   link) + phát section từ emitter/module (LLVM; `B1`–`B3` cùng format khi tới).
2. Thêm lệnh đọc metadata (ví dụ `vyn --inspect-meta <file>`, text/JSON; thiếu/sai schema ⇒ exit
   khác 0) + fixture: object có export C, object chỉ có import C (không được liệt kê là export),
   object không export C vẫn có metadata, link 2 object + exe giữ record.
3. Vì metadata thêm section vào **mọi** object, hash trong `compile/objects.tsv` đổi: nới
   `update_golden.ps1` nhận `B<n>`/`B<n>-fix` và re-bless **chỉ** object/hash liên quan với
   `-Reason B0` (không đổi hành vi/check text); seed refresh khi bump `B0`.
4. Cổng **G13**; cập nhật `PLAN.md`/`CHANGELOG.md`/docs; mọi lỗi phát hiện theo quy tắc `-fix`
   (P10).

- **Nghiệm thu**: `.vymeta` có trong object LLVM và format dùng chung cho backend sau; tool đọc
  đúng version/commit/target/ABI/export C; import C không bị liệt kê; deterministic +
  `check_repro` PASS; golden re-bless có kiểm soát `-Reason B0`; seed/cổng `B0` đầy đủ.
- **Không làm**: không nhét provenance vào `.vym`; không dùng timestamp/đường dẫn tuyệt đối;
  không liệt kê import như export; không gộp DWARF/debug info vào `.vymeta`; không phát metadata
  khác nhau giữa các backend.

### Nhánh backend (`B`)

Hướng đã chốt (2026-12-31): **hướng B — nhúng LLVM + phát IR trực tiếp trong bộ nhớ** đi
trước (`W1`–`W3`, 0.7.6–0.7.8, §6); LLVM vẫn là **backend mặc định**; sau đó mới mở
**C (C11) backend thứ hai built-in** (`B0`–`B3`); `codegen_cpp.vyn` là dự án độc lập/backend phụ
**không chính thức** (giao thức `VIB` + C ABI). Nguyên tắc: backend ngoài không được sửa
frontend; mọi target/layout đi qua `AbiModel` dùng chung.

- **B0 — MIR target/layout + hợp đồng VIB v0 + metadata artifact v1**: `MUnit` mang target, dump MIR ghi target,
  `AbiModel` dùng chung Win64/Linux; đặc tả VIB v0 (process mode) + C ABI; tách
  **metadata artifact v1** (section `.vymeta`, chi tiết §6 trên); tách
  `codegen_cpp.vyn` thành dự án ngoài chính thức. **Điều kiện chung** cho B1/B2/B3; dự kiến 0.7.10
  (hoặc 0.7.9 nếu không mở `Y1`).
- **B1 — C (C11) backend built-in**: `--backend c` sinh C11 biên dịch được (hello, struct,
  enum, control flow, string/array, gọi runtime); LLVM vẫn mặc định; fixture + cổng riêng.
- **B2 — Backend ngoài process mode**: driver gọi tiến trình ngoài qua VIB + C ABI; kết quả
  object/asm/link; không cần thêm code trong frontend.
- **B3 — Backend ngoài dylib mode**: nạp thư viện động với cùng hợp đồng VIB.

### Chốt 0.7.x (`X1`)

- **Mục tiêu**: sau khi `A` và `I` đóng, Vyn **link trực tiếp với C++** (mặc định; **C tuỳ chọn**
  qua C ABI/backend C11 `B1`) và có **bảng hiện năng so sánh** chi phí build/link + thời gian
  chạy của **Vyn–C++**, **Rust–C++**, **Zig–C++** (yêu cầu + bảng mẫu ở §1.2).
- **Phụ thuộc**: `A1`–`A4` (layout/ABI/ICF), `I11` (ABI nguồn: vtable/RTTI/mangling),
  `O6a`/`O6b`; phần C cần `B1` (`--backend c`) hoặc C ABI thuần. **Đã chốt (2026-12-27)**: `X1`
  nằm trong 0.7.2, ngay sau `P1` → `I11` (xem đầu §6).
- **Việc**:
  1. Kiểm chứng link hai chiều **Vyn ↔ C++** trên **Win64 (MSVC ABI)** và **Linux x64
     (Itanium ABI)**: truyền/nhận struct by-value, gọi hàm mangled/vtable, object C++ qua
     biên giới, không cần mirror/thunk viết tay; fixture + script tự động (clang++/g++/MSVC).
  2. Kiểm chứng **C tuỳ chọn**: cùng bộ fixture qua C ABI (và biên dịch bằng C compiler).
  3. Dựng **bộ benchmark chung**: ít nhất một workload tính toán + một workload gọi chéo
     C++ (struct/tight loop), cùng máy, cùng cờ `-O2` (hoặc tương đương MSVC), ghi phiên bản
     compiler/linker, OS/CPU, commit và lệnh; chạy ≥ 5 lần, lấy median, ghi cả min/max.
     Ba cặp: **Vyn–C++** (link trực tiếp), **Rust–C++** (`extern "C"`/FFI), **Zig–C++**
     (`@cImport`/`extern` + link C++).
  4. Ghi vào `docs/BENCHMARKS.md`: bảng so sánh chi phí build+link, thời gian chạy, kích thước
     binary, số dòng glue phải viết tay; **chỉ số đo thật**, ô chưa đo ghi `chưa đo`; cập nhật
     bảng §1.2 cùng số.
- **Gate**: fixture link hai chiều C++ (+ C) xanh trên 2 nền; `docs/BENCHMARKS.md` đủ 3 cặp
  với lệnh tái lập; không có ô nào điền số không có nguồn đo.
- **Không làm**: không hứa bitcast STL/`string` (`S11` để sau); không so sánh với C++ thuần;
  không dùng số benchmark ngoài máy đo, không bịa số.

### Chờ thiết kế / để sau

- **Lambda/closure + function pointer**: chờ thiết kế trong [spec/deferred.md](spec/deferred.md);
  self-host không cần, chưa mở gói.
- **`union`** mở lại như năng lực A nếu cần ABI.
- **`S11`** (`string` ≠ STL, không bitcast), **export `rt.__vyn_file`**, **interop
  `hash_map`/`hash_set`**: để sau, chờ quyết định dự án.
- **Overload method theo `const`** và **chuyển accessor `T*` của compiler sang `T&`/`const T&`**:
  đợt parser/refactor riêng.
- **L-F4 phụ**: store vptr trong thân D2, dtor field ngược thứ tự, base ảo (D3) — chỉ làm khi cần.

**Điều kiện đóng 0.7.x (mở 0.8)**: §1.1 đủ **bốn** mục (kể cả link trực tiếp C++/C + bảng
so sánh `X1` ở §1.2); bảng §0 hết gói ở trạng thái *chờ mở* trừ mục "chờ thiết kế"; không
cấu trúc nào bị từ chối bằng `not supported in the Vyn subset` mà chưa có quyết định.

---

## 7. Cổng kiểm chứng

| # | Cổng | Lệnh | Điều kiện xanh |
|---|---|---|---|
| G1 | Self-link + golden win64 | `pwsh -NoProfile -File selfhost/build.ps1 -SelfLink -Golden` | stage1 == stage2 == self-link; **1 211 fixture / 14 327 check / 0 lỗi** (0.7.5 phát hành: seed 0.7.5, bootstrap PASS, self-link `0330376B…`, golden giữ nguyên Z2.9; 0.7.5 Z2.9, chưa bump: self-link `6F9C572A…`, +1 fixture `z29_audit_round5.vyn` / +11 check, 3 fixture re-bless `-Reason I9` (`11_compound_assign_no_reinit.vyn`, `274_own_type_pointer.vyn`, `z29_audit_round5.vyn`); 0.7.5 Z2.8: **1 210 / 14 316 / 0**, self-link `4D95A7C7…`; 0.7.5 Z2.7: **1 209 / 14 305 / 0**, self-link `A593D0A0…`, +1 fixture `z27_audit_round3.vyn` / +11 check; 0.7.5 Z2.5: **1 208 / 14 294 / 0**, self-link `454E0EA8…`, +1 fixture `z25_audit_round2.vyn` / +10 record; 0.7.5 Z2.3: **1 207 / 14 283 / 0**, self-link `35CEDE1A…`; 0.7.5 Z2.2: **1 206 / 14 272 / 0**, self-link `9E2036E8…`; 0.7.5 Z2.1: **1 205 / 14 261 / 0**, self-link `1618A27A…`; 0.7.5 I9-fix/Z2: **1 204 / 14 250 / 0**, self-link `C09F36C9…`; 0.7.5 I7: **1 202 / 14 228 / 0**, self-link `D9D90E8D…`; 0.7.5 I10: `3046F437…`; 0.7.5 I9: `DB2B7BC8…`; 0.7.4: **1 198 / 14 184 / 0**, seed `9110A9CC…`; 0.7.3: seed `E67CD99E…`; 0.7.2: `25A2E611…`; 0.7.1: 14 182) |
| G1b | Golden linux | `selfhost/check_golden.sh` trong WSL | **1 227 fixture / 14 509 check / 0 lỗi** (0.7.5 phát hành: seed 0.7.5, bootstrap PASS, self-link `809F673F…`, golden giữ nguyên Z2.9; 0.7.5 Z2.9, chưa bump: self-link `7648036C…`, +1 fixture `z29_audit_round5.vyn` / +11 check, 3 fixture re-bless `-Reason I9`; 0.7.5 Z2.8: **1 226 / 14 498 / 0**, self-link `713418E6…`; 0.7.5 Z2.7: **1 225 / 14 487 / 0**, self-link `D9F7AA86…`, +1 fixture `z27_audit_round3.vyn` / +11 check; 0.7.5 Z2.5: **1 224 / 14 476 / 0**, self-link `ED30A33F…`, +1 fixture `z25_audit_round2.vyn` / +10 record; 0.7.5 Z2.3: **1 223 / 14 465 / 0**, self-link `58C91B7C…`; 0.7.5 Z2.2: **1 222 / 14 454 / 0**, self-link `23B7713D…`; 0.7.5 Z2.1: **1 221 / 14 443 / 0**, self-link `709C00F5…`; 0.7.5 I9-fix/Z2: **1 220 / 14 432 / 0**, self-link `B8285D95…`; 0.7.5 I7: **1 218 / 14 410 / 0**, self-link `770EB18A…`; 0.7.5 I10: `4DB6A9E2…`; 0.7.5 I9: `3FBF61B5…`; 0.7.4: **1 214 / 14 366 / 0**, seed `442267DC…`; 0.7.3: seed `39D1268B…`) |
| G2 | Tái lập | `pwsh -NoProfile -File selfhost/check_repro.ps1` | 91 artifact byte-identical giữa hai cây (0.7.4: REPRO PASS, stage 1 `9110A9CC…`, 46 object + 42 `.vym` + 3 executable; 0.7.3: `E67CD99E…`) |
| G3 | Coverage/audit | `pwsh -NoProfile -File selfhost/o0_audit.ps1 -Check` | CHECK OK; coverage ≥ **56.57 %** (0.7.5 phát hành: CHECK OK, blocks 2 309 / coverage 58.58 %, không cần rebaseline; 0.7.5 Z2.9: **58.58 %**, logical 53 029, unsafe_lines 21 965, unverified_lines 1 072, blocks 2 309 / selfhost 2 233 / std 76, CHECK OK không cần rebaseline; 0.7.5 Z2.8: **58.51 %**, logical 52 703, blocks 2 283 / selfhost 2 207 / std 76; 0.7.5 Z2.5: **58.33 %**, logical 52 059, unsafe_lines 21 692, unverified_lines 1 072, blocks 2 233 / selfhost 2 157 / std 76; 0.7.5 Z2.3: **58.23 %**, logical 51 759, unsafe_lines 21 619, unverified_lines 1 072, blocks 2 214 / selfhost 2 138 / std 76; 0.7.5 Z2.2: **58.16 %**, logical 51 580, unsafe_lines 21 582, unverified_lines 1 072, blocks 2 207 / selfhost 2 131 / std 76; 0.7.5 Z2.1: **58.04 %**, logical 51 167, unsafe_lines 21 472, unverified_lines 1 072, blocks 2 177 / selfhost 2 101 / std 76; 0.7.5 I9-fix/Z2: **58.03 %**, logical 50 933, unsafe_lines 21 379, unverified_lines 1 072, blocks 2 161 / selfhost 2 085 / std 76; 0.7.5 I7: **58.01 %**, logical 50 805, unsafe_lines 21 334, unverified_lines 1 072, blocks 2 149 / selfhost 2 073 / std 76; 0.7.5 I10: **58.00 %**, logical 50 725, unsafe_lines 21 302, unverified_lines 1 072, blocks 2 147 / selfhost 2 071 / std 76; 0.7.5 I9: **58.01 %**, logical 50 735; 0.7.4: **58.00 %**, logical 50 648, unsafe_lines 21 270, unverified_lines 1 072, blocks 2 150 / selfhost 2 074 / std 76; 0.7.3 = 0.7.2: **57.86 %**, logical 49 749, unsafe_lines 20 962, unverified_lines 1 072, blocks 2 090 / selfhost 2 014 / std 76); corpus âm nhất quán |
| G4 | ABI Win64 | `selfhost/o6a_abi.ps1` (87/87), `selfhost/o6a_interop.ps1` (13/13) | PASS (0.7.4 = 0.7.3: 87/87 + 13/13) |
| G4b | ABI Linux | `selfhost/o6b_m1.ps1`, `selfhost/o6b_m3.ps1` | PASS (0.7.4 = 0.7.3 = 0.7.2: m1 `constants=40 structs=11 triple=x86_64-unknown-linux-gnu elf=ok win64_default=ok`; m3 `layout_constants=62 structs=29 globals=61 thunks=3 mangle=17 interop_lines=20`) |
| G5 | Iris — layout std | `python theory/std8_layout.py --expect bug` và `--expect fixed` | **đo trên 0.7.1 (I6): cả `bug` và `fixed` exit 2 ở bước build module (Iris còn `MODULES` `slice`; chờ Iris đổi `span` + probe `span<int32>` + mode `fixed` cho `sf2:*`)**; `fixed` **123/123** (A1) là baseline trước A4b; trên 0.7.0: `bug` 123/123, `fixed` 117/123 |
| G5b | Iris — ABI Linux | `abi_fixtures_linux.py` 30/30; `abi_crosslink_linux.py` 30/30; `abi_l2_linux.py` 21/21 | đo trên 0.7.1: 30/30, 30/30, 21/21 |
| G5c | Iris — Win64 (chặn hồi quy) | `abi_fixtures.py` | đo trên 0.7.1: 0/30 là baseline đã biết (A1/A2 ngoài phạm vi), không được tệ hơn |
| G6 | Audit unsafe | `selfhost/audit_unsafe.ps1` (corpus; selfhost; std) | corpus **497 site** / 1 224 input (A=473, B1=24, B2=0, C1=0, **C2=0**); C1=0 trong `unsafe`; không crash (0.7.5 phát hành: `sites=806 files=1227 failed=444 diagnostics=444 errors=0 crashed=0 A=783 B1=23 B2=0 C1=0 C2=0`; 0.7.5 Z2.9: `sites=806 files=1227 failed=444 diagnostics=444 errors=0 crashed=0 A=783 B1=23 B2=0 C1=0 C2=0`, +1 fixture pin Z2.9; 0.7.5 Z2.8: `sites=725 files=1226 failed=437 diagnostics=437 errors=0 crashed=0 A=701 B1=24 B2=0 C1=0 C2=0`; 0.7.5 Z2.5: `sites=497 files=1224 failed=435 diagnostics=435 errors=0 crashed=0 A=473 B1=24 B2=0 C1=0 C2=0`, probe `&x` không tạo borrow node + 16 fixture pin `z25_*`; 0.7.5 Z2.3: `sites=457 files=1223 failed=440 diagnostics=440 errors=0 crashed=0 A=428 B1=43 C2=0`, +1 fixture pin Z2.3; 0.7.5 Z2.2: `sites=457 files=1222 failed=439 diagnostics=439 errors=0 crashed=0 A=428 B1=43 C2=0`, +1 fixture pin Z2.2; 0.7.5 Z2.1: `sites=450 files=1221 failed=439 diagnostics=439 errors=0 crashed=0 A=427 B1=37 C2=0`, +1 fixture pin Z2.1; 0.7.5 I9-fix/Z2: 449 site / 1 220 input, `failed=438 diagnostics=438 errors=0 crashed=0`, +2 fixture pin I9-fix; 0.7.5 I7: 1 218 input, `failed=437 diagnostics=437 errors=0 crashed=0`, B1 +6 do 3 fixture I7; 0.7.5 I10 = I9: `sites=443 failed=435`, I10 bỏ 5 site C2; 0.7.4: 448 site / 1 214 input, C2=5) |
| G6b | Kiểm toán Z2 | `pwsh -NoProfile -File selfhost/z2_audit.ps1 -Driver <stage1> -VymDir <std-vym>` | **202 dòng / 193 pass / 0 fail / 9 gap** (0.7.5 phát hành: 202 dòng / 193 pass / 0 fail / 9 gap; 0.7.5 Z2.9: 13 fixture pin vòng 5 + corpus `z29_audit_round5.vyn`; 0.7.5 Z2.8: 180 dòng / 176 rows / 167 pass / 0 fail / 9 gap; 0.7.5 Z2.5: 8 fixture vòng 2 + 8 fixture hồi quy vòng 3, `ok` hir/mir pin toàn output (`\A...\z`) + `c` kiểm object non-empty; 0.7.5 Z2.6: đổi id `g03_call_ref_rvalue_err/hir`; 0.7.5 Z2.4: 105 dòng / 96 pass / 0 fail / 9 gap — siết runner — trùng `id`/`(file, mode)`, so `file` chẩn đoán với fixture, cấm warning/dòng lỗi/crash ngoài mẫu, separator `;;`, mode `c` kiểm object non-empty/absent, 31 dòng `ok` pin toàn output; `p02` chuyển sang gap EOF 0:0; 8 gap còn lại + `p02` đã ghi `Y1` §6; exit đổi ⇒ FAIL để cập nhật manifest; 0.7.5 Z2.3: 105 dòng / 97 pass / 0 fail / 8 gap) |
| G7 | Gói Loki | 56 fixture trong `fixtures/proposed-upstream/` | 56/56 có kết quả, không crash; báo cáo [`selfhost/L1_LOKI_RESULTS.md`](selfhost/L1_LOKI_RESULTS.md) (đo lại 2 238 ms) |
| G8 | Fixture âm + breaking | `check_golden.ps1` + review `CHANGELOG.md` | mỗi tính năng mới ≥ 1 fixture fail; mỗi thay đổi hành vi có mục changelog + diagnostic đúng chỗ |
| G9 | Dẫn chứng/tài liệu | review tay | mọi `file:dòng` đối chiếu đúng code; trang chỉ *shipped* khi fixture xanh |
| G10 | Link trực tiếp C++/C + bảng so sánh | fixture link hai chiều (Win64/Linux); chạy lại bộ benchmark trong `docs/BENCHMARKS.md` | **0.7.1: ngoài phạm vi** (bảng so sánh ghi `chưa đo`); **0.7.2 (`X1`)**: fixture link hai chiều C++ (+ C) xanh 2 nền (`i11_binding.ps1` PASS 4 toolchain, `o6a_abi` 87/87, `o6a_interop` 13/13); 3 cặp Vyn–C++ / Rust–C++ / Zig–C++ (+ nhánh Vyn C++ vtable) có số đo thật Win64 trong `docs/BENCHMARKS.md`, lệnh tái lập rõ; Linux `chưa đo`; không ô nào thiếu nguồn; **0.7.3 (`Z1`)**: workflow `bench.yml` run `52285308117` (commit `76c2baf`, `ubuntu26` + `win25-vs2026`) thành công cả 2 job; số Linux x64 + Win64-CI thật cho cả 6 arm đã điền vào `docs/BENCHMARKS.md` + §1.2 (không còn ô `chưa đo` với Linux), checksum khớp `12750000000`/`12326261514825405568`, artifact JSON + link tái lập; cổng Linux xác nhận ở `Z1d` xanh (golden linux 1 214/14 366/0, `o6b_m1`/`o6b_m3`, `i11_binding` 4 toolchain, `o6a_abi` 87/87, `o6a_interop` 13/13); 0.7.3 phát hành tag `0.7.3` 2026-12-28 |
| G11 | LLVM nhúng static + linker (`W1`/`W2`) | `selfhost/build.sh --self-link --golden` (static) + `ldd <vyn>`; `i11_binding.ps1`, `o6a_abi.ps1`, `o6a_interop.ps1`, `o6b_m1.ps1`, `o6b_m3.ps1`; test `VYN_LINKER=<lld>` | ✅ `W1` 2027-01-01: Linux `build.sh --self-link --golden` **BOOTSTRAP PASS** (static, stage1 == stage2 == self-link `CE44E141…`, 42 903 808 B, `vyn 0.7.6 (14db72ed5efc)`), golden Linux **1 227 / 14 509 / 0**; `ldd` không còn `libLLVM.so*` (chỉ `libm`/`libz`/`libzstd`/`libstdc++`/`libgcc_s`/`libc`/`ld-linux`), gói tar.gz chạy độc lập (biên dịch + chạy hello); nhánh `--llvm-shared --self-link` PASS (1 329 840 B, có `libLLVM.so.21.1`); kích thước Linux: shared 0.7.5 1 439 512 B → static trước strip 62 567 000 B → release 42 903 808 B; tar.gz ~17,6 MB (0.7.5 shared: 666 149 B), Win64 zip ~17,9 MB (0.7.5: 17 849 606 B); `LICENSE-LLVM.txt` có trong cả 2 gói + `PACKAGE.txt`; golden Win64 giữ nguyên **1 211 / 14 327 / 0** (stage1 == stage2 == self-link `660C3514…`, 38 970 880 B), seed Win64 giữ nguyên; `i11_binding` PASS 4 toolchain, `o6a_abi` 87/87, `o6a_interop` 13/13, `o6b_m1`/`o6b_m3` PASS; `check_repro.ps1` **REPRO PASS** (91 artifact: 46 object, 42 `.vym`, 3 executable; stage1 == stage2 == self-link `72387915…`, 38 970 880 B, `GitHash 0d2a010fc2c1`); `W2` ✅ 2027-01-01: `check_linker.ps1` **PASS 3/3** (`lld-link`), `check_linker.sh` **PASS 3/3** (`ld.lld`); `VYN_LINKER=ld.lld-21` compile+run 164/244/243, Win `lld-link` 164/244/243; `--self-link` với lld chạy được; thiếu linker báo lỗi rõ; Win64 gate **BOOTSTRAP PASS** (stage1 == stage2 == self-link `C0136942…`, 38 979 072 B, `vyn 0.7.7 (7f987ac4e6cb)`), golden Win64 **1 211 / 14 327 / 0**; Linux gate **BOOTSTRAP PASS** (stage1 == stage2 == self-link `9379B0FD…`, 42 920 192 B), golden Linux **1 227 / 14 509 / 0**; gói Linux/Win64 0.7.7 49 file kèm `LICENSE-LLVM.txt`, Linux `ldd` không `libLLVM`/`libz3`/`libxml2`, chạy độc lập hello |
| G12 | Emitter trực tiếp (`W3`) | `pwsh -NoProfile -File selfhost/build.ps1 -SelfLink -Golden`; `selfhost/check_golden.ps1`; đo thời gian | 📋 chờ mở 0.7.8: không còn `LLVMParseIRInContext` trên đường compile thường; `--llvm`/`-o .ll` byte-exact như 0.7.5 hoặc re-bless có kiểm soát `-Reason W3` (chỉ fixture cụ thể, không `"*"`); golden Win64/Linux xanh; thời gian golden không tệ hơn baseline; object/exe chạy đúng (ABI/interop) |
| G13 | Metadata artifact (`B0`) | `vyn --inspect-meta <object|exe>`; `readelf -S/-x` / `objdump` / `dumpbin`; `check_repro.ps1`; `check_golden.ps1` | 📋 chờ mở cùng `B0`: object có section `.vymeta` đúng schema v1 (version/commit/target/ABI/export C định nghĩa); import C không bị liệt kê; nhiều object/linked exe đọc được record; deterministic + `check_repro` PASS; golden object hash re-bless `-Reason B0` (không đổi hành vi); backend sau (`B1`–`B3`) dùng cùng format |
| G14 | Tài liệu OOP + docs site (`V1`) | `npm run docs:build`; `npm run docs:check`; `git -c core.whitespace=cr-at-eol diff --check`; `rg` drift/typo/link `file:///`; workflow `.github/workflows/docs.yml` | ✅ 2026-12-31: `docs:build` tạo site từ `docs/` (VitePress, base `/docs/`, 36 trang HTML, warning Shiki đã hết nhờ `languageAlias`); `docs:check` PASS (35 file markdown, 52 link nội bộ, 36 trang HTML, 1 787 tham chiếu asset/trang đều dùng `/docs/`, không link nội bộ gãy); trang `OOP_Safety.md` + liên kết chéo; không còn drift 0.7.5 “in progress/not bumped”, typo `Languag_ Fundamentals`, link `file:///`; workflow `docs.yml` build + check + upload artifact `vyn-docs-site`; deploy qua workflow `pages.yml` ở repo `vynlang/docs` (Pages `build_type=workflow`), run `53006932940` success, live `https://vynlang.github.io/docs/` trả 200 (`Ownership/OOP_Safety.html`, `icon.svg` 200); không bump version/tag/seed/golden |

---

## 8. Quyết định cần user chốt

**Đã chốt**:

- Issue 0002 — **phương án A**: đóng C1 trong `unsafe` ở 0.7.1, không sửa 0.7.0 (đã làm).
- 0.7.1 — sửa **S-F1 → L-F1/L-F2 → L-F4 → S-F2**; L-F3 đóng; S11/`rt.__vyn_file`/interop
  `hash_map`/`hash_set` để sau (Iris, 2026-12-26).
- Gói 56 fixture Loki — đóng băng, không sửa byte; Vyn chạy trên 0.7.1 rồi báo lại.
- Backend — LLVM mặc định, C11 built-in thứ hai, `codegen_cpp.vyn` độc lập qua VIB + C ABI,
  process mode trước dylib; `MUnit`/`AbiModel`/VIB v0 trước khi mở backend ngoài.
- Breaking 0.7.x — theo §1.0 (changelog + diagnostic đúng chỗ + migrate sạch).
- Phát hành 0.7.1 - bump/tag ngày 2026-12-27; **đã push** nhánh + tag lên `origin` và tạo GitHub Release `0.7.1` ngày 2026-12-27 (https://github.com/vynlang/vyn/releases/tag/0.7.1).
- **Phát hành 0.7.2** - bump version `0.7.2`, refresh seed Win64 `25A2E611…` / Linux `691501FC…`, cổng đầy đủ xanh (golden 1 198/14 184/0 Win64, 1 214/14 366/0 Linux; `i11_binding` PASS 4 toolchain; `o6b_m1`/`o6b_m3` PASS; `o0_audit -Check` OK coverage 57,86 %), commit + push nhánh `0.7.1` + tag `0.7.2` + GitHub Release `0.7.2` ngày 2026-12-28.
- **Phát hành 0.7.4** - `I8` ✅ `dbf41cf`; bump version `0.7.4`, refresh seed Win64 `9110A9CC…` / Linux `442267DC…`, cổng đầy đủ xanh (golden 1 198/14 184/0 Win64, 1 214/14 366/0 Linux; `i8_provenance` PASS; `o4_provenance` PASS; `check_repro` REPRO PASS; `i11_binding` PASS 4 toolchain; `o6a_abi` 87/87, `o6a_interop` 13/13; `o6b_m1`/`o6b_m3` PASS; `o0_audit -Check` OK coverage 58,00 %; `audit_unsafe` 448/435), commit + push `main` + tag `0.7.4` + GitHub Release `0.7.4` (asset compiler Win64/Linux) ngày 2026-12-28.
- **Phát hành 0.7.3** - bump version `0.7.3`, refresh seed Win64 `E67CD99E…` / Linux `39D1268B…`, cổng đầy đủ xanh (golden 1 198/14 184/0 Win64, 1 214/14 366/0 Linux; `check_repro` REPRO PASS; `i11_binding` PASS 4 toolchain; `o6a_abi` 87/87, `o6a_interop` 13/13; `o6b_m1`/`o6b_m3` PASS; `o0_audit -Check` OK coverage 57,86 %; `audit_unsafe` 448/435), commit + push `main` + tag `0.7.3` + GitHub Release `0.7.3` (asset compiler Win64/Linux) ngày 2026-12-28.
- **0.7.2 — ba gói quan trọng**: `P1` codegen tối ưu (SSA/mem2reg + loop opts) → `I11` ABI nguồn + binding C++ trực tiếp (mangling MSVC/Itanium, `import cpp`, fixture link hai chiều) → `X1` benchmark & bảng so sánh (`docs/BENCHMARKS.md`, gate G10); `I7`–`I10`, `B0`–`B3` dời 0.7.3+. Chi tiết §6, mốc đo sơ bộ ngoài repo ngày 2026-12-27.
- **0.7.3 — Linux x64 (mã `Z1`)**: chuyển phép đo X1 + cổng Linux sang **Linux x64**; phép đo chạy trên **GitHub Actions CI/CD** (`ubuntu-latest` cho Linux x64 + `windows-latest` cho Win64 — đo lại luôn bảng Win64 trên CI) vì máy local không đủ dung lượng cài toolchain; không cài/đo cục bộ; từ 0.7.3 gói mới dùng chữ cái đi ngược bảng chữ (`Z` → `Y` → `W`…), `I7`–`I10`, `B0`–`B3` giữ mã cũ (chốt 2026-12-28)
- **0.7.4 = `I8`; 0.7.5 = “An toàn bộ nhớ”** (2026-12-28): 0.7.4 provenance đầy đủ + `--warn-unverified-escape`; 0.7.5 là bản cuối 2026, phiên bản lớn nhất của 0.7.x, hoàn thành nốt họ an toàn bộ nhớ kiểm chứng với `I9` → `I10` → `I7`; quy tắc fix + ngân sách §6; `Y1` dự phòng ở 0.7.6, `B0`–`B3` dời 0.7.7–0.7.10 (hoặc 0.7.6–0.7.9 nếu không mở `Y1`).
- **Lộ trình sau 0.7.5 — hướng B trước, A sau (2026-12-31)**: chọn **B (nhúng LLVM + phát IR trực tiếp trong bộ nhớ)** làm hướng tiếp theo; **static LLVM cho bản phát hành chính thức** (Win64 đã static; Linux chuyển static, kiểm `ldd`), dynamic chỉ tuỳ chọn cho distro packaging; thứ tự `W1` (0.7.6) → `W2` (0.7.7) → `W3` (0.7.8); `Y1` dự phòng 0.7.9; `B0`–`B3` (backend C11 + VIB) dời 0.7.10–0.7.13 (hoặc 0.7.9–0.7.12 nếu không mở `Y1`); LLVM vẫn là backend mặc định; lưu ý vẫn cần linker/CRT trừ khi đóng gói lld, kèm license LLVM + `strip`/`--gc-sections`; thêm quy tắc `-fix` chung (§2 P10, §6).
- **V1 — tài liệu + docs site trước `W1`, không bump version (2026-12-31)**: làm **`V1` trước `W1`**, **không bump version compiler** (`0.7.5` giữ nguyên tới `W1` = `0.7.6`); website chỉ cần **docs site** tại `https://vynlang.github.io/docs/` (không landing page), dựng từ nguồn `docs/` bằng VitePress với `base: '/docs/'`; viết trang chuẩn OOP safety, sửa drift tài liệu, thêm kiểm link/build + CI; đã deploy live tại `https://vynlang.github.io/docs/` qua Pages repo `vynlang/docs` (workflow `pages.yml` build từ `vynlang/vyn` `main`); không chép nội dung ra nguồn khác, không đổi compiler/ABI/golden.
- **Metadata artifact (2026-12-31)**: gộp vào **`B0`**, làm **sau `W3`, trước `B1`** (không mở bản riêng); **section `.vymeta` trong object là nguồn chuẩn**, sidecar `<tên>.vymeta` tuỳ chọn; schema riêng, nội dung tối thiểu version/commit (hash nguồn/buildinfo, không phải SHA binary để bootstrap fixed point)/target/ABI + export C định nghĩa (không gồm import); deterministic; công cụ đọc + cổng G13; object hash đổi → re-bless `-Reason B0`; không gộp debug/DWARF vào `.vymeta`, mọi backend sau dùng cùng format.
- **Phát hành 0.7.6 — `W1` static LLVM cho bản Linux release (2027-01-01)**: bump version `0.7.6`, seed Linux refresh `CE44E141…` (static, 42 903 808 B) / seed Win64 giữ nguyên `0330376B…`; `selfhost/build.sh` + self-link `codegen.vyn` mặc định link static LLVM với `-Wl,--gc-sections -Wl,--as-needed -Wl,-s`, giữ `--llvm-shared` (rpath, `VYN_LLVM_SHARED=1`) cho distro; `ldd` không còn `libLLVM.so*`; `LICENSE-LLVM.txt` vào repo + gói; `update_golden` nhận `W<n>`/`B<n>`/`-fix`; `W1-fix` sửa `check_golden.sh`; cổng xanh (golden Win64 1 211/14 327/0, Linux 1 227/14 509/0; `o6a_abi` 87/87, `o6a_interop` 13/13, `o6b_m1`/`o6b_m3`, `i11_binding` 4 toolchain); commit + push `main` + tag `0.7.6` + GitHub Release `0.7.6` (asset compiler Linux/Win64 kèm `LICENSE-LLVM.txt`).

- **Phát hành 0.7.7 — `W2` giảm phụ thuộc linker (2027-01-01)**: bump version `0.7.7`; seed Win64 refresh `C0136942…` (38 979 072 B) / Linux `9379B0FD…` (42 920 192 B), cả hai `vyn 0.7.7 (7f987ac4e6cb)`; driver ưu tiên `VYN_LINKER` → lld đi kèm/hệ thống → compiler driver, thêm link COFF/ELF trực tiếp bằng `lld-link`/`ld.lld` (vẫn cần CRT hệ thống; `import c/cpp` cần compiler header khi dùng lld trực tiếp; `lld-link.exe` ~69 MB nên không đóng gói, tài liệu `VYN_LINKER`); `W2-fix` pin `VYN_LINKER` + `-Linker clang++.exe` cho golden; golden Win64 1 211/14 327/0, Linux 1 227/14 509/0; cổng 0.7.7 xanh; commit + push `main` + tag `0.7.7` + GitHub Release `0.7.7` (asset compiler Win64/Linux).
**Còn mở (hỏi khi tới bản đó)**:

1. Lambda/closure — có cần thiết kế trong 0.7.x không?

**Đã trả lời (2026-12-27)**: thứ tự 0.7.2 — `P1` → `I11` → `X1`; `X1` nằm trong 0.7.2 (không
đợi cuối 0.7.x).

**Đã trả lời (2026-12-28)**: `Z1` — đo trên **GitHub Actions CI/CD** (runner `ubuntu-latest`
Linux x64 + `windows-latest` Win64), không cài toolchain trong WSL/đo trên máy local; đồng
thời đo lại cả bảng Win64 trên CI.

**Đã trả lời (2026-12-28, bổ sung)**: **0.7.4 = `I8`**; **0.7.5 = “An toàn bộ nhớ”** gồm
`I9` → `I10` → `I7` (bản cuối 2026, phiên bản lớn nhất 0.7.x). `I7` mở trong 0.7.5; `I10` chọn
bỏ C2 (bounds check array tĩnh chạy cả trong `unsafe`, `unsafe` = raw operations A); quy tắc fix
+ ngân sách ở §6; `B0`–`B3` dời 0.7.7–0.7.10 (hoặc 0.7.6–0.7.9 nếu mở `Y1` dự phòng).

**Đã trả lời (2026-12-31)**: **hướng B (nhúng LLVM + phát IR trực tiếp trong bộ nhớ) trước,
A (`B0`–`B3`) sau**; B chọn **static LLVM cho bản phát hành chính thức**, dynamic chỉ tuỳ chọn
cho distro packaging; thứ tự `W1` (0.7.6, static Linux) → `W2` (0.7.7, giảm phụ thuộc linker)
→ `W3` (0.7.8, emitter trực tiếp); `Y1` dự phòng 0.7.9; `B0`–`B3` dời 0.7.10–0.7.13 (hoặc
0.7.9–0.7.12 nếu không mở `Y1`). Quy tắc `-fix` chung: phát hiện lỗi khi làm bất kỳ kế hoạch nào
thì sửa ngay, commit ngay với cùng mã mục đang làm kèm `-fix` (§2 P10, §6).

---

## 9. Liên kết

- [OLYMPIA_PLAN.md](OLYMPIA_PLAN.md) — 0.7.0 (Olympia, `O0`–`O6b`)
- [OLD_PLAN2.md](OLD_PLAN2.md) — 0.5 (`H0`–`H9`) + 0.6 (`H10`)
- [spec/ownership.md](spec/ownership.md) — §7/§8 thiết kế `unsafe`/`unverified`; §7.4 C1; §7.5 C2
- [docs/Ownership/Unsafe_vs_Unverified.md](docs/Ownership/Unsafe_vs_Unverified.md) — bảng năng lực 0.7.0/0.7.1
- [CHANGELOG.md](CHANGELOG.md) — mục 0.7.6 (đã phát hành 2027-01-01), 0.7.5 (2026-12-31), 0.7.4 (2026-12-28), 0.7.3, 0.7.2 và 0.7.1 (2026-12-27)
- [spec/deferred.md](spec/deferred.md), [spec/dropped.md](spec/dropped.md), [spec/vyn07.md](spec/vyn07.md)
- Bàn giao: Iris `vynlang/Iris` `docs/REPORT-VYN-2026-12-26.md` (`9fc820e`);
  Loki `vynlang/Loki` `FINAL-REPORT.md` + `fixtures/proposed-upstream/` (`8bb2783`)
