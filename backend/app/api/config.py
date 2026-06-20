"""
Local visual configuration API.

This API edits the root .env file and is intentionally restricted to local
requests because it handles secrets.
"""

import os
import shutil
from typing import Any, Dict, List

from dotenv import dotenv_values, set_key
from flask import jsonify, request

from . import config_bp
from ..config import Config, _is_unset, project_root_env


PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
ENV_EXAMPLE = os.path.join(PROJECT_ROOT, '.env.local.example')

FIELDS: List[Dict[str, Any]] = [
    {
        "key": "LLM_PROVIDER",
        "label": "模型供应商",
        "section": "llm",
        "secret": False,
        "required": False,
        "placeholder": "dashscope",
    },
    {
        "key": "LLM_API_KEY",
        "label": "LLM API Key",
        "section": "llm",
        "secret": True,
        "required": True,
        "placeholder": "DashScope / OpenAI-compatible key",
    },
    {
        "key": "LLM_BASE_URL",
        "label": "LLM Base URL",
        "section": "llm",
        "secret": False,
        "required": True,
        "placeholder": "https://dashscope.aliyuncs.com/compatible-mode/v1",
    },
    {
        "key": "LLM_MODEL_NAME",
        "label": "默认聊天模型",
        "section": "llm",
        "secret": False,
        "required": True,
        "placeholder": "qwen3.7-max",
    },
    {
        "key": "ZEP_BACKEND",
        "label": "图谱后端",
        "section": "backend",
        "secret": False,
        "required": True,
        "options": ["graphiti", "cloud"],
    },
    {
        "key": "NEO4J_URI",
        "label": "Neo4j URI",
        "section": "graphiti",
        "secret": False,
        "required": False,
        "placeholder": "bolt://localhost:7687",
    },
    {
        "key": "NEO4J_USER",
        "label": "Neo4j 用户名",
        "section": "graphiti",
        "secret": False,
        "required": False,
        "placeholder": "neo4j",
    },
    {
        "key": "NEO4J_PASSWORD",
        "label": "Neo4j 密码",
        "section": "graphiti",
        "secret": True,
        "required": False,
        "placeholder": "password",
    },
    {
        "key": "GRAPHITI_API_KEY",
        "label": "Graphiti API Key",
        "section": "graphiti",
        "secret": True,
        "required": False,
        "placeholder": "留空则沿用 LLM API Key",
    },
    {
        "key": "GRAPHITI_BASE_URL",
        "label": "Graphiti Base URL",
        "section": "graphiti",
        "secret": False,
        "required": False,
        "placeholder": "留空则沿用 LLM Base URL",
    },
    {
        "key": "GRAPHITI_LLM_MODEL",
        "label": "Graphiti LLM",
        "section": "graphiti",
        "secret": False,
        "required": False,
        "placeholder": "qwen3.7-max",
    },
    {
        "key": "GRAPHITI_EMBEDDING_API_KEY",
        "label": "Embedding API Key",
        "section": "graphiti",
        "secret": True,
        "required": False,
        "placeholder": "留空则沿用 Graphiti / LLM API Key",
    },
    {
        "key": "GRAPHITI_EMBEDDING_BASE_URL",
        "label": "Embedding Base URL",
        "section": "graphiti",
        "secret": False,
        "required": False,
        "placeholder": "留空则沿用 Graphiti / LLM Base URL",
    },
    {
        "key": "GRAPHITI_EMBEDDING_MODEL",
        "label": "Graphiti Embedding",
        "section": "graphiti",
        "secret": False,
        "required": False,
        "placeholder": "text-embedding-v4",
    },
    {
        "key": "ZEP_API_KEY",
        "label": "Zep Cloud API Key",
        "section": "cloud",
        "secret": True,
        "required": False,
        "placeholder": "Zep Cloud key",
    },
    {
        "key": "SIMULATION_PYTHON",
        "label": "模拟环境 Python",
        "section": "advanced",
        "secret": False,
        "required": False,
        "placeholder": r".venv-simulation\Scripts\python.exe",
    },
]

ALLOWED_KEYS = {field["key"] for field in FIELDS}


def _is_local_request() -> bool:
    remote = request.remote_addr or ''
    return remote in {'127.0.0.1', '::1', 'localhost'} or remote.endswith('127.0.0.1')


@config_bp.before_request
def require_local_request():
    if not _is_local_request():
        return jsonify({
            "success": False,
            "error": "配置接口仅允许本机访问",
        }), 403
    return None


def _ensure_env_file():
    if os.path.exists(project_root_env):
        return
    if os.path.exists(ENV_EXAMPLE):
        shutil.copyfile(ENV_EXAMPLE, project_root_env)
    else:
        with open(project_root_env, 'w', encoding='utf-8') as f:
            f.write('')


def _read_values() -> Dict[str, str]:
    if not os.path.exists(project_root_env):
        return {}
    return {k: v or '' for k, v in dotenv_values(project_root_env).items()}


def _field_payload(field: Dict[str, Any], values: Dict[str, str]) -> Dict[str, Any]:
    key = field["key"]
    value = values.get(key, os.environ.get(key, ''))
    configured = not _is_unset(value)
    payload = {
        **field,
        "configured": configured,
        "value": "" if field.get("secret") else value,
    }
    if field.get("secret") and configured:
        suffix = value[-4:] if len(value) >= 4 else "****"
        payload["masked"] = f"已配置，结尾 {suffix}"
    else:
        payload["masked"] = ""
    return payload


@config_bp.route('/local', methods=['GET'])
def get_local_config():
    values = _read_values()
    Config.reload()
    errors = Config.validate()

    return jsonify({
        "success": True,
        "data": {
            "env_path": project_root_env,
            "env_exists": os.path.exists(project_root_env),
            "fields": [_field_payload(field, values) for field in FIELDS],
            "validation_errors": errors,
            "runtime": {
                "zep_backend": Config.ZEP_BACKEND,
                "neo4j_uri": Config.NEO4J_URI,
                "llm_model": Config.LLM_MODEL_NAME,
            },
        },
    })


@config_bp.route('/local', methods=['POST'])
def save_local_config():
    payload = request.get_json(silent=True) or {}
    values = payload.get('values') or {}
    if not isinstance(values, dict):
        return jsonify({"success": False, "error": "values 必须是对象"}), 400

    unknown_keys = sorted(set(values.keys()) - ALLOWED_KEYS)
    if unknown_keys:
        return jsonify({
            "success": False,
            "error": f"不支持的配置项: {', '.join(unknown_keys)}",
        }), 400

    backend = values.get('ZEP_BACKEND')
    if backend and backend not in ('graphiti', 'cloud'):
        return jsonify({
            "success": False,
            "error": "ZEP_BACKEND 只能是 graphiti 或 cloud",
        }), 400

    _ensure_env_file()

    field_by_key = {field["key"]: field for field in FIELDS}
    for key, raw_value in values.items():
        field = field_by_key[key]
        value = '' if raw_value is None else str(raw_value).strip()
        if field.get("secret") and value == "":
            continue
        set_key(project_root_env, key, value, quote_mode='auto')

    Config.reload()
    refreshed = _read_values()
    errors = Config.validate()

    return jsonify({
        "success": True,
        "data": {
            "env_path": project_root_env,
            "fields": [_field_payload(field, refreshed) for field in FIELDS],
            "validation_errors": errors,
            "runtime": {
                "zep_backend": Config.ZEP_BACKEND,
                "neo4j_uri": Config.NEO4J_URI,
                "llm_model": Config.LLM_MODEL_NAME,
            },
        },
    })
