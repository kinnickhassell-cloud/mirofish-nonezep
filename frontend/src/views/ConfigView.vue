<template>
  <div class="config-page">
    <nav class="topbar">
      <router-link to="/" class="brand">MIROFISH</router-link>
      <div class="top-actions">
        <button class="icon-button" type="button" @click="loadConfig" :disabled="loading" title="重新读取配置">
          ↻
        </button>
        <router-link to="/" class="text-link">返回首页</router-link>
      </div>
    </nav>

    <main class="config-shell">
      <aside class="status-panel">
        <div class="eyebrow">LOCAL CONFIG</div>
        <h1>本机配置</h1>

        <div class="status-list">
          <div class="status-row">
            <span :class="['status-light', envExists ? 'ok' : 'warn']"></span>
            <div>
              <strong>.env</strong>
              <p>{{ envExists ? '已创建' : '未创建' }}</p>
            </div>
          </div>
          <div class="status-row">
            <span :class="['status-light', isConfigured('LLM_API_KEY') ? 'ok' : 'warn']"></span>
            <div>
              <strong>LLM Key</strong>
              <p>{{ isConfigured('LLM_API_KEY') ? '已配置' : '未配置' }}</p>
            </div>
          </div>
          <div class="status-row">
            <span :class="['status-light', form.ZEP_BACKEND === 'graphiti' ? 'ok' : 'neutral']"></span>
            <div>
              <strong>图谱后端</strong>
              <p>{{ form.ZEP_BACKEND === 'cloud' ? 'Zep Cloud' : 'Graphiti + Neo4j' }}</p>
            </div>
          </div>
        </div>

        <div v-if="validationErrors.length" class="warning-box">
          <div v-for="item in validationErrors" :key="item">{{ item }}</div>
        </div>
        <div v-else class="ready-box">配置完整</div>
      </aside>

      <section class="form-panel">
        <div v-if="loading" class="loading-state">读取配置中...</div>

        <template v-else>
          <section class="form-section">
            <div class="section-heading">
              <span>01</span>
              <h2>模型</h2>
            </div>
            <div class="field-grid">
              <label class="field wide">
                <span>模型供应商</span>
                <select v-model="form.LLM_PROVIDER" @change="applyProviderPreset">
                  <option v-for="provider in modelProviders" :key="provider.id" :value="provider.id">
                    {{ provider.label }}
                  </option>
                </select>
              </label>
              <label class="field wide">
                <span>LLM API Key</span>
                <input
                  v-model="form.LLM_API_KEY"
                  type="password"
                  :placeholder="secretPlaceholder('LLM_API_KEY')"
                  autocomplete="off"
                />
              </label>
              <label class="field wide">
                <span>Base URL</span>
                <input
                  v-model="form.LLM_BASE_URL"
                  type="text"
                  list="base-url-options"
                  placeholder="https://dashscope.aliyuncs.com/compatible-mode/v1"
                />
              </label>
              <label class="field">
                <span>聊天模型</span>
                <select v-model="chatModelSelection">
                  <option v-for="model in selectedProvider.chatModels" :key="model" :value="model">
                    {{ model }}
                  </option>
                  <option :value="CUSTOM_CHAT_MODEL">自定义模型 ID</option>
                </select>
                <input
                  v-if="chatModelSelection === CUSTOM_CHAT_MODEL"
                  v-model="form.LLM_MODEL_NAME"
                  type="text"
                  placeholder="输入模型 ID"
                />
              </label>
              <div class="provider-note">
                {{ selectedProvider.note }}
              </div>
            </div>

            <datalist id="base-url-options">
              <option v-for="provider in presetProviders" :key="provider.baseUrl" :value="provider.baseUrl">
                {{ provider.label }}
              </option>
            </datalist>
          </section>

          <section class="form-section">
            <div class="section-heading">
              <span>02</span>
              <h2>图谱</h2>
            </div>

            <div class="segmented">
              <button
                type="button"
                :class="{ active: form.ZEP_BACKEND === 'graphiti' }"
                @click="form.ZEP_BACKEND = 'graphiti'"
              >
                Graphiti 本地
              </button>
              <button
                type="button"
                :class="{ active: form.ZEP_BACKEND === 'cloud' }"
                @click="form.ZEP_BACKEND = 'cloud'"
              >
                Zep Cloud
              </button>
            </div>

            <div v-if="form.ZEP_BACKEND === 'graphiti'" class="field-grid">
              <div class="section-note wide">
                Graphiti 用来把文档抽取成实体、关系和记忆图谱。API Key/Base URL 默认沿用上方“模型”区；只有想让图谱抽取使用另一套模型服务时，才需要单独填写 Graphiti API Key 和 Graphiti Base URL。
              </div>
              <label class="field wide">
                <span>Neo4j URI</span>
                <input v-model="form.NEO4J_URI" type="text" placeholder="bolt://localhost:7687" />
              </label>
              <label class="field">
                <span>Neo4j 用户名</span>
                <input v-model="form.NEO4J_USER" type="text" placeholder="neo4j" />
              </label>
              <label class="field">
                <span>Neo4j 密码</span>
                <input
                  v-model="form.NEO4J_PASSWORD"
                  type="password"
                  :placeholder="secretPlaceholder('NEO4J_PASSWORD')"
                  autocomplete="off"
                />
              </label>
              <label class="field">
                <span>Graphiti API Key（可选）</span>
                <input
                  v-model="form.GRAPHITI_API_KEY"
                  type="password"
                  :placeholder="secretPlaceholder('GRAPHITI_API_KEY')"
                  autocomplete="off"
                />
              </label>
              <label class="field">
                <span>Graphiti Base URL（可选）</span>
                <input v-model="form.GRAPHITI_BASE_URL" type="text" list="base-url-options" placeholder="留空则沿用模型 Base URL" />
              </label>
              <label class="field">
                <span>Graphiti LLM 模型名</span>
                <select v-model="graphitiModelSelection">
                  <option v-for="model in selectedProvider.chatModels" :key="model" :value="model">
                    {{ model }}
                  </option>
                  <option :value="CUSTOM_CHAT_MODEL">自定义模型 ID</option>
                </select>
                <input
                  v-if="graphitiModelSelection === CUSTOM_CHAT_MODEL"
                  v-model="form.GRAPHITI_LLM_MODEL"
                  type="text"
                  placeholder="输入模型 ID"
                />
              </label>
              <div class="field-help">
                用于读文档、抽人物/事件/关系。它不是 API Key，只是模型 ID。
              </div>
              <label class="field">
                <span>Embedding API Key（可选）</span>
                <input
                  v-model="form.GRAPHITI_EMBEDDING_API_KEY"
                  type="password"
                  :placeholder="secretPlaceholder('GRAPHITI_EMBEDDING_API_KEY')"
                  autocomplete="off"
                />
              </label>
              <label class="field wide">
                <span>Embedding Base URL（可选）</span>
                <input
                  v-model="form.GRAPHITI_EMBEDDING_BASE_URL"
                  type="text"
                  list="embedding-base-url-options"
                  placeholder="留空则沿用 Graphiti / 模型 Base URL"
                />
              </label>
              <label class="field">
                <span>Embedding 模型名</span>
                <input v-model="form.GRAPHITI_EMBEDDING_MODEL" type="text" list="embedding-model-options" placeholder="text-embedding-v4" />
              </label>
              <div class="field-help">
                用于语义搜索和相似度检索。它通常不是聊天模型，百炼可用 text-embedding-v4。
              </div>
            </div>

            <div v-else class="field-grid">
              <label class="field wide">
                <span>Zep Cloud API Key</span>
                <input
                  v-model="form.ZEP_API_KEY"
                  type="password"
                  :placeholder="secretPlaceholder('ZEP_API_KEY')"
                  autocomplete="off"
                />
              </label>
            </div>

            <datalist id="embedding-base-url-options">
              <option v-for="url in embeddingBaseUrlOptions" :key="url" :value="url" />
            </datalist>
            <datalist id="embedding-model-options">
              <option v-for="model in embeddingModelOptions" :key="model" :value="model" />
            </datalist>
          </section>

          <section class="form-section">
            <div class="section-heading">
              <span>03</span>
              <h2>高级</h2>
            </div>
            <div class="field-grid">
              <label class="field wide">
                <span>模拟环境 Python</span>
                <input v-model="form.SIMULATION_PYTHON" type="text" placeholder=".venv-simulation\\Scripts\\python.exe" />
              </label>
            </div>
          </section>

          <div class="action-row">
            <div class="save-state" :class="{ error: Boolean(errorMessage) }">
              {{ errorMessage || successMessage }}
            </div>
            <button class="save-button" type="button" @click="saveConfig" :disabled="saving">
              <span>{{ saving ? '保存中' : '保存配置' }}</span>
              <span>→</span>
            </button>
          </div>
        </template>
      </section>
    </main>
  </div>
