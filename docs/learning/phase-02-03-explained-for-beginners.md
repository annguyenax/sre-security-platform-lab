# Phase 2 & Phase 3 — Giải thích cho người mới bắt đầu

Tài liệu này viết cho người **mới học DevOps/SRE/infrastructure** — đã biết Linux cơ bản
và mạng cơ bản (IP, port, `curl`...), nhưng **chưa biết** HAProxy, Prometheus, Grafana,
exporter, hay kiến trúc monitoring là gì.

Mọi số liệu, log, kết quả trong bài này đều lấy từ **evidence thật** đã lưu tại
`screenshots/phase-02/` và `screenshots/phase-03/` — không có gì bịa ra. Mỗi phần đều trỏ
lại đúng file bằng chứng để bạn có thể tự mở ra đọc.

---

# PHẦN 1 — PHASE 2: HAProxy Load Balancer

## HAProxy là gì?

HAProxy là một phần mềm **cân bằng tải (load balancer)** — nó đứng ở "cửa vào" của hệ
thống, nhận request từ client, rồi quyết định chuyển request đó cho server nào phía sau
xử lý.

Hãy tưởng tượng HAProxy như một **lễ tân nhà hàng**: khách đến cửa (client gửi request),
lễ tân không tự nấu ăn, mà dẫn khách tới một trong các bàn (server) đang trống để phục vụ.
Nếu một bàn "hỏng" (server chết), lễ tân sẽ ngừng dẫn khách tới đó và chỉ dùng các bàn còn
tốt.

Trong dự án này, HAProxy chạy trong container tên `sre-lb`, lắng nghe ở cổng `:80` (nhận
traffic thật) và `:8404` (trang thống kê + metrics — nói ở Phần 2).

## `app1`/`app2` là gì?

`app1` và `app2` là hai container backend — hai "bàn" phía sau lễ tân. Cả hai đều chạy
image `traefik/whoami`, một chương trình web cực nhỏ chỉ làm một việc: trả lời request
bằng một đoạn text ghi rõ **hostname của chính container đó**.

Đây không phải app "thật" — dự án này không viết code ứng dụng, chỉ cần một thứ đủ đơn
giản để **chứng minh HAProxy có thực sự phân phối request qua nhiều server hay không**.
Vì mỗi `whoami` trả lời bằng hostname khác nhau, ta chỉ cần nhìn vào response để biết
request vừa rồi được server nào xử lý.

Quan trọng: `app1`/`app2` **không mở port ra ngoài host** — chỉ HAProxy mới gọi được
chúng qua mạng nội bộ của Docker Compose. Client bên ngoài chỉ nói chuyện với HAProxy,
không bao giờ chạm trực tiếp vào backend.

## Docker Compose làm gì?

Docker Compose là công cụ để định nghĩa **nhiều container cùng chạy với nhau như một
nhóm**, bằng một file YAML duy nhất (`docker/docker-compose.yml`). Thay vì gõ tay từng
lệnh `docker run` phức tạp cho `lb`, `app1`, `app2`, ta chỉ cần một lệnh:

```
docker compose up -d
```

Compose sẽ tự tạo mạng nội bộ, đặt tên container, mount file cấu hình, và khởi động đúng
thứ tự. Đây là lý do cả 3 container (`sre-lb`, `sre-app1`, `sre-app2`) luôn được quản lý
và khởi động lại cùng nhau.

## Round-robin nghĩa là gì?

"Round-robin" là một cách chia việc đơn giản: request thứ 1 → server A, request thứ 2 →
server B, request thứ 3 → server A, request thứ 4 → server B... xoay vòng đều đặn.

Bằng chứng thật trong `screenshots/phase-02/curl-roundrobin.txt` — gọi `curl` 6 lần liên
tiếp:

```
Hostname: ce21af5d0be5
Hostname: be766bcf374a
Hostname: ce21af5d0be5
Hostname: be766bcf374a
Hostname: ce21af5d0be5
Hostname: be766bcf374a
```

Thấy rõ 2 hostname xen kẽ đều đặn — đúng là `app1` và `app2` thay nhau trả lời, không phải
lúc nào cũng chỉ một container xử lý.

## Health check nghĩa là gì?

Health check là việc HAProxy **tự động hỏi thăm** từng backend định kỳ: "còn sống không?"
Trong cấu hình (`docker/haproxy/haproxy.cfg`), HAProxy gửi `GET /` tới `app1:80` và
`app2:80` mỗi 2 giây (`inter 2s`). Nếu 1 backend thất bại 3 lần liên tiếp (`fall 3`),
HAProxy đánh dấu nó `DOWN` và ngừng gửi traffic tới đó. Nếu backend trả lời tốt 2 lần liên
tiếp (`rise 2`), HAProxy đánh dấu lại `UP`.

Đây chính là "cảm biến sức khỏe" giúp HAProxy biết khi nào nên tránh một server đang gặp
sự cố, mà không cần con người can thiệp.

## Failover nghĩa là gì?

Failover là khi một backend chết, hệ thống **vẫn tiếp tục phục vụ được** nhờ backend còn
lại — không có gián đoạn dịch vụ.

