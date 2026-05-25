# RedPulse 阿里云部署指南（Windows Server 2022）

## 服务器信息

- 公网 IP：**114.55.97.114**
- 操作系统：Windows Server 2022 数据中心版
- 规格：2核 4GiB

## 架构

```
手机 App (iOS)
      ↕ HTTP
114.55.97.114
  ├── Nginx for Windows :80  → 转发 API + 托管落地页
  └── FastAPI (uvicorn) :8000
      ↕
MySQL（直接装在本机，Navicat 本地连接）
```

---

## 第一步：远程登录服务器

在阿里云控制台点击「**远程连接**」→ VNC 或者用 **Windows 自带远程桌面**：

- Windows 键 → 搜索「远程桌面连接」
- 地址填：`114.55.97.114`
- 用户名：`Administrator`，密码是你设的实例密码

---

## 第二步：开放安全组端口

在阿里云控制台 → 网络与安全组 → 安全组规则，**添加入方向规则**：

| 协议 | 端口 | 来源 | 说明 |
|------|------|------|------|
| TCP | 80 | 0.0.0.0/0 | HTTP |
| TCP | 443 | 0.0.0.0/0 | HTTPS（后续配）|
| TCP | 3306 | 你的Mac公网IP | Navicat 连 MySQL |

---

## 第三步：安装 MySQL（在服务器上操作）

1. 打开服务器的浏览器，下载 **MySQL Community Server 8.0**
   - 下载地址：`dev.mysql.com/downloads/mysql/`
   - 选择 Windows (x86, 64-bit), MSI Installer

2. 安装时选择 **Developer Default**，记住设置的 root 密码

3. 安装完后用 MySQL Workbench 或命令行创建数据库：
   ```sql
   CREATE DATABASE redpulse CHARACTER SET utf8mb4;
   ```

4. **在 Mac 上用 Navicat 连接**：
   - 主机：`114.55.97.114`
   - 端口：`3306`
   - 用户名：`root`
   - 密码：你设的 MySQL 密码
   > 注意：需要先在阿里云安全组里放开你 Mac 的公网 IP → 3306 端口

---

## 第四步：安装 Python 3.11（在服务器上操作）

1. 下载：`python.org/downloads/release/python-3119/`
   - 选 `Windows installer (64-bit)`

2. 安装时 **必须勾选 "Add Python to PATH"**

3. 验证安装（在 PowerShell 里）：
   ```powershell
   python --version
   ```

---

## 第五步：上传后端代码

**方法：用 WinSCP（推荐）或者压缩包**

### 方法 A：WinSCP（图形界面上传，最简单）
1. 在你的 Mac 上安装 Cyberduck 或用命令行 scp
2. 或者在服务器上直接从 GitHub 下载（如果代码已推送到 GitHub）

### 方法 B：在 Mac 上压缩后上传
```bash
# 在 Mac 终端执行
cd /Users/dengting/Desktop/RedPulse
zip -r backend.zip backend/

# 用 scp 上传（Windows Server 支持 SSH，需要先在服务器开启 OpenSSH）
scp backend.zip Administrator@114.55.97.114:C:\redpulse\
```

### 方法 C：在服务器上直接建文件（适合小项目）
在服务器上打开 PowerShell，手动创建目录和文件：
```powershell
New-Item -ItemType Directory -Path C:\redpulse\backend -Force
```
然后用记事本或 VS Code 粘贴代码内容。

---

## 第六步：安装 Python 依赖（在服务器 PowerShell 中执行）

```powershell
# 进入后端目录
cd C:\redpulse\backend

# 创建虚拟环境
python -m venv venv

# 激活虚拟环境
.\venv\Scripts\Activate.ps1

# 安装依赖
pip install -r requirements.txt
```

---

## 第七步：配置 .env 文件

在 `C:\redpulse\backend\` 目录下创建 `.env` 文件（复制 `.env.example` 改名）：

```
DATABASE_URL=mysql+pymysql://root:你的MySQL密码@127.0.0.1:3306/redpulse
JWT_SECRET_KEY=随机长字符串比如RedPulse2026SecretKey!@#
KIMI_API_KEY=sk-你的Kimi密钥
KIMI_MODEL=moonshot-v1-8k
DEBUG=false
```

---

## 第八步：测试运行

```powershell
cd C:\redpulse\backend
.\venv\Scripts\Activate.ps1
uvicorn app.main:app --host 127.0.0.1 --port 8000
```

浏览器打开 `http://127.0.0.1:8000/health`，看到 `{"status":"ok"}` 说明成功。

---

## 第九步：安装 Nginx for Windows

1. 下载：`nginx.org/en/download.html` → `nginx/Windows-1.26.x`（Stable version）
2. 解压到 `C:\nginx\`
3. 替换配置文件 `C:\nginx\conf\nginx.conf`：

```nginx
worker_processes  1;
events { worker_connections 1024; }

http {
    include mime.types;

    server {
        listen 80;
        server_name _;

        # 落地页
        root C:/redpulse/web;
        index index.html;

        # API 反向代理
        location /v1/ {
            proxy_pass http://127.0.0.1:8000;
            proxy_set_header Host $host;
            proxy_read_timeout 60s;
        }

        location /health {
            proxy_pass http://127.0.0.1:8000;
        }

        location /docs {
            proxy_pass http://127.0.0.1:8000;
        }

        location / {
            try_files $uri $uri/ /index.html;
        }
    }
}
```

4. 上传落地页：
```powershell
New-Item -ItemType Directory -Path C:\redpulse\web -Force
# 把 web/index.html 复制到 C:\redpulse\web\
```

5. 启动 Nginx：
```powershell
cd C:\nginx
.\nginx.exe
```

---

## 第十步：用 NSSM 设置 FastAPI 开机自启

NSSM 把任何程序变成 Windows 服务：

1. 下载 NSSM：`nssm.cc/download` → 解压到 `C:\nssm\`

2. 在 PowerShell（管理员）里执行：
```powershell
C:\nssm\win64\nssm.exe install RedPulseAPI
```

3. 弹出界面填写：
   - **Path**：`C:\redpulse\backend\venv\Scripts\uvicorn.exe`
   - **Startup directory**：`C:\redpulse\backend`
   - **Arguments**：`app.main:app --host 127.0.0.1 --port 8000`

4. 点 Install service，然后启动：
```powershell
C:\nssm\win64\nssm.exe start RedPulseAPI
```

5. Nginx 也设置为服务：
```powershell
C:\nssm\win64\nssm.exe install Nginx C:\nginx\nginx.exe
C:\nssm\win64\nssm.exe start Nginx
```

---

## 第十一步：验证

浏览器或手机访问：
- `http://114.55.97.114/` → 落地页
- `http://114.55.97.114/health` → `{"status":"ok"}`
- `http://114.55.97.114/docs` → API 文档（接口测试）

---

## 更新 iOS App 的 API 地址

在 [Core/Network/APIClient.swift](Core/Network/APIClient.swift) 里找到 baseURL 配置，改为：

```swift
// Release 环境改为你的服务器地址
private let baseURL = URL(string: "http://114.55.97.114")!
```

---

## Navicat 连接 MySQL 汇总

| 字段 | 值 |
|------|-----|
| 主机 | `114.55.97.114` |
| 端口 | `3306` |
| 用户名 | `root` |
| 密码 | 你安装 MySQL 时设的密码 |
| 数据库 | `redpulse` |

> 记得在阿里云安全组里开放你 Mac 的公网 IP 到 3306 端口
