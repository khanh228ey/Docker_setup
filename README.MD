# CodeChill trên Docker Desktop

Chạy các lệnh bên dưới trong thư mục `docker` bằng PowerShell. Cấu hình đã được kiểm tra trên Docker Desktop với Linux containers, Docker Engine 28.4.0 và Compose 2.39.2.

## Chạy riêng n8n

Mở Docker Desktop, sau đó chạy một lệnh cho cả lần đầu và những lần sau.

```powershell
.\setup-n8n.ps1
```

Khi script báo sẵn sàng, mở [http://localhost:5678](http://localhost:5678) và tạo tài khoản chủ sở hữu lần đầu. Script tạo token ngẫu nhiên trong `.env.n8n` nếu chưa có, chỉ bật `n8n` và `n8n-runners`, rồi đợi cả hai vượt qua kiểm tra sức khỏe. Git bỏ qua file token. Đừng đưa token vào `.env` vì repo đang theo dõi file đó.

| Việc cần làm | Lệnh PowerShell |
| --- | --- |
| Xem trạng thái | `docker compose ps n8n n8n-runners` |
| Theo dõi log | `docker compose logs -f --tail 50 n8n n8n-runners` |
| Dừng cả hai | `docker compose stop n8n-runners n8n` |
| Chọn cổng khác | `$env:N8N_HOST_PORT = '15678'` rồi chạy lại `.\setup-n8n.ps1` trong cùng cửa sổ |

File [compose.n8n.yml](compose.n8n.yml) khai báo cả hai container. Khi nâng cấp, đổi hai tag image sang cùng phiên bản rồi chạy lại script. Runner xử lý JavaScript và Python trên mạng nội bộ riêng. n8n có thể gọi dịch vụ khác đang chạy qua `app_network`, ví dụ `http://nestjs:3000`. Cổng web chỉ mở trên máy này. Webhook từ Internet cần một URL HTTPS công khai và cấu hình lại `N8N_WEBHOOK_URL`.

- **Dữ liệu** nằm ở volume `n8n_data` gắn vào `/home/node/.n8n`, gồm SQLite, workflow, thông tin đăng nhập đã mã hóa và khóa giải mã. Dừng cả hai container trước khi sao lưu toàn bộ volume. Tránh `docker compose down -v` vì lệnh này có thể xóa dữ liệu.
- **Tài nguyên** giới hạn n8n ở 1 GiB RAM và 1,5 CPU, runner ở 512 MiB RAM và 1 CPU. n8n cho chạy tối đa 4 lượt production đồng thời, dùng giờ Việt Nam và dọn lịch sử thực thi theo ngưỡng 7 ngày hoặc 5.000 lượt. Workflow đã lưu vẫn được giữ.

## Chọn dịch vụ cần chạy

`docker compose up -d` mặc định chỉ bật Nginx, Laravel, NestJS và React. Ba thư mục `laravel_service`, `nest_service`, `react_service` nằm cạnh thư mục `docker`. Chạy riêng n8n không cần mã nguồn của ba ứng dụng này.

| Cần chạy | Lệnh |
| --- | --- |
| Web và Redis cùng RedisInsight | `docker compose --profile redis up -d` |
| Web và Kafka cùng Kafka UI | `docker compose --profile kafka up -d` |
| Web và ClickHouse | `docker compose --profile clickhouse up -d` |
| Web và Temporal, PostgreSQL, UI, CLI | `docker compose --profile temporal up -d` |
| Web và NATS cùng NUI | `docker compose --profile nats up -d` |
| Web và n8n sau khi đã chạy setup | `docker compose --profile n8n up -d` |
| Tất cả 17 dịch vụ sau khi đã chạy setup | `docker compose --profile "*" up -d` |

Để tiết kiệm RAM, có thể chỉ định tên dịch vụ, ví dụ `docker compose up -d redis` hoặc `docker compose up -d kafka-ui`. Compose sẽ bật cả Kafka khi chạy Kafka UI. Việc đổi profile không tự dừng các container đã chạy. Dùng `docker compose stop kafka-ui kafka` để dừng riêng nhóm đó và `docker stats` để xem mức tiêu thụ.

## Cấu hình domain qua `.env`

Bạn có thể khai báo **nhiều domain** cho từng app, phân tách bằng dấu cách.

- `LARAVEL_SERVER_NAMES=laravel.local.com laravel.test`
- `NEST_SERVER_NAMES=nest.local.com nest.test`
- `REACT_SERVER_NAMES=react.local.com react.test`

Nginx lấy ba biến trên để tạo cấu hình từ [default.conf](default.conf) khi container khởi động.

## Đã tối ưu (giảm nặng máy khi dev)

- Thêm `../.dockerignore` (ở gốc `D:\Src_code\CodeChill`, vì build context của cả 3 service là `..`) để loại `node_modules`, `vendor`, `dist`, `.git`... ra khỏi build context — build nhanh hơn hẳn.
- Laravel dùng thêm named volume `laravel_vendor` cho `/var/www/laravel/vendor` (giống cách `nest_node_modules`/`react_node_modules` đang làm) để bind-mount source không đè mất `vendor/` đã build tối ưu trong image.
- Nginx chỉ mount `laravel_service/public` thay vì cả thư mục Laravel.
- `nestjs`/`reactjs` thêm `CHOKIDAR_INTERVAL=1000` để giảm tần suất polling file, đỡ tốn CPU.
- Mỗi container có giới hạn RAM, CPU và giữ tối đa 3 file log Docker, mỗi file 10 MB.

Nếu vẫn thấy nặng: đòn bẩy lớn nhất tiếp theo là chuyển project vào filesystem của **WSL2** (vd `\\wsl$\Ubuntu\home\...`) thay vì để trên ổ NTFS Windows (`D:\...`) — bind mount NTFS ⇄ Linux container qua Docker Desktop vốn chậm hơn nhiều so với bind mount trong chính WSL2.

## ClickHouse (local)

Service `clickhouse` dùng image `clickhouse/clickhouse-server:24.8`. Xem tài khoản local trong `CLICKHOUSE_USER` và `CLICKHOUSE_PASSWORD` ở `.env`. Chỉ dùng cấu hình này trong môi trường dev tin cậy.

- Database mặc định: `codechill` (tự tạo lúc container khởi tạo lần đầu qua `CLICKHOUSE_DB`).
- Từ máy Windows (DataGrip/DBeaver JDBC, curl...):
  - HTTP qua `http://localhost:8123`. Kiểm tra bằng `curl.exe http://localhost:8123/ping`, kết quả mong đợi là `Ok.`
  - Native TCP: `localhost:9001` (map từ container port `9000`; đổi sang 9001 vì host port 9000 đã bị `laravel` dùng cho php-fpm)
- Từ các container khác trong `app_network` (nestjs, laravel, django...) dùng hostname service: `clickhouse:8123` (HTTP) hoặc `clickhouse:9000` (native, port nội bộ container vẫn là 9000 như bình thường), cùng user/password ở trên.
- Dữ liệu được lưu ở volume `clickhouse_data`. Nếu đăng nhập thất bại, kiểm tra cấu hình user và log trước khi thay đổi dữ liệu.

Khởi động riêng: `docker compose up -d clickhouse`.

## Kafka (local, KRaft mode)

Dùng image chính thức `apache/kafka:3.8.0`, chạy KRaft (không cần Zookeeper, chỉ 1 container `broker+controller`). Kèm `kafka-ui` (provectuslabs) để xem topic/message qua browser.

- Web UI: http://localhost:8081
- Từ các container khác trong `app_network` (nestjs, laravel, django...): connect qua `kafka:9092`.
- Từ máy Windows (kafkajs chạy ngoài container, offset explorer...): connect qua `localhost:9094`.
  - **Lưu ý:** không dùng `localhost:9092` từ Windows — Kafka trả `advertised.listeners` là `kafka:9092` cho listener đó, hostname `kafka` không resolve được ngoài docker network nên client sẽ connect fail sau bước lấy metadata. Đây là lý do có 2 listener riêng (`PLAINTEXT` cho nội bộ, `PLAINTEXT_HOST` cho từ host).
- `KAFKA_AUTO_CREATE_TOPICS_ENABLE=true` nên code cứ produce vào topic mới là Kafka tự tạo, không cần tạo tay khi dev.
- Data lưu ở named volume `kafka_data`, restart container không mất.

Khởi động riêng: `docker compose up -d kafka kafka-ui`.
