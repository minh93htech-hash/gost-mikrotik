# gost-mikrotik

Biến mỗi phiên PPPoE của router MikroTik thành một proxy **HTTP + SOCKS5 có tài khoản**, chạy hoàn toàn trong router (container [GOST](https://gost.run)), kèm trang quản lý tiếng Việt.

## Cài đặt

Điều kiện:
- Router ARM64 (RB5009, CCR2004, hAP ax), ARM 32-bit (RB4011, RB3011) hoặc x86 / CHR.
- RouterOS 7 bản ổn định mới, đã cài gói `container`.
- Đã quay các phiên PPPoE tên `pppoe-out1`, `pppoe-out2`, …, mỗi phiên một IP public.
- Router ra được internet, đồng hồ đúng (NTP), dịch vụ `api` (8728) đang bật.

Dán vào Terminal của router (Winbox → **New Terminal**):

```
/tool fetch url=https://raw.githubusercontent.com/minh93htech-hash/gost-mikrotik/main/cai-dat.rsc
/import cai-dat.rsc
```

Script tự nhận loại chip và tự tải đúng bản trang quản lý.

Lần đầu trên router chưa bật container: script nhắc **bấm nút trên router trong 5 phút**, router khởi động lại, rồi chạy lại lệnh `/import cai-dat.rsc`.

Xong, từ máy trong LAN mở **http://172.30.1.2:8080**: đặt mật khẩu quản trị (hoặc chọn không dùng), rồi bấm **Xuất danh sách** để lấy proxy giao khách.

Mặc định: mỗi phiên một proxy, cổng `45678`, tối đa 50 Mbps (đổi trên trang). Muốn khác thì tải `cai-dat.rsc` về, sửa các biến ở đầu file rồi `/import`.

### Cách khác: kéo file (router không tải được từ GitHub)
1. Xem loại chip: Winbox → **System → Resources** → dòng *Architecture Name* (hoặc Terminal: `/system/resource print`).
   `arm64` → `gost-panel-arm64` · `arm` → `gost-panel-armv7` · `x86_64` → `gost-panel-amd64`.
2. Lấy 2 file: `cai-dat.rsc` và file panel đúng chip (trên GitHub: mở file → nút tải xuống; file panel nằm trong `dist/`).
3. Winbox → **Files** → kéo cả 2 file thả vào cửa sổ (ngoài cùng, không cần thư mục; script tự chuyển file panel vào `gpanel-cfg`).
4. Terminal: `/import cai-dat.rsc` — có file panel sẵn thì script không tải từ GitHub (vẫn cần internet để tải 2 image container).

## Trang quản lý làm được gì

- Danh sách proxy: IP ra internet, phiên PPPoE lên / rớt, tài khoản khách.
- Đổi mật khẩu khách, đổi tốc độ, bật / tắt proxy, **Đổi IP** (quay lại phiên PPPoE).
- Xuất danh sách: `IP:cổng:tài khoản:mật khẩu`, `http://…`, `socks5://…`, bảng Excel.
- **Kiểm tra**: nút Kiểm tra trên từng dòng (hoặc Kiểm tra tất cả) — phiên PPPoE, IP có phải CGNAT / IP riêng (khách ngoài không vào được), định tuyến trên router, GOST, ping qua phiên, và đi thử qua chính proxy ra internet.
- **Cài đặt**: xoay IP theo lịch (5 phút – 1 ngày, tất cả hoặc chọn proxy, lần lượt từng proxy, có lịch sử), báo Telegram khi phiên rớt / lên lại và sau mỗi vòng xoay, chặn proxy gửi mail cổng 25 (chống spam).
- Tự chặn rò rỉ: proxy không bao giờ ra internet bằng đường WAN chính của router, kể cả khi thiếu định tuyến.
- UDP qua SOCKS5 (game, gọi thoại, HTTP/3): mặc định bật, tắt được trong Cài đặt. Router mở cổng UDP 46000–46099 trên IP của từng proxy.
- **Xóa proxy**: nút đỏ Xóa trên từng dòng (giữ nguyên phiên PPPoE; trang không tự tạo lại proxy đã xóa).
- **Thêm proxy** khi quay thêm phiên PPPoE (`pppoe-out11`, …): trang tự thấy và tự thêm trong khoảng 1 phút (tắt được), hoặc bấm nút **Thêm proxy**. Không cần gỡ / cài lại. Router giữ sẵn 20 IP dự trữ; vượt dự trữ thì trang báo trước vì phải khởi động lại GOST (khách bị ngắt 1–2 giây).

## Gỡ bỏ

```
/tool fetch url=https://raw.githubusercontent.com/minh93htech-hash/gost-mikrotik/main/99-go-bo.rsc
/import 99-go-bo.rsc
```

Thư mục `gost-cfg` (cấu hình, tài khoản khách) và `gpanel-cfg` trong Files được giữ lại; cài lại sẽ dùng lại tài khoản khách cũ. Muốn xóa hẳn thì xóa hai thư mục đó.

## Lưu ý an toàn

- Chỉ mở trang quản lý trong LAN (hoặc qua VPN). Không mở cổng 8080 / 18080 ra internet.
- Khách dùng proxy bị chặn vào LAN, router và trang quản lý.

## Tệp

Địa chỉ router tự tải nằm ở biến `nguon` đầu file `cai-dat.rsc`. Dùng `raw.githubusercontent.com`, không dùng link Releases (`/tool fetch` lỗi "too big field size").

| Tệp | Dùng cho |
|---|---|
| `cai-dat.rsc` | Script cài |
| `99-go-bo.rsc` | Script gỡ |
| `dist/gost-panel-amd64` / `-arm64` / `-armv7` | Trang quản lý cho x86 / ARM64 / ARM 32-bit (script tự chọn; kéo tay thì đúng 1 file theo chip) |

Đã chạy thử trên RouterOS 7.23.1 và 7.24.2 x86. Chưa thử trên router ARM thật.
