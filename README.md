# gost-mikrotik

Biến mỗi phiên PPPoE của router MikroTik thành một proxy **HTTP + SOCKS5 có tài khoản**, chạy hoàn toàn trong router (container [GOST](https://gost.run)), kèm trang quản lý tiếng Việt.

## Cài đặt

Điều kiện:
- Router ARM64 (RB5009, CCR2004, hAP ax), ARM 32-bit (RB4011, RB3011) hoặc x86 / CHR.
- RouterOS 7 bản ổn định mới, đã cài gói `container`.
- Đã quay các phiên PPPoE tên `pppoe-out1`, `pppoe-out2`, …, mỗi phiên một IP public.
- Router ra được internet, đồng hồ đúng (NTP), dịch vụ `api` (8728) đang bật.

Dán vào Terminal của router:

```
/tool fetch url=https://raw.githubusercontent.com/minh93htech-hash/gost-mikrotik/main/cai-dat.rsc
/import cai-dat.rsc
```

Lần đầu trên router chưa bật container: script nhắc **bấm nút trên router trong 5 phút**, router khởi động lại, rồi chạy lại lệnh `/import cai-dat.rsc`.

Xong, từ máy trong LAN mở **http://172.30.1.2:8080**: đặt mật khẩu quản trị (hoặc chọn không dùng), rồi bấm **Xuất danh sách** để lấy proxy giao khách.

Mặc định: mỗi phiên một proxy, cổng `45678`, tối đa 50 Mbps (đổi trên trang). Muốn khác thì tải `cai-dat.rsc` về, sửa các biến ở đầu file rồi `/import`.

## Trang quản lý làm được gì

- Danh sách proxy: IP ra internet, phiên PPPoE lên / rớt, tài khoản khách.
- Đổi mật khẩu khách, đổi tốc độ, bật / tắt proxy, **Đổi IP** (quay lại phiên PPPoE).
- Xuất danh sách: `IP:cổng:tài khoản:mật khẩu`, `http://…`, `socks5://…`, bảng Excel.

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

Router tải từ `raw.githubusercontent.com` (nhánh `main`): tải từ trang Releases bằng `/tool fetch` bị lỗi "too big field size" do GitHub chuyển hướng sang địa chỉ quá dài.

| Tệp | Dùng cho |
|---|---|
| `cai-dat.rsc` | Script cài |
| `99-go-bo.rsc` | Script gỡ |
| `dist/gost-panel-amd64` / `-arm64` / `-armv7` | Trang quản lý cho x86 / ARM64 / ARM 32-bit (script tự tải đúng bản) |

Đã chạy thử trên RouterOS 7.23.1 x86. Chưa thử trên router ARM thật.