Bằng chứng thật trong `screenshots/phase-02/failover-test.txt`: sau khi chạy
`docker compose stop app2`, gọi `curl` 4 lần liên tiếp — **chỉ** thấy `app1` trả lời:

```
Hostname: ce21af5d0be5
Hostname: ce21af5d0be5
Hostname: ce21af5d0be5
```

Log thật của HAProxy ghi rõ:
```
Server app_back/app2 is DOWN, reason: Layer4 timeout
```

Sau khi chạy `docker compose start app2`, round-robin quay lại xen kẽ bình thường — chứng
minh backend tự "hồi phục vai trò" mà không cần khởi động lại HAProxy.

## Vì sao case backend-down trả về 503 chứ không phải 502?

Ban đầu, kế hoạch dự đoán khi cả `app1` và `app2` đều bị dừng, HAProxy sẽ trả lỗi
**502 Bad Gateway**. Nhưng khi thực sự dừng cả hai và gọi `curl`, kết quả thật (xem
`screenshots/phase-02/502-troubleshooting.txt`) là:

```
< HTTP/1.1 503 Service Unavailable
<html><body><h1>503 Service Unavailable</h1>
No server is available to handle this request.
</body></html>
```

Lý do — hai mã lỗi này nghĩa khác nhau:

| Mã lỗi | Ý nghĩa |
|---|---|
| **503 Service Unavailable** | HAProxy **không còn backend nào sống** để gửi request tới (đúng trường hợp ở đây — cả 2 container bị dừng hẳn) |
| **502 Bad Gateway** | HAProxy **có** kết nối được tới backend, nhưng backend trả lời một thứ **không hợp lệ** (không phải HTTP đúng chuẩn) — một lỗi khác, không phải "backend bị tắt" |

Đây là một bài học thật: giả định ban đầu sai, nhưng thay vì sửa lại tài liệu cho khớp với
giả định, dự án **giữ nguyên kết quả thật** và giải thích tại sao nó khác — đúng tinh thần
"không bịa bằng chứng."

## Evidence files chứng minh gì?

| File | Chứng minh |
|---|---|
| `docker-version.txt` | Docker/Docker Compose đã cài đúng phiên bản |
| `compose-ps.txt` | Cả 3 container (`sre-lb`, `sre-app1`, `sre-app2`) đang `Up` |
| `curl-roundrobin.txt` | Round-robin hoạt động thật (xen kẽ 2 hostname) |
| `haproxy-stats.txt` | Trang thống kê HAProxy xác nhận cả 2 backend `UP`, đếm đúng số request |
| `ss-tulnp-phase2.txt` | Cổng `:80` và `:8404` thực sự đang lắng nghe |
| `cross-host-curl.txt` | Gọi từ máy khác (Windows host, `sre-node-2`) vẫn tới được HAProxy — không chỉ hoạt động trên `localhost` |
| `failover-test.txt` | Failover hoạt động thật khi tắt 1 backend |
| `haproxy-logs.txt` | Log nội bộ HAProxy xác nhận trạng thái tải lên/xuống |
| `502-troubleshooting.txt` | Case backend-down tái hiện thật, cho kết quả 503 (không phải 502 như dự đoán) |

## Sơ đồ luồng request — Phase 2

```
        Client (curl / trình duyệt)
                    │
                    │  GET http://sre-node-1/
                    ▼
        ┌─────────────────────────┐
        │   HAProxy  (sre-lb)       │   :80  ← nhận traffic thật
        │   thuật toán: round-robin │   :8404 ← trang thống kê + metrics
        └─────────────┬─────────────┘
                       │
          ┌────────────┴────────────┐
          ▼                         ▼
   ┌─────────────┐           ┌─────────────┐
   │   app1        │           │   app2        │   traefik/whoami
   │   :80 (nội bộ)│           │   :80 (nội bộ)│   không lộ ra ngoài host
   └─────────────┘           └─────────────┘
```

---

# PHẦN 2 — PHASE 3: Monitoring (Prometheus + Grafana + Exporter)

## Prometheus là gì?

Prometheus là một hệ thống **thu thập và lưu trữ số liệu (metrics)** theo thời gian. Nó
không tự "biết" máy chủ đang khỏe hay yếu — nó chỉ định kỳ **đi hỏi** các nguồn dữ liệu
(gọi là "exporter") "hiện tại số liệu của bạn là bao nhiêu?", rồi lưu lại kèm mốc thời
gian, để sau này vẽ biểu đồ hoặc cảnh báo.

Trong dự án, Prometheus chạy trên `sre-node-2`, cổng `:9090`, dạng **service hệ thống**
(`systemctl status prometheus`), không phải Docker.

## Grafana là gì?

Grafana là công cụ **vẽ biểu đồ** từ dữ liệu Prometheus đã lưu. Bản thân Grafana không đo
đạc gì cả — nó chỉ hỏi Prometheus "cho tôi xem dữ liệu X trong 30 phút qua" rồi vẽ thành
đồ thị đẹp, dễ nhìn.

