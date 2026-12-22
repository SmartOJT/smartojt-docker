# SmartOJT Docker Orchestrator (`smartojt-docker`)

Repository trung tâm giúp tự động **`git clone` / `git pull` cả 4 dự án** của hệ sinh thái **SmartOJT** về chung một thư mục, đồng thời build và chạy trọn bộ hạ tầng (**Frontend + Backend + MySQL 8.0 UTC + Mosquitto MQTT + Nginx `/slash` Gateway**) chỉ với **1 câu lệnh duy nhất**.

---

## 1. Kiến trúc & Danh sách đường dẫn `/slash` (Unified Gateway)

Toàn bộ dịch vụ Web/API được gom qua **Nginx Reverse Proxy** tại một cổng duy nhất (`http://localhost:8080`), giúp truy cập nhanh theo `/slash` và **triệt tiêu hoàn toàn lỗi CORS** giữa Frontend, REST API và SignalR:

| Đường dẫn `/slash` | Dịch vụ đích | URL truy cập nhanh |
| :--- | :--- | :--- |
| **`/`** | **Frontend Web App** (`smartojt-fe` — React 19 + Vite) | `http://localhost:8080/` |
| **`/api`** | **Backend REST API** (`smartojt-be` — ASP.NET Core 10) | `http://localhost:8080/api` |
| **`/swagger`** | **Swagger UI** (Tài liệu & Test API trực tiếp) | `http://localhost:8080/swagger` |
| **`/hubs`** | **SignalR WebSocket Hubs** (Real-time Alerts & Toast) | `http://localhost:8080/hubs` |
| **`/db`** | **Adminer Web Console** (Xem nhanh bảng MySQL 8.0) | `http://localhost:8080/db` |
| **`/health`** | **Gateway Health Check** | `http://localhost:8080/health` |

### Cổng kết nối trực tiếp cho IDE & Phần cứng ESP32 IoT

| Thành phần | Địa chỉ kết nối | Ghi chú |
| :--- | :--- | :--- |
| **MySQL 8.0 (`+00:00` UTC)** | `localhost:3307` | Tự động nạp `01_schema_mysql8.sql` + `02_seed_sample_data.sql` từ `smartojt-docs` (dùng cổng `3307` để không đụng MySQL cài sẵn trên máy Windows). |
| **Mosquitto MQTT (TCP)** | `mqtt://localhost:1883` | Dùng cho mạch **ESP32 Attendance Kiosk** (`smartojt-iot`). |
| **Mosquitto MQTT (WS)** | `ws://localhost:9001` | Dùng cho công cụ debug MQTT qua WebSocket. |

---

## 2. Hướng dẫn sử dụng hàng ngày (Mở máy lên là chạy)

### Bước 1: Clone repo điều phối này (chỉ làm 1 lần đầu tiên)

```bash
git clone https://github.com/SmartOJT/smartojt-docker.git
cd smartojt-docker
```

### Bước 2: Kéo code mới nhất của cả 4 repo & Bật toàn bộ hệ thống

- **Trên Windows (PowerShell):**
  ```powershell
  .\up.ps1
  ```
- **Trên macOS / Linux / Git Bash:**
  ```bash
  chmod +x up.sh down.sh
  ./up.sh
  ```

> **Cơ chế an toàn của `up.ps1` / `up.sh`:**
> - Nếu chưa có `smartojt-be`, `smartojt-fe`, `smartojt-iot`, `smartojt-docs` → Tự động `git clone` đặt ngay trong cùng thư mục `smartojt-docker/`.
> - Nếu đã có → Tự động `git pull --ff-only` code mới nhất trước khi `docker compose up -d --build`.
> - Nếu bạn đang sửa dở code ở một repo con (chưa commit) → Script **tự động giữ nguyên code local của bạn** (không `git pull` đè) và build thẳng từ code bạn đang sửa.

---

## 3. Các chế độ chạy tiện lợi cho nhóm phát triển

### Chế độ chỉ bật Hạ tầng (khi cần code nóng FE/BE trên IDE với Hot Reload)
Chỉ bật `mysql + mosquitto + adminer + gateway`:
```powershell
# Windows
.\up.ps1 -InfraOnly

# macOS / Linux
./up.sh --infra
```

### Đổi nhánh (Branch) cần test tích hợp
Mở file `.env` (tự sinh từ `.env.example`) và đổi nhánh của từng repo khi cần test PR trước khi merge vào `main`:
```dotenv
BE_BRANCH=main
FE_BRANCH=main
IOT_BRANCH=main
DOCS_BRANCH=main
```

### Tắt hệ thống hoặc Reset lại Database theo SQL mới nhất từ `smartojt-docs`
```powershell
# Tắt container (giữ nguyên dữ liệu MySQL)
.\down.ps1

# Xóa volume MySQL để nạp lại 01_schema_mysql8.sql & 02_seed_sample_data.sql mới nhất ở lần chạy up tiếp theo
.\down.ps1 -ResetDb
```

---

## 4. Cấu trúc thư mục sau khi chạy `up`

```text
smartojt-docker/
├── docker/
│   ├── be.Dockerfile        # Multi-stage build ASP.NET Core 10
│   └── fe.Dockerfile        # Multi-stage build React 19 + Vite -> Nginx SPA
├── mosquitto/
│   └── mosquitto.conf       # Cấu hình MQTT Broker (1883 TCP & 9001 WS)
├── nginx/
│   └── default.conf         # Cấu hình Reverse Proxy chia luồng /slash
├── docker-compose.yml       # Định nghĩa 6 services đồng bộ mạng nội bộ
├── .env.example             # Biến môi trường mẫu
├── up.ps1 / up.sh           # Script 1-click Sync 4 Repos + Compose Up + In bảng /slash
├── down.ps1 / down.sh       # Script dừng container / Reset DB
├── smartojt-be/             # [Git Ignored] Cloned từ SmartOJT/smartojt-be
├── smartojt-fe/             # [Git Ignored] Cloned từ SmartOJT/smartojt-fe
├── smartojt-iot/            # [Git Ignored] Cloned từ SmartOJT/smartojt-iot
└── smartojt-docs/           # [Git Ignored] Cloned từ SmartOJT/smartojt-docs
```