</template>

<script setup>
import { computed, onMounted, reactive, ref } from 'vue'
import { getLocalConfig, saveLocalConfig } from '../api/config'

const loading = ref(false)
const saving = ref(false)
const envExists = ref(false)
const fields = ref([])
const validationErrors = ref([])
const errorMessage = ref('')
const successMessage = ref('')

const modelProviders = [
  {
    id: 'dashscope',
    label: '阿里百炼 / 通义千问',
    baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
    chatModels: ['qwen3.7-max', 'qwen3.7-plus', 'qwen3.6-flash', 'qwen3-max', 'qwen-plus'],
    embeddingBaseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
    embeddingModels: ['text-embedding-v4', 'text-embedding-v3'],
    note: '适合国内网络；聊天和 embedding 都支持 OpenAI-compatible 调用。'
  },
  {
    id: 'openai',
    label: 'OpenAI',
    baseUrl: 'https://api.openai.com/v1',
    chatModels: ['gpt-5.5', 'gpt-5.4', 'gpt-5.4-mini', 'gpt-5.4-nano', 'gpt-4.1'],
    embeddingBaseUrl: 'https://api.openai.com/v1',
    embeddingModels: ['text-embedding-3-small', 'text-embedding-3-large'],
    note: '标准 OpenAI 接口；Graphiti 的 LLM 和 embedding 可直接共用。'
  },
  {
    id: 'deepseek',
    label: 'DeepSeek',
    baseUrl: 'https://api.deepseek.com',
    chatModels: ['deepseek-v4-pro', 'deepseek-v4-flash', 'deepseek-chat', 'deepseek-reasoner'],
    embeddingBaseUrl: '',
    embeddingModels: [],
    note: 'DeepSeek 适合聊天/推理；本地图谱仍建议单独配置 DashScope、OpenAI 或硅基流动的 embedding。'
  },
  {
    id: 'moonshot',
    label: '月之暗面 / Kimi',
    baseUrl: 'https://api.moonshot.cn/v1',
    chatModels: ['kimi-k2.7-code', 'kimi-k2.7-code-highspeed', 'kimi-k2.6', 'kimi-k2.5', 'moonshot-v1-128k', 'moonshot-v1-32k', 'moonshot-v1-8k'],
    embeddingBaseUrl: '',
    embeddingModels: [],
    note: 'Kimi 适合长上下文聊天；如使用 Graphiti 本地图谱，embedding 可单独指定。'
  },
  {
    id: 'zhipu',
    label: '智谱 GLM',
    baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
    chatModels: ['glm-5.2', 'glm-5.1', 'glm-5', 'glm-5-turbo', 'glm-4.7', 'glm-4.7-flash', 'glm-4.5-air'],
    embeddingBaseUrl: 'https://open.bigmodel.cn/api/paas/v4',
    embeddingModels: ['embedding-3', 'embedding-2'],
    note: '智谱 GLM OpenAI-compatible 接口；如账号支持 embedding，可共用同一端点。'
  },
  {
    id: 'volcengine',
    label: '火山方舟 / Doubao',
    baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
    chatModels: ['doubao-seed-2-0-pro-260215', 'doubao-seed-2-0-lite-260428', 'doubao-seed-2-0-mini-260428', 'doubao-seed-2-0-code-preview-260215', 'doubao-seed-1-8-251228'],
    embeddingBaseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
    embeddingModels: ['doubao-embedding-text-240715'],
    note: '火山方舟常用模型名可能是你控制台里的 endpoint id；这里仍支持手动输入。'
  },
  {
    id: 'siliconflow',
    label: '硅基流动',
    baseUrl: 'https://api.siliconflow.cn/v1',
    chatModels: ['Pro/deepseek-ai/DeepSeek-V3.2', 'deepseek-ai/DeepSeek-V3.2', 'Pro/moonshotai/Kimi-K2.6', 'Pro/zai-org/GLM-5.1', 'Qwen/Qwen3.5-397B-A17B'],
    embeddingBaseUrl: 'https://api.siliconflow.cn/v1',
    embeddingModels: ['BAAI/bge-m3', 'Pro/BAAI/bge-m3', 'Qwen/Qwen3-Embedding-8B'],
    note: '聚合多种开源和商业模型；聊天模型和 embedding 模型都可以按平台模型 ID 填。'
  },
  {
    id: 'openrouter',
    label: 'OpenRouter / 多模型网关',
    baseUrl: 'https://openrouter.ai/api/v1',
    chatModels: ['openai/gpt-5.5', 'anthropic/claude-opus-4.8', 'google/gemini-3.5-flash', 'google/gemini-3.1-pro-preview', 'x-ai/grok-4.3', 'deepseek/deepseek-v4-pro', 'deepseek/deepseek-v4-flash'],
    embeddingBaseUrl: '',
    embeddingModels: [],
    note: '适合通过一个网关调用 Claude、Gemini、Grok 等；Graphiti embedding 建议另配专用端点。'
  },
  {
    id: 'ollama',
    label: 'Ollama 本地',
    baseUrl: 'http://127.0.0.1:11434/v1',
    chatModels: ['qwen3.5:4b', 'qwen3.5:9b', 'gemma4:e4b', 'qwen3-vl:4b', 'qwen3:8b'],
    embeddingBaseUrl: 'http://127.0.0.1:11434/v1',
    embeddingModels: ['bge-m3', 'qwen3-embedding:0.6b', 'qwen3-embedding:4b', 'qwen3-embedding:8b', 'nomic-embed-text', 'mxbai-embed-large'],
    note: '本机 Ollama OpenAI-compatible 接口；bge-m3 可作为本地图谱 embedding。'
  },
  {
    id: 'custom',
    label: '自定义 OpenAI-compatible',
    baseUrl: '',
    chatModels: [],
    embeddingBaseUrl: '',
    embeddingModels: [],
    note: '任何兼容 OpenAI /v1/chat/completions 的服务都可以手动填 Base URL 和模型 ID。'
  }
]