Trong dự án, Grafana chạy trên `sre-node-2`, cổng `:3000`, cũng là service hệ thống. Ta đã
tạo 1 dashboard tên **"SRE Lab Overview"** với 6 panel (xem `monitoring/grafana-dashboard.json`).

## `node_exporter` là gì?

`node_exporter` là một chương trình nhỏ chạy **trên chính máy chủ cần theo dõi**, có nhiệm
vụ đọc các số liệu hệ thống (CPU, RAM, ổ đĩa, mạng...) và "phơi bày" (expose) chúng ở dạng
mà Prometheus hiểu được, qua HTTP, tại `/metrics`.

Nói đơn giản: `node_exporter` giống một **cảm biến đo nhiệt độ** gắn trên máy — nó không
tự gửi dữ liệu đi đâu cả, nó chỉ đứng đó và trả lời khi có ai hỏi (`curl` hoặc Prometheus).

Dự án có **2 `node_exporter`**, chạy khác cách trên mỗi node (xem giải thích bên dưới).

## HAProxy `/metrics` là gì?

HAProxy 2.8 (phiên bản đang dùng) có sẵn tính năng "xuất số liệu kiểu Prometheus" — chỉ
cần bật một dòng cấu hình:

```
http-request use-service prometheus-exporter if { path /metrics }
```

Sau khi bật, gọi `curl http://sre-node-1:8404/metrics` sẽ trả về số liệu như: bao nhiêu
request đã qua, backend nào đang `UP`/`DOWN`, bao nhiêu session đang mở cho `app1`/`app2`...
— dùng chung cổng `:8404` với trang thống kê cũ (`/stats`), chỉ thêm đường dẫn `/metrics`
mới.

## Scrape target nghĩa là gì?

"Scrape" nghĩa là hành động Prometheus **chủ động đi lấy** số liệu (khác với việc exporter
tự gửi tới). Một "target" là **một địa chỉ cụ thể** mà Prometheus được cấu hình để ghé qua
định kỳ (mặc định 15 giây/lần).

Dự án có đúng 4 target, khai báo trong `prometheus.yml`:

| Tên job | Địa chỉ | Lấy số liệu gì |
|---|---|---|
| `prometheus` | `localhost:9090` | Prometheus tự theo dõi chính nó |
| `node_sre_node_1` | `192.168.56.11:9100` | CPU/RAM/disk/network của `sre-node-1` |
| `node_sre_node_2` | `192.168.56.12:9100` | CPU/RAM/disk/network của `sre-node-2` |
| `haproxy` | `192.168.56.11:8404` | Số liệu tải/backend của HAProxy |

## Target UP/DOWN nghĩa là gì?

Sau mỗi lần "ghé qua" một target, Prometheus tự đánh giá:
- **`up`** — target trả lời được (HTTP 200 + đúng định dạng) → dữ liệu mới được lưu lại.
- **`down`** — target không trả lời được (timeout, connection refused, sai định dạng...) →
  Prometheus **không có dữ liệu mới** từ target đó, và tự ghi lại lý do lỗi
  (`lastError`).

Đây chính là cơ chế "tự phát hiện sự cố" của Prometheus — không cần ai báo, nó tự biết một
nguồn dữ liệu vừa biến mất.

## Vì sao `node_exporter` trên `sre-node-1` chạy Docker, còn Prometheus/Grafana trên `sre-node-2` chạy native (systemd)?

Đây là một quyết định có chủ đích, không phải ngẫu nhiên:

- **`sre-node-1` đã có sẵn Docker** (từ Phase 2, để chạy HAProxy/app1/app2) — nên thêm 1
  container `node_exporter` nữa là tận dụng công cụ đã có, không cần cài gì mới.
- **`sre-node-2` chưa có Docker.** Nếu chỉ để chạy 3 service (Prometheus, Grafana,
  `node_exporter`) mà phải cài thêm cả Docker, đó là một "cỗ máy" mới không cần thiết
  cho một node chỉ làm nhiệm vụ quan sát. Ubuntu đã có sẵn gói `prometheus` và
  `prometheus-node-exporter` cài qua `apt`, tự động chạy như **systemd service**
  (`systemctl status prometheus`) — không cần Docker.
- Việc này còn giúp thể hiện **2 kỹ năng khác nhau** trong cùng dự án: quản lý container
  (Phase 2) và quản lý service Linux qua `systemd` (Phase 3) — thay vì lặp lại một cách
  làm ở mọi nơi.

## Target-down test chứng minh gì?

Đây là bài kiểm tra quan trọng nhất của Phase 3: **chủ động** dừng `node_exporter` trên
`sre-node-2` (`sudo systemctl stop prometheus-node-exporter`) để xem Prometheus có phát
hiện đúng không.

Bằng chứng thật trong `screenshots/phase-03/target-down-test.txt`:

```
"job":"node_sre_node_2"
"health":"down"
"lastError":"Get \"http://192.168.56.12:9100/metrics\": dial tcp 192.168.56.12:9100: connect: connection refused"
```

Trong khi đó, **3 target còn lại vẫn `"health":"up"`** — chứng minh sự cố chỉ ảnh hưởng
đúng 1 nguồn, không làm sập cả hệ thống giám sát.

