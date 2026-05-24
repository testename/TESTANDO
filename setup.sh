#!/usr/bin/env bash
# =============================================================================
# SETUP AUTOMATICO — Hermes Agent + Hermes Web UI no Replit
# Execute: bash setup.sh
# =============================================================================

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

ok()   { echo -e "${GREEN}[OK]${NC} $1"; }
warn() { echo -e "${YELLOW}[AVISO]${NC} $1"; }
fail() { echo -e "${RED}[ERRO]${NC} $1"; exit 1; }
step() { echo -e "\n${YELLOW}==>${NC} $1"; }

echo ""
echo "============================================================"
echo "  SETUP — Hermes Agent + Hermes Web UI"
echo "============================================================"

# ─────────────────────────────────────────────────────────────────
# PASSO 1: Detectar versão do Python disponível
# ─────────────────────────────────────────────────────────────────
step "Detectando versão do Python..."

if command -v python3.11 &>/dev/null; then
    PYTHON_BIN="python3.11"
    PYTHON_VER="python3.11"
elif command -v python3.12 &>/dev/null; then
    PYTHON_BIN="python3.12"
    PYTHON_VER="python3.12"
elif command -v python3 &>/dev/null; then
    PYTHON_BIN="python3"
    PYTHON_VER=$(python3 -c "import sys; print(f'python{sys.version_info.major}.{sys.version_info.minor}')")
else
    fail "Nenhum Python 3 encontrado. Instale Python 3.11 ou superior."
fi

ok "Python detectado: $PYTHON_BIN → usará lib/$PYTHON_VER"
HERMES_ENV="/home/runner/hermes-env"
SITE_PACKAGES="$HERMES_ENV/lib/$PYTHON_VER/site-packages"

# ─────────────────────────────────────────────────────────────────
# PASSO 2: Verificar se uv está disponível
# ─────────────────────────────────────────────────────────────────
step "Verificando uv (gerenciador de pacotes Python)..."

if ! command -v uv &>/dev/null; then
    warn "uv não encontrado. Instalando via curl..."
    curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.local/bin:$PATH"
    command -v uv &>/dev/null || fail "Falha ao instalar uv. Instale manualmente: https://astral.sh/uv"
fi

ok "uv disponível: $(uv --version)"

# ─────────────────────────────────────────────────────────────────
# PASSO 3: Criar ambiente virtual Python para o Hermes Agent
# ─────────────────────────────────────────────────────────────────
step "Criando ambiente virtual Python em $HERMES_ENV..."

if [ -d "$HERMES_ENV" ]; then
    warn "Pasta $HERMES_ENV já existe. Pulando criação do venv."
else
    uv venv "$HERMES_ENV" --python="$PYTHON_BIN"
    ok "Ambiente virtual criado em $HERMES_ENV"
fi

# ─────────────────────────────────────────────────────────────────
# PASSO 4: Instalar o Hermes Agent v0.14.0
# ─────────────────────────────────────────────────────────────────
step "Instalando Hermes Agent v0.14.0..."

if "$HERMES_ENV/bin/python" -c "import importlib.metadata; importlib.metadata.version('hermes-agent')" &>/dev/null; then
    INSTALLED_VER=$("$HERMES_ENV/bin/python" -c "import importlib.metadata; print(importlib.metadata.version('hermes-agent'))")
    ok "Hermes Agent já instalado (v$INSTALLED_VER). Pulando."
else
    uv pip install --python="$HERMES_ENV/bin/python" hermes-agent==0.14.0
    ok "Hermes Agent v0.14.0 instalado com sucesso"
fi

# ─────────────────────────────────────────────────────────────────
# PASSO 5: Criar link simbólico para o binário hermes
# ─────────────────────────────────────────────────────────────────
step "Configurando link simbólico do binário hermes..."

mkdir -p ~/.local/bin
if [ -L ~/.local/bin/hermes ]; then
    ok "Link simbólico ~/.local/bin/hermes já existe."
else
    ln -sf "$HERMES_ENV/bin/hermes" ~/.local/bin/hermes
    ok "Link criado: ~/.local/bin/hermes → $HERMES_ENV/bin/hermes"
fi

# ─────────────────────────────────────────────────────────────────
# PASSO 6: Clonar o Hermes Web UI
# ─────────────────────────────────────────────────────────────────
step "Clonando Hermes Web UI em /home/runner/hermes-webui..."

WEBUI_DIR="/home/runner/hermes-webui"
if [ -d "$WEBUI_DIR" ] && [ -f "$WEBUI_DIR/server.py" ]; then
    ok "hermes-webui já existe em $WEBUI_DIR. Pulando clone."