const presetProviders = modelProviders.filter(provider => provider.id !== 'custom')

const form = reactive({
  LLM_PROVIDER: 'dashscope',
  LLM_API_KEY: '',
  LLM_BASE_URL: '',
  LLM_MODEL_NAME: '',
  ZEP_BACKEND: 'graphiti',
  NEO4J_URI: '',
  NEO4J_USER: '',
  NEO4J_PASSWORD: '',
  GRAPHITI_API_KEY: '',
  GRAPHITI_BASE_URL: '',
  GRAPHITI_LLM_MODEL: '',
  GRAPHITI_EMBEDDING_API_KEY: '',
  GRAPHITI_EMBEDDING_BASE_URL: '',
  GRAPHITI_EMBEDDING_MODEL: '',
  ZEP_API_KEY: '',
  SIMULATION_PYTHON: ''
})

const fieldMap = computed(() => {
  return fields.value.reduce((acc, field) => {
    acc[field.key] = field
    return acc
  }, {})
})

const isConfigured = (key) => Boolean(fieldMap.value[key]?.configured)

const selectedProvider = computed(() => {
  return modelProviders.find(provider => provider.id === form.LLM_PROVIDER) || modelProviders[0]
})

const uniqueValues = (values) => Array.from(new Set(values.filter(Boolean)))

