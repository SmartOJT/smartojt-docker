# SmartOJT Docker Orchestrator (`smartojt-docker`)

Khởi chạy toàn bộ hệ sinh thái **SmartOJT** (**tự động clone / cập nhật cả 4 dự án** `smartojt-fe`, `smartojt-be`, `smartojt-iot`, `smartojt-docs` về cùng một thư mục, build **FE + BE + MySQL 8.0 UTC + Mosquitto MQTT + Nginx Gateway** và trả về bảng đường dẫn **`/slash`**) chỉ với **1 bước — 1 lệnh `curl` duy nhất**.

---

## Quick Start — 1 Step (1 Lệnh `curl` Duy Nhất)

Mở Terminal ở bất kỳ thư mục làm việc nào và chạy **đúng 1 lệnh duy nhất** dưới đây (dùng cho cả lần cài đầu tiên lẫn mỗi lần mở máy cập nhật code mới hàng ngày):

### Git Bash / macOS / Linux / WSL
```bash
curl -fsSL https://raw.githubusercontent.com/SmartOJT/smartojt-docker/main/run.sh | bash
```

### Windows PowerShell
```powershell
curl.exe -fsSL https://raw.githubusercontent.com/SmartOJT/smartojt-docker/main/run.ps1 | iex
```

> **Lệnh trên tự động xử lý trọn gói:**
> 1. Kiểm tra `git` & `docker` (tự động bật **Docker Desktop** nếu đang tắt).
> 2. Tự `git clone` (hoặc `git pull` nếu đã có sẵn) `smartojt-docker` mà không tạo thư mục lồng nhau.
> 3. Tự `git clone` / `git pull --ff-only` cả **4 project** (`smartojt-fe`, `smartojt-be`, `smartojt-iot`, `smartojt-docs`) đặt cạnh nhau trong cùng thư mục *(tự giữ nguyên code local hoặc nhánh feature bạn đang code dở, không bao giờ ghi đè mất code)*.
> 4. Tự chạy `docker compose up -d --build`, nạp sẵn schema 21 bảng UUID/UTC + dữ liệu mẫu từ `smartojt-docs` vào MySQL 8.0, kiểm tra `/health` và in bảng đường dẫn `/slash`.

---

## Danh sách đường dẫn `/slash` sau khi Compose

Toàn bộ Web & API đi qua một cổng Gateway thống nhất (`http://localhost:8080`) giúp truy cập gọn theo `/slash` và không bao giờ dính lỗi CORS:

| Đường dẫn `/slash` | Dịch vụ đích | URL truy cập |
| :--- | :--- | :--- |
| **`/`** | **Frontend Web App** (`smartojt-fe` — React 19 + Vite) | `http://localhost:8080/` |
| **`/api`** | **Backend REST API** (`smartojt-be` — ASP.NET Core 10) | `http://localhost:8080/api` |
| **`/swagger`** | **Swagger UI** (Tài liệu & Test API trực tiếp) | `http://localhost:8080/swagger` |
| **`/hubs`** | **SignalR WebSocket Hubs** (Real-time Alerts & Toast) | `http://localhost:8080/hubs` |
| **`/db`** | **Adminer Web Console** (Xem nhanh bảng MySQL 8.0) | `http://localhost:8080/db` |
| **`/health`** | **Gateway Health Check** | `http://localhost:8080/health` |

**Cổng kết nối trực tiếp cho IDE & Mạch phần cứng ESP32:**
- **MySQL 8.0 (`+00:00` UTC):** `localhost:3307` (`Database: smartojt`, `User: root`)
- **Mosquitto MQTT Broker:** `mqtt://localhost:1883` (TCP cho ESP32) | `ws://localhost:9001` (WebSocket)

---

## Lệnh phụ trợ (Tùy chọn trong thư mục `smartojt-docker`)

```bash
# Chỉ bật hạ tầng (MySQL + MQTT + Adminer + Gateway) khi cần debug nóng FE/BE trên IDE
./up.sh --infra          # hoặc: .\up.ps1 -InfraOnly

# Dừng các container (giữ nguyên dữ liệu MySQL)
./down.sh                # hoặc: .\down.ps1

# Xóa volume MySQL để nạp lại SQL mới nhất từ smartojt-docs ở lần compose kế tiếp
./down.sh --reset-db     # hoặc: .\down.ps1 -ResetDb
```