else
    if [ -d "$WEBUI_DIR" ]; then
        warn "Pasta existe mas incompleta. Removendo e reclonando..."
        rm -rf "$WEBUI_DIR"
    fi
    git clone https://github.com/nesquena/hermes-webui "$WEBUI_DIR"
    ok "hermes-webui clonado com sucesso"
fi

# ─────────────────────────────────────────────────────────────────
# PASSO 7: Instalar dependências Python do hermes-webui
# ─────────────────────────────────────────────────────────────────
step "Instalando dependências Python do hermes-webui (pyyaml)..."

if [ -f "$WEBUI_DIR/requirements.txt" ]; then
    uv pip install --python="$HERMES_ENV/bin/python" -r "$WEBUI_DIR/requirements.txt"
    ok "Dependências do hermes-webui instaladas"
else
    warn "requirements.txt não encontrado em $WEBUI_DIR. Instalando pyyaml diretamente..."
    uv pip install --python="$HERMES_ENV/bin/python" pyyaml
    ok "pyyaml instalado"
fi

# ─────────────────────────────────────────────────────────────────
# PASSO 8: Atualizar o start script com o PYTHON_VER correto
# ─────────────────────────────────────────────────────────────────
step "Atualizando start-hermes-webui.sh com a versão Python detectada ($PYTHON_VER)..."

START_SCRIPT="/home/runner/workspace/artifacts/hermes-webui/start-hermes-webui.sh"
if [ -f "$START_SCRIPT" ]; then
    sed -i "s|lib/python3\.[0-9]*/site-packages|lib/$PYTHON_VER/site-packages|g" "$START_SCRIPT"
    ok "start-hermes-webui.sh atualizado para $PYTHON_VER"
else
    fail "start-hermes-webui.sh não encontrado em $START_SCRIPT"
fi

# ─────────────────────────────────────────────────────────────────
# PASSO 9: Garantir permissões de execução nos scripts
# ─────────────────────────────────────────────────────────────────
step "Configurando permissões de execução..."

chmod +x "$START_SCRIPT"
ok "Permissões configuradas"

# ─────────────────────────────────────────────────────────────────
# PASSO 10: Instalar dependências Node.js / pnpm
# ─────────────────────────────────────────────────────────────────
step "Instalando dependências Node.js (pnpm install)..."

cd /home/runner/workspace
if command -v pnpm &>/dev/null; then
    pnpm install --frozen-lockfile 2>/dev/null || pnpm install
    ok "Dependências Node.js instaladas"
else
    warn "pnpm não encontrado. Pulando instalação Node.js."
fi

# ─────────────────────────────────────────────────────────────────
# RESUMO FINAL
# ─────────────────────────────────────────────────────────────────
echo ""
echo "============================================================"
echo -e "${GREEN}  SETUP AUTOMATICO CONCLUIDO!${NC}"
echo "============================================================"
echo ""
echo "Python venv:   $HERMES_ENV"
echo "Site-packages: $SITE_PACKAGES"
echo "hermes-webui:  $WEBUI_DIR"
echo ""
echo "============================================================"
echo -e "${YELLOW}  PASSOS MANUAIS RESTANTES (fazer no Replit)${NC}"
echo "============================================================"
echo ""
echo "  1. No painel do Replit, abra 'Workflows'"
echo "     Inicie os 3 workflows abaixo (clique Run em cada um):"
echo ""
echo "     [a] artifacts/hermes-webui: web"
echo "         Comando: bash /home/runner/workspace/artifacts/hermes-webui/start-hermes-webui.sh"
echo ""
echo "     [b] artifacts/api-server: API Server"
echo "         Comando: pnpm --filter @workspace/api-server run dev"
echo ""
echo "     [c] artifacts/mockup-sandbox: Component Preview Server"
echo "         Comando: pnpm --filter @workspace/mockup-sandbox run dev"
echo ""
echo "  2. Abra o preview (botão Open/Preview no topo do Replit)"
echo "     Você verá o wizard 'Welcome to Hermes Web UI'"
echo ""
echo "  3. Clique em Continue e configure sua chave de API:"
echo "     - OpenRouter: https://openrouter.ai/keys"
echo "     - OpenAI:     https://platform.openai.com/api-keys"
echo "     - Anthropic:  https://console.anthropic.com/keys"
echo ""
echo "  4. Selecione um modelo e clique em Finish."
echo "     O chat estara pronto para uso!"
echo ""
echo "============================================================"