const CUSTOM_CHAT_MODEL = '__custom__'
const graphitiCustomModel = ref(false)

const chatModelSelection = computed({
  get: () => selectedProvider.value.chatModels.includes(form.LLM_MODEL_NAME)
    ? form.LLM_MODEL_NAME
    : CUSTOM_CHAT_MODEL,
  set: (model) => {
    if (model !== CUSTOM_CHAT_MODEL) form.LLM_MODEL_NAME = model
  }
})

const graphitiModelSelection = computed({
  get: () => graphitiCustomModel.value || !selectedProvider.value.chatModels.includes(form.GRAPHITI_LLM_MODEL)
    ? CUSTOM_CHAT_MODEL
    : form.GRAPHITI_LLM_MODEL,
  set: (model) => {
    graphitiCustomModel.value = model === CUSTOM_CHAT_MODEL
    form.GRAPHITI_LLM_MODEL = graphitiCustomModel.value ? '' : model
  }
})

const embeddingModelOptions = computed(() => {
  return uniqueValues([
    ...selectedProvider.value.embeddingModels,
    ...modelProviders.flatMap(provider => provider.embeddingModels)
  ])
})

const embeddingBaseUrlOptions = computed(() => {
  return uniqueValues(modelProviders.map(provider => provider.embeddingBaseUrl || provider.baseUrl))
})