Sau khi khởi động lại (`sudo systemctl start prometheus-node-exporter`), bằng chứng trong
`target-recovery-test.txt` cho thấy target quay lại `"health":"up"`, `"lastError":""` —
**tự phục hồi trong vòng 1 chu kỳ scrape (15 giây)**, không cần khởi động lại Prometheus.

Đây là điều đáng nhớ nhất: **monitoring tốt không chỉ là "có biểu đồ đẹp"**, mà là khi có
sự cố thật, hệ thống phải tự phát hiện đúng, cô lập đúng, và tự hết báo lỗi khi sự cố qua
đi — không cần con người can thiệp vào phía Prometheus.

## Sơ đồ luồng số liệu (metrics) — Phase 3

```
        sre-node-1 (192.168.56.11)                     sre-node-2 (192.168.56.12)
   ┌─────────────────────────────┐                ┌─────────────────────────────┐
   │  node_exporter (Docker)       │  scrape :9100  │   Prometheus (systemd) :9090  │
   │   :9100                       │◄───────────────┤   (đi "hỏi thăm" 4 target      │
   │                               │                │    mỗi 15 giây)                │
   │  HAProxy /metrics (:8404)     │  scrape :8404  │                                │
   │   (bật thêm trên container    │◄───────────────┤   node_exporter (systemd)      │
   │    sre-lb đã có từ Phase 2)   │                │    :9100 (tự giám sát chính nó)│
   └─────────────────────────────┘                │                                │
                                                    │   Grafana (systemd) :3000      │
                                                    │    đọc dữ liệu từ Prometheus,   │
                                                    │    vẽ thành 6 biểu đồ            │
                                                    └─────────────────────────────┘
```

---

# PHẦN 3 — Sơ đồ luồng xử lý sự cố (troubleshooting)

Khi có vấn đề ("client báo lỗi/chậm"), đây là thứ tự kiểm tra hợp lý từ ngoài vào trong:

```
   Client báo lỗi / chậm
          │
          ▼
   ① HAProxy (:80) trả lời gì?
      ├─ 200 OK             → không phải lỗi ở LB, kiểm tra tiếp phía dưới
      ├─ 503 Service Unavail→ HAProxy còn sống, nhưng KHÔNG CÒN backend nào khỏe
      └─ Không trả lời gì   → HAProxy có thể đã chết → docker compose ps
          │
          ▼
   ② Backend app1/app2 có đang chạy không?
      docker compose ps   → xem trạng thái Up/Exited
      docker logs sre-lb  → xem HAProxy tự ghi nhận backend nào DOWN, vì sao (Layer4/Layer7)
          │
          ▼
   ③ node_exporter / HAProxy /metrics có trả lời không?
      curl :9100/metrics   (node_exporter)
      curl :8404/metrics   (HAProxy)
      → nếu không trả lời: có thể container/service đã chết, hoặc bị chặn mạng
          │
          ▼
   ④ Prometheus có thấy target đó "up" không?
      curl :9090/api/v1/targets
      → "health":"down" + lastError cho biết chính xác lý do (timeout, connection refused...)
          │
          ▼
   ⑤ Grafana có hiển thị đúng không?
      → nếu Prometheus đã "down" ở bước ④, panel Grafana cũng sẽ trống/"No data" —
        đây là hệ quả, KHÔNG PHẢI nguyên nhân gốc. Đừng debug Grafana trước khi
        chắc chắn bước ③-④ đã ổn.
```

Nguyên tắc chung: **luôn đi từ trong ra ngoài theo đúng thứ tự phụ thuộc** — không đoán mò,
không sửa Grafana trước khi biết chắc Prometheus/exporter có vấn đề hay không.

---

# PHẦN 4 — Cách giải thích trong phỏng vấn

## Trả lời 30 giây

> "Tôi dựng một load balancer HAProxy trước 2 backend, chứng minh nó tự chia đều traffic
> (round-robin) và tự chuyển traffic khi 1 backend chết (failover) bằng bằng chứng thật,
> không chỉ lý thuyết. Sau đó tôi thêm Prometheus + Grafana để theo dõi cả 2 máy chủ và
> chính HAProxy, và chủ động tắt một cảm biến giám sát để chứng minh hệ thống tự phát
> hiện và tự phục hồi khi sự cố qua đi."

## Trả lời 2 phút

