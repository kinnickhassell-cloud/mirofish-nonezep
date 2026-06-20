# MiroFish 本机启动指南（Windows）

这个仓库的本机模式使用：

- 前端：Vue + Vite，默认 `http://localhost:3000`
- 后端：Flask，默认 `http://localhost:5001`
- 本地图谱：Graphiti + Neo4j，默认 `bolt://localhost:7687`

## 这台机器的关键点

- 默认 `python` 是 Python 3.14，不适合本项目完整链路。
- 请确保可通过 `py -3.11` 或自定义 `SIMULATION_PYTHON` 路径调用 Python 3.11。
- `uv` 当前不在 PATH，所以本地脚本改为使用 Python 3.11 + `venv` + `pip`。
- Docker CLI 已安装，但 Docker Desktop Linux engine 需要启动后才能跑 Neo4j。

## 必须配置什么

复制 `.env.local.example` 到 `.env`，至少填：

```env
LLM_API_KEY=你的 OpenAI-compatible API Key
LLM_BASE_URL=https://dashscope.aliyuncs.com/compatible-mode/v1
LLM_MODEL_NAME=qwen3-max

ZEP_BACKEND=graphiti
NEO4J_URI=bolt://localhost:7687
NEO4J_USER=neo4j
NEO4J_PASSWORD=password

GRAPHITI_LLM_MODEL=qwen3-max
GRAPHITI_EMBEDDING_MODEL=text-embedding-v4
```

说明：

- 用阿里百炼 DashScope 时，`LLM_BASE_URL` 保持上面的 compatible-mode 地址。
- `OPENAI_API_KEY` 和 `OPENAI_BASE_URL` 不必重复配置；后端会从 `LLM_API_KEY` / `LLM_BASE_URL` 自动映射。
- 如果不用本地图谱，改成 `ZEP_BACKEND=cloud`，同时必须配置 `ZEP_API_KEY`。

## 一键安装依赖

在仓库根目录运行：

```powershell
npm run setup:local
```

这会做四件事：

1. 安装根目录和 `frontend/` 的 Node 依赖。
2. 用 Python 3.11 创建 `backend/.venv`，安装 Flask + Graphiti 依赖。
3. 用 Python 3.11 创建 `backend/.venv-simulation`，安装 OASIS 模拟依赖。
4. 如果 `.env` 不存在，自动从 `.env.local.example` 生成。

只重装后端依赖：

```powershell
npm run setup:backend
```

## 启动 Neo4j

先打开 Docker Desktop，确认 Linux engine 已启动，然后运行：

```powershell
docker compose -f docker-compose.local.yml up -d neo4j
```

验证：

```powershell
docker compose -f docker-compose.local.yml ps
```

Neo4j Browser：`http://localhost:7474`

账号密码：

- 用户名：`neo4j`
- 密码：`password`

## 启动前后端

推荐一键启动：

```powershell
npm run start:local
```

或直接双击仓库根目录的 `START-MIROFISH.cmd`。

停止脚本启动的前后端/Ollama：

```powershell
npm run stop:local
```

或双击 `STOP-MIROFISH.cmd`。

手动启动：

```powershell
npm run dev
```

打开：

- 前端：`http://localhost:3000`
- 可视化配置页：`http://localhost:3000/config`
- 后端健康检查：`http://localhost:5001/health`

如果 `.env` 还没填完整，后端仍会启动，方便先打开配置页补齐必填项。

## 本机自检

```powershell
npm run check:local
```

它会检查 Node、npm、两个 Python venv、`.env`、Docker Linux engine、Neo4j 端口。

## 常见问题

### `LLM_API_KEY 未配置`

编辑仓库根目录 `.env`，填入真实的 `LLM_API_KEY`。空值和 `your_api_key_here` 这类占位符都会被视为未配置。

### Docker 报 `dockerDesktopLinuxEngine` 不存在

Docker Desktop 没有启动，或者 Linux engine 没起来。先打开 Docker Desktop，再执行 Neo4j 启动命令。

### 模拟环境找不到 Python

默认会自动找 `backend/.venv-simulation\Scripts\python.exe`。如果你想指定其他环境，在 `.env` 里加：

```env
SIMULATION_PYTHON=C:\path\to\python.exe
```