const secretPlaceholder = (key) => {
  const field = fieldMap.value[key]
  if (field?.masked) return `${field.masked}；留空不修改`
  return field?.placeholder || ''
}

const applyPayload = (data) => {
  envExists.value = Boolean(data.env_exists ?? true)
  fields.value = data.fields || []
  validationErrors.value = data.validation_errors || []

  for (const field of fields.value) {
    if (!field.secret || field.value) {
      form[field.key] = field.value ?? ''
    } else if (!(field.key in form)) {
      form[field.key] = ''
    }
  }

  form.ZEP_BACKEND = form.ZEP_BACKEND || 'graphiti'
  if (!form.LLM_PROVIDER) {
    const matched = presetProviders.find(provider => provider.baseUrl === form.LLM_BASE_URL)
    form.LLM_PROVIDER = matched?.id || 'custom'
  }

  if (form.LLM_PROVIDER === 'deepseek') {
    for (const key of ['LLM_MODEL_NAME', 'GRAPHITI_LLM_MODEL']) {
      const directModel = form[key]?.replace(/^deepseek\//, '')
      if (selectedProvider.value.chatModels.includes(directModel)) form[key] = directModel
    }
  }
}

const applyProviderPreset = () => {
  const provider = selectedProvider.value
  if (provider.id === 'custom') return

  const previousBaseUrl = form.LLM_BASE_URL
  form.LLM_BASE_URL = provider.baseUrl
  form.LLM_MODEL_NAME = provider.chatModels[0] || form.LLM_MODEL_NAME

  if (!form.GRAPHITI_BASE_URL || form.GRAPHITI_BASE_URL === previousBaseUrl) {
    form.GRAPHITI_BASE_URL = provider.baseUrl
  }
  form.GRAPHITI_LLM_MODEL = provider.chatModels[0] || form.GRAPHITI_LLM_MODEL

  if (provider.embeddingBaseUrl) {
    const knownEmbeddingBase = embeddingBaseUrlOptions.value.includes(form.GRAPHITI_EMBEDDING_BASE_URL)
    if (!form.GRAPHITI_EMBEDDING_BASE_URL || form.GRAPHITI_EMBEDDING_BASE_URL === previousBaseUrl || knownEmbeddingBase) {
      form.GRAPHITI_EMBEDDING_BASE_URL = provider.embeddingBaseUrl
    }
  }
  if (provider.embeddingModels.length) {
    form.GRAPHITI_EMBEDDING_MODEL = provider.embeddingModels[0]
  }
}

const loadConfig = async () => {
  loading.value = true
  errorMessage.value = ''
  successMessage.value = ''
  try {
    const data = await getLocalConfig()
    applyPayload(data)
  } catch (error) {
    errorMessage.value = error.message || '读取配置失败'
  } finally {
    loading.value = false
  }
}

const saveConfig = async () => {
  saving.value = true
  errorMessage.value = ''
  successMessage.value = ''
  try {
    const payload = { ...form }
    const data = await saveLocalConfig(payload)
    applyPayload(data)
    form.LLM_API_KEY = ''
    form.NEO4J_PASSWORD = ''
    form.GRAPHITI_API_KEY = ''
    form.GRAPHITI_EMBEDDING_API_KEY = ''
    form.ZEP_API_KEY = ''
    successMessage.value = data.validation_errors?.length ? '已保存，仍有必填项未配置' : '已保存，当前后端已刷新配置'
  } catch (error) {
    errorMessage.value = error.message || '保存失败'
  } finally {
    saving.value = false
  }
}

onMounted(loadConfig)
</script>

<style scoped>
.config-page {
  min-height: 100vh;
  background: #ffffff;
  color: #111111;
}

.topbar {
  height: 60px;
  background: #000000;
  color: #ffffff;
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 40px;
}

.brand,
.text-link {
  color: #ffffff;
  text-decoration: none;
  font-family: 'JetBrains Mono', monospace;
  font-weight: 700;
}

.top-actions {
  display: flex;
  align-items: center;
  gap: 14px;
}

.icon-button {
  width: 36px;
  height: 36px;
  border: 1px solid rgba(255, 255, 255, 0.4);
  background: transparent;
  color: #ffffff;
  cursor: pointer;
  font-size: 1rem;
}

.icon-button:hover:not(:disabled) {
  border-color: #ff4500;
  color: #ff4500;
}

.config-shell {
  max-width: 1280px;
  margin: 0 auto;
  padding: 48px 40px;
  display: grid;
  grid-template-columns: 320px minmax(0, 1fr);
  gap: 48px;
}

.status-panel {
  border-right: 1px solid #e5e5e5;
  padding-right: 32px;
}

.eyebrow {
  font-family: 'JetBrains Mono', monospace;
  color: #ff4500;
  font-size: 0.75rem;
  font-weight: 800;
  margin-bottom: 14px;
}

h1 {
  font-size: 2.4rem;
  font-weight: 560;
  margin-bottom: 28px;
}

.status-list {
  display: flex;
  flex-direction: column;
  gap: 18px;
  margin-bottom: 28px;
}

.status-row {
  display: grid;
  grid-template-columns: 14px 1fr;
  gap: 12px;
  align-items: start;
}

.status-row strong {
  display: block;
  font-size: 0.95rem;
  margin-bottom: 4px;
}

.status-row p {
  color: #666666;
  font-size: 0.85rem;
}

.status-light {
  width: 10px;
  height: 10px;
  margin-top: 5px;
  border: 1px solid #999999;
  background: #dddddd;
}

.status-light.ok {
  background: #18a058;
  border-color: #18a058;
}

.status-light.warn {
  background: #ff4500;
  border-color: #ff4500;
}

.status-light.neutral {
  background: #111111;
  border-color: #111111;
}

.warning-box,
.ready-box {
  border: 1px solid #e5e5e5;
  padding: 14px;
  font-size: 0.85rem;
  line-height: 1.6;
}

.warning-box {
  color: #b83312;
  background: #fff7f3;
  border-color: #ffd1c2;
}

.ready-box {
  color: #146c3c;
  background: #f3fbf6;
  border-color: #b9e7c9;
}

.form-panel {
  min-width: 0;
}

.loading-state {
  border: 1px dashed #cccccc;
  padding: 48px;
  color: #666666;
  font-family: 'JetBrains Mono', monospace;
}

.form-section {
  padding: 0 0 34px;
  margin-bottom: 34px;
  border-bottom: 1px solid #e5e5e5;
}

.section-heading {
  display: flex;
  align-items: center;
  gap: 14px;
  margin-bottom: 22px;
}

.section-heading span {
  font-family: 'JetBrains Mono', monospace;
  color: #999999;
  font-weight: 800;
}

.section-heading h2 {
  font-size: 1.35rem;
  font-weight: 560;
}

.field-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 18px;
}