> "Ở Phase 2, tôi dùng Docker Compose để chạy HAProxy làm load balancer trước 2 container
> backend (`app1`, `app2`), dùng thuật toán round-robin và health check HTTP để HAProxy tự
> biết backend nào còn sống. Tôi chứng minh round-robin hoạt động bằng cách gọi `curl`
> nhiều lần liên tiếp và thấy 2 hostname xen kẽ nhau — không chỉ tin vào cấu hình, mà nhìn
> vào output thật. Tôi cũng chủ động tắt cả 2 backend để xem HAProxy phản ứng ra sao — kết
> quả thật là lỗi 503, không phải 502 như tôi dự đoán ban đầu, và tôi giữ nguyên kết quả
> thật đó trong tài liệu thay vì sửa cho khớp giả định.
>
> Ở Phase 3, tôi thêm Prometheus và Grafana để giám sát. Điểm tôi chủ động thiết kế khác
> nhau: `node_exporter` trên node đã có Docker thì chạy bằng Docker, còn Prometheus/Grafana
> trên node chưa có Docker thì tôi chọn cài native qua `systemd`, tránh phải cài thêm cả
> Docker chỉ để chạy 3 service giám sát. Tôi cũng bật tính năng xuất số liệu Prometheus có
> sẵn trong HAProxy thay vì dùng thêm 1 công cụ riêng để dịch dữ liệu. Cuối cùng, tôi chủ
> động tắt một `node_exporter` để xem Prometheus có phát hiện đúng không — kết quả là
> target đó chuyển 'down' với lỗi connection refused rõ ràng, 3 target còn lại không bị
> ảnh hưởng, và khi tôi bật lại, nó tự phục hồi trong vòng 15 giây mà không cần khởi động
> lại Prometheus."

## Câu hỏi thường gặp

**Hỏi: Vì sao chọn HAProxy chứ không phải Nginx?**
Đáp: HAProxy là công cụ chuyên biệt cho load balancing, có sẵn trang thống kê và cấu hình
health check tường minh — dễ chứng minh và giải thích hơn so với việc cấu hình Nginx làm
việc tương tự.

**Hỏi: `app1`/`app2` có phải ứng dụng thật không?**
Đáp: Không — đây là dự án hạ tầng, không phải phát triển ứng dụng, nên tôi dùng
`traefik/whoami`, một image có sẵn chỉ để trả về hostname của chính nó, đủ để chứng minh
load balancing hoạt động mà không cần viết code.

**Hỏi: Sự khác biệt giữa 502 và 503 là gì?**
Đáp: 503 nghĩa là "không còn server nào khả dụng" (đúng khi cả 2 backend bị tắt hẳn). 502
nghĩa là "có kết nối được tới server, nhưng server trả lời không hợp lệ" — một lỗi khác,
không phải lỗi "server đã tắt".

**Hỏi: Prometheus và Grafana khác nhau ở đâu?**
Đáp: Prometheus thu thập và lưu số liệu; Grafana chỉ đọc lại số liệu đó và vẽ biểu đồ.
Grafana không tự đo đạc gì cả.

**Hỏi: Làm sao biết node_exporter trong Docker thật sự đọc đúng máy thật, không phải chỉ
đọc trong container?**
Đáp: Container mặc định có "thế giới riêng" (namespace riêng) — nếu chỉ chạy bình thường,
nó sẽ báo cáo CPU/disk của chính nó, không phải của máy ảo. Tôi phải cấu hình thêm
`network_mode: host`, `pid: host`, mount `/` của máy thật vào `/host` trong container, và
chỉ định `--path.rootfs=/host` để nó đọc đúng dữ liệu thật. Tôi xác nhận bằng cách kiểm tra
metric `node_uname_info` trả về đúng tên host thật (`sre-node-1`), không phải ID container.

**Hỏi: Vì sao lại chủ động tắt một service để test thay vì chỉ tin là nó chạy đúng?**
Đáp: Vì "cài xong và service đang chạy" không chứng minh được hệ thống giám sát *phát hiện
lỗi* đúng cách. Chỉ khi tôi chủ động gây lỗi thật và xem hệ thống phản ứng ra sao, tôi mới
thực sự tin — và có bằng chứng thật để trình bày, không chỉ là lời khẳng định suông.

---

# PHẦN 5 — Lệnh cần nhớ

| Lệnh | Dùng để làm gì |
|---|---|
| `docker compose ps` | Xem trạng thái các container (Up/Exited) trong 1 project Compose |
| `curl http://localhost/` | Gọi thử tới HAProxy — xem backend nào trả lời (dùng lặp lại để thấy round-robin) |
| `curl "http://localhost:8404/stats;csv"` | Xem trang thống kê HAProxy dạng CSV (đếm request, trạng thái UP/DOWN từng backend) |
| `curl http://localhost:8404/metrics` | Xem số liệu HAProxy dạng Prometheus (sau khi đã bật tính năng exporter) |
| `systemctl status prometheus --no-pager` | Kiểm tra service Prometheus có đang chạy không (native, không cần Docker) |
| `systemctl status grafana-server --no-pager` | Kiểm tra service Grafana |
| `systemctl status prometheus-node-exporter --no-pager` | Kiểm tra service `node_exporter` (bản native trên `sre-node-2`) |
| `curl http://localhost:9090/api/v1/targets` | Hỏi Prometheus: "hiện tại các target của mày đang up hay down?" — lệnh quan trọng nhất để chẩn đoán monitoring |

---

# PHẦN 6 — Phase 4 preview: Logging (chuẩn bị, chưa triển khai)

Phase 4 (đang ở bước **lập kế hoạch**, chưa cài gì) sẽ thêm **log tập trung** vào hệ
thống, dùng **Loki + Grafana Alloy** (không dùng Promtail vì Promtail đã EOL năm 2026).

Khác biệt cốt lõi so với Phase 3: Phase 3 thu thập **metric** (con số đo theo thời gian,
ví dụ CPU 45%); Phase 4 thu thập **log** (dòng text mô tả một sự kiện cụ thể, ví dụ "lúc
10:03:05, HAProxy nhận request GET / và trả về 200"). Metric cho biết **có chuyện gì đang
xảy ra**; log cho biết **chuyện gì đã thực sự xảy ra**, chi tiết đến từng dòng — đây là lý
do log quan trọng cho RCA (phân tích nguyên nhân gốc): metric giúp phát hiện sự cố nhanh,
log giúp tìm ra vì sao.

Kiến trúc dự kiến: `Alloy` (chạy trên cả 2 node — Docker trên `sre-node-1`, native
`systemd` trên `sre-node-2`) đọc log từ container (`sre-lb`, `sre-app1`, `sre-app2`) và từ
system journal, gắn nhãn (label) đơn giản (`node`, `job`, `service`, `compose_project`),
rồi **đẩy** (push) log đó tới `Loki` chạy trên `sre-node-2` (`:3100`). `Grafana` (đã có từ
Phase 3) chỉ cần thêm 1 datasource Loki để xem log ngay trong cùng giao diện đã quen.

Xem chi tiết đầy đủ (kiến trúc, port, nhãn, giới hạn lưu trữ do ổ đĩa có hạn, kịch bản
troubleshooting) tại [`logging/phase-04-plan.md`](../../logging/phase-04-plan.md). Tài
liệu này sẽ được cập nhật thêm phần Phase 4 chi tiết khi Phase 4 thực sự triển khai xong
(Phase 4B), giống cách Phase 2/3 đã được viết ở trên.

---

# PHẦN 7 — Phase 5 preview: DNS + đồng bộ giờ (chuẩn bị, chưa triển khai)

Phase 5 (đang ở bước **lập kế hoạch**, chưa cài gì) gộp chung 2 việc: dựng **DNS nội bộ**
(dùng `dnsmasq`, không dùng `bind9` vì quá phức tạp so với nhu cầu lab 2 máy) và **đồng bộ
giờ** giữa 2 node (dùng `chrony`, không dùng `systemd-timesyncd` mặc định).

**Vì sao cần DNS?** Hiện tại các file cấu hình (`haproxy.cfg`, `prometheus.yml`, config
của Alloy) đều ghi thẳng địa chỉ IP (`192.168.56.11`, `192.168.56.12`). DNS giúp thay các
con số khó nhớ đó bằng tên dễ hiểu — ví dụ `grafana.lab` thay vì `192.168.56.12:3000` —
giống như dùng danh bạ điện thoại thay vì phải nhớ dãy số.

**Vì sao cần đồng bộ giờ?** Ở Phase 4, chúng ta đã ghép đúng 1 dòng log của HAProxy (ghi
trên `sre-node-1`) với thời điểm tương ứng trên `sre-node-2` — việc này chỉ đúng nếu đồng
hồ 2 máy khớp nhau. Thực tế, lab này **đã từng bị tắt cả 2 VM** trước Phase 4B — đây chính
xác là tình huống dễ làm đồng hồ máy ảo bị lệch giờ. Nếu giờ lệch, khi điều tra sự cố
(RCA) ghép log từ nhiều máy, thứ tự sự kiện có thể hiện sai — dù thực tế xảy ra cùng lúc.

Tên DNS dự kiến: `sre-node-1.lab`, `sre-node-2.lab`, `sre-lb.lab`, `prometheus.lab`,
`grafana.lab`, `loki.lab` — tất cả đều trỏ về `sre-node-1`/`sre-node-2` như đã dùng từ
Phase 1. DNS server (`dnsmasq`) sẽ chạy trên `sre-node-2`, đúng vai trò "node lõi" đã định
từ đầu dự án.

Xem chi tiết đầy đủ tại
[`architecture/phase-05-dns-time-plan.md`](../../architecture/phase-05-dns-time-plan.md).

---

# PHẦN 8 — Phase 7 preview: Tự động hóa bằng Bash/Python (chuẩn bị, chưa triển khai)

Phase 7 (đang ở bước **lập kế hoạch**, chưa viết script nào) sẽ gộp các lệnh kiểm tra thủ
công đã làm suốt từ Phase 2 tới Phase 5 (kiểm tra Docker, Prometheus, Loki, DNS, giờ...)
thành vài **script tự động** — chạy 1 lệnh thay vì gõ hàng chục lệnh SSH mỗi lần muốn biết
"hệ thống có ổn không."

**Bash** dùng để SSH vào 2 VM kiểm tra Docker/systemd/DNS/giờ (vì những thứ này chỉ xem
được khi đứng trên đúng máy). **Python** dùng để gọi thẳng API của Prometheus/Loki qua
mạng (không cần SSH, vì 2 dịch vụ này có sẵn "cửa API" trả JSON). Python sẽ chỉ dùng thư
viện có sẵn (không cài thêm `requests`) để tránh phải cài đặt thêm gì.

Một điểm quan trọng: script sẽ chạy **từ máy Windows** (giống mọi thao tác từ đầu dự án
tới giờ), nhưng máy Windows **chưa** biết phân giải tên `.lab` (bước đó là tùy chọn, đã bỏ
qua ở Phase 5) — nên phần kiểm tra liên quan tên `.lab` phải chạy qua SSH vào 1 trong 2 VM.

Xem chi tiết đầy đủ tại
[`automation/phase-07-plan.md`](../../automation/phase-07-plan.md).

---

# PHẦN 9 — Phase 8 preview: Ansible (chuẩn bị, chưa triển khai)

Phase 8 (đang ở bước **lập kế hoạch**, chưa cài Ansible) sẽ dùng **Ansible** — một công cụ
tự động hóa quản lý nhiều máy chủ — để **kiểm tra** (không phải sửa) trạng thái của cả 2
VM cùng lúc.

**Khác gì với Bash script ở Phase 7?** Ở Phase 7, mỗi script tự viết logic SSH và tự
`grep` kết quả. Ansible thì khác: bạn chỉ cần khai báo "danh sách máy chủ" (gọi là
inventory) và "muốn kiểm tra gì trên nhóm máy nào", Ansible tự lo phần kết nối và chạy
lệnh — không cần tự viết vòng lặp SSH cho từng máy.

**Vì sao chưa để Ansible tự sửa cấu hình?** Vì hệ thống hiện tại (Phase 2 đến Phase 5)
đang chạy tốt, đã được dựng và kiểm tra kỹ bằng tay. Nếu để Ansible ngay lập tức "sửa"
cấu hình mà chẳng may viết sai, nó có thể làm hỏng thứ đang chạy ổn định. Vì vậy Phase 8
sẽ bắt đầu bằng phần an toàn: chỉ **đọc và kiểm tra** trạng thái (Docker, Prometheus,
Grafana, Loki, dnsmasq, chrony, DNS `.lab`), chưa để nó thay đổi bất cứ thứ gì.

Máy điều khiển Ansible dự kiến là `sre-node-2` — vai trò này đã được đặt tên từ Phase 1,
trước khi Ansible được thiết kế chi tiết.

Xem chi tiết đầy đủ tại [`ansible/phase-08-plan.md`](../../ansible/phase-08-plan.md).

---

# PHẦN 10 — Phase 9 preview: Làm cứng hệ điều hành (chuẩn bị, chưa triển khai)

Phase 9 (đang ở bước **lập kế hoạch**, chưa chạy lệnh nào) sẽ rà soát và "làm cứng"
(hardening) 2 máy ảo — nghĩa là thu hẹp những gì có thể bị tấn công: tắt bớt dịch vụ
không cần, đóng bớt cổng mạng thừa, giới hạn quyền truy cập.

**Vì sao phải cẩn thận đặc biệt ở phase này?** Vì SSH là **con đường duy nhất** để quản lý
2 máy ảo — không có màn hình cắm trực tiếp. Nếu lỡ tắt đăng nhập bằng mật khẩu trước khi
chắc chắn đăng nhập bằng khóa SSH hoạt động, hoặc bật tường lửa mà quên cho phép cổng 22
(SSH) trước, có thể sẽ **không còn cách nào vào lại máy ảo đó nữa**.

Vì vậy Phase 9 chia làm 3 bước nhỏ, bước sau chỉ bắt đầu khi bước trước đã xong: **9A**
(lập kế hoạch — đang làm), **9B** (chỉ kiểm tra, không sửa gì cả — xem cổng nào đang mở,
dịch vụ nào đang chạy, cấu hình SSH ra sao), **9C** (chỉ sửa những gì audit ở 9B thực sự
cho thấy cần thiết, sửa từng thứ một, luôn kiểm tra lại bằng script Phase 7 và Ansible
Phase 8 trước và sau mỗi lần sửa).

Xem chi tiết đầy đủ tại [`hardening/phase-09-plan.md`](../../hardening/phase-09-plan.md).

---

# PHẦN 11 — Phase 9D preview: Lên kế hoạch tường lửa UFW (chuẩn bị, chưa bật)

Sau khi đã tắt đăng nhập SSH bằng mật khẩu (Phase 9C, đã làm thật), bước tiếp theo là lên
kế hoạch cho **tường lửa** (firewall, dùng công cụ UFW) — nhưng **chưa bật**, chỉ mới viết
kế hoạch ra giấy.

**Tường lửa là gì?** Giống như 1 người gác cổng: quyết định traffic mạng nào được phép đi
vào máy chủ, traffic nào bị chặn. Không có tường lửa, mọi cổng đang mở đều trả lời bất kỳ
ai gõ cửa.

**Vì sao đây là bước rủi ro cao nhất từ trước đến giờ?** Vì bật tường lửa sai 1 chút có
thể chặn luôn cả SSH (đường quản lý duy nhất), lẫn Prometheus, Grafana, Loki, DNS — tất cả
cùng lúc, không như Phase 9C chỉ ảnh hưởng đến 1 cách đăng nhập. Vì vậy quy tắc quan trọng
nhất: **luôn cho phép cổng 22 (SSH) trước, xác nhận chắc chắn, rồi mới bật tường lửa** —
không bao giờ làm ngược lại.

Kế hoạch cũng quy định: làm **từng máy một** (không làm cả 2 cùng lúc), luôn giữ 1 phiên
SSH cũ đang mở, mở phiên SSH mới để xác nhận vẫn vào được trước khi đóng phiên cũ, và luôn
chạy lại `health-check.sh` (Phase 7) + Ansible (Phase 8) trước và sau mỗi máy.

Xem chi tiết đầy đủ tại [`hardening/firewall-plan.md`](../../hardening/firewall-plan.md).

---

# PHẦN 12 — Phase 10 preview: Báo cáo RCA (chuẩn bị, chưa viết báo cáo)

Sau khi hoàn tất Phase 9 (làm cứng hệ thống), Phase 10 sẽ biến những phát hiện thật đã
gặp trong suốt dự án (Phase 2 đến Phase 9) thành **báo cáo RCA** (Root Cause Analysis —
phân tích nguyên nhân gốc rễ) — dạng tài liệu nhà tuyển dụng/người phỏng vấn dễ đọc nhất.

**RCA khác gì với các file "troubleshooting case" đã có?** File troubleshooting (case-01
đến case-08) giống "cẩm nang sửa lỗi" — liệt kê mọi nguyên nhân có thể, cách kiểm tra
từng bước. Báo cáo RCA thì kể lại **một sự cố cụ thể đã xảy ra thật**, theo mốc thời
gian, ngắn gọn hơn nhiều, kết thúc bằng "sẽ làm gì để không lặp lại."

Phase 10 chọn ra 6 câu chuyện thật mạnh nhất trong dự án (ví dụ: HAProxy trả về 503 thay
vì 502 như dự đoán; log bị thiếu lại tự khôi phục sau khi Alloy khởi động lại; 1 dòng
lệnh `grep` vô tình khớp nhầm thông báo lỗi SSH) để viết thành báo cáo — mỗi báo cáo đều
phải nói thật cả phần "dự đoán đúng" lẫn phần "thực tế khác với dự đoán," không tô hồng.

Xem chi tiết đầy đủ tại [`rca/phase-10-plan.md`](../../rca/phase-10-plan.md).

---

# PHẦN 13 — Phase 11 preview: Đóng gói cuối cùng cho CV và phỏng vấn (chuẩn bị)

Sau khi hoàn tất mọi phần kỹ thuật (Phase 2 đến Phase 10), Phase 11 **không xây dựng
thêm gì** — mục tiêu là biến toàn bộ dự án thành tài liệu mà nhà tuyển dụng và người
phỏng vấn thực sự sẽ đọc: README cuối cùng, vài dòng CV, kịch bản demo (2 phút / 5 phút /
đào sâu), bộ câu hỏi-đáp phỏng vấn, và một bản tự đánh giá thẳng thắn về những gì dự án
**chưa** làm được.

**Vì sao chưa viết lại README ngay?** Vì Phase 11A chỉ lên khung — quyết định README sẽ
có phần nào, quy tắc chất lượng ra sao (không nói "production-ready," không nhận là dùng
Kubernetes/cloud nếu chưa dùng) — trước khi thực sự viết nội dung cuối cùng ở Phase 11B.

Một phát hiện thật thú vị trong lúc lên kế hoạch: sơ đồ kiến trúc gốc
(`architecture/ascii-diagram.md`) vẫn còn liệt kê các lựa chọn cũ (Nginx, bind9,
Promtail) thay vì công cụ thật sự đã chọn (HAProxy, dnsmasq, Grafana Alloy) — một khoảng
cách "kế hoạch ban đầu vs. thực tế đã xây" cần sửa ở Phase 11B.

Xem chi tiết đầy đủ tại [`docs/phase-11-plan.md`](../phase-11-plan.md).

---

## Bằng chứng gốc (không tự diễn giải thêm)

Toàn bộ nội dung phía trên tham chiếu tới các file thật sau, đã commit trong repo:

- `screenshots/phase-02/` — `docker-version.txt`, `compose-ps.txt`, `curl-roundrobin.txt`,
  `haproxy-stats.txt`, `ss-tulnp-phase2.txt`, `cross-host-curl.txt`, `failover-test.txt`,
  `haproxy-logs.txt`, `502-troubleshooting.txt`
- `screenshots/phase-03/` — `node-exporter-node1.txt`, `node-exporter-node2.txt`,
  `haproxy-metrics.txt`, `systemctl-status-node2.txt`,
  `prometheus-grafana-health-node2.txt`, `prometheus-targets.txt`,
  `prometheus-targets-raw.txt`, `grafana-datasource-health.txt`,
  `grafana-dashboard-export.txt`, `grafana-panel-queries-verify.txt`,
  `target-down-test.txt`, `target-recovery-test.txt`,
  `final-health-check-node1.txt`, `compose-ps-phase03-partial.txt`

Xem thêm phân tích kỹ thuật chi tiết hơn (không dành cho người mới) tại
[`AGENT_PROGRESS.md`](../../AGENT_PROGRESS.md), [`DECISIONS.md`](../../DECISIONS.md), và
[`INTERVIEW_NOTES.md`](../../INTERVIEW_NOTES.md).