.field {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.field.wide {
  grid-column: 1 / -1;
}

.section-note {
  border: 1px solid #ffd1c2;
  background: #fff7f3;
  color: #7a2e16;
  padding: 12px 14px;
  font-size: 0.88rem;
  line-height: 1.6;
}

.section-note.wide {
  grid-column: 1 / -1;
}

.field span {
  font-family: 'JetBrains Mono', monospace;
  font-size: 0.78rem;
  color: #666666;
}

.field-help {
  align-self: end;
  color: #666666;
  font-size: 0.84rem;
  line-height: 1.55;
  padding: 0 4px 2px;
}

input,
select {
  width: 100%;
  height: 46px;
  border: 1px solid #d8d8d8;
  background: #ffffff;
  color: #111111;
  padding: 0 12px;
  font: inherit;
  outline: none;
}

input:focus,
select:focus {
  border-color: #111111;
}

select {
  cursor: pointer;
}

.provider-note {
  border-left: 3px solid #ff4500;
  padding-left: 12px;
  color: #666666;
  font-size: 0.88rem;
  line-height: 1.6;
  align-self: end;
}

.segmented {
  display: inline-grid;
  grid-template-columns: repeat(2, 160px);
  border: 1px solid #111111;
  margin-bottom: 20px;
}

.segmented button {
  height: 42px;
  border: 0;
  border-right: 1px solid #111111;
  background: #ffffff;
  cursor: pointer;
  font-weight: 700;
}

.segmented button:last-child {
  border-right: 0;
}

.segmented button.active {
  background: #111111;
  color: #ffffff;
}

.action-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 24px;
}

.save-state {
  min-height: 24px;
  color: #146c3c;
  font-size: 0.9rem;
}

.save-state.error {
  color: #b83312;
}

.save-button {
  min-width: 180px;
  height: 50px;
  background: #111111;
  color: #ffffff;
  border: 1px solid #111111;
  font-weight: 800;
  cursor: pointer;
  display: inline-flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 18px;
}

.save-button:hover:not(:disabled) {
  background: #ff4500;
  border-color: #ff4500;
}

.save-button:disabled {
  background: #dddddd;
  border-color: #dddddd;
  color: #777777;
  cursor: not-allowed;
}

@media (max-width: 900px) {
  .topbar {
    padding: 0 20px;
  }

  .config-shell {
    grid-template-columns: 1fr;
    padding: 32px 20px;
  }

  .status-panel {
    border-right: 0;
    border-bottom: 1px solid #e5e5e5;
    padding-right: 0;
    padding-bottom: 28px;
  }

  .field-grid {
    grid-template-columns: 1fr;
  }

  .segmented {
    width: 100%;
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }

  .action-row {
    align-items: stretch;
    flex-direction: column;
  }
}
</style>
