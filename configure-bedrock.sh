#!/bin/bash
#
# configure-bedrock.sh - Configure OpenClaw for AWS Bedrock with inference profile models
#
# Author: James Mwaniki <james.maina.smarttax@gmail.com>
# Repository: https://github.com/jmwaniki/openclaw-bedrock-aws
#
# This script adds the necessary inference profile model definitions to OpenClaw's
# configuration, enabling it to work with AWS Bedrock's on-demand model invocation.
#
# Usage:
#   ./configure-bedrock.sh [OPTIONS]
#
# Options:
#   --model MODEL_ID      Primary model inference profile ID (default: us.anthropic.claude-opus-4-5-20251101-v1:0)
#   --fallback MODEL_ID   Fallback model inference profile ID (default: us.anthropic.claude-sonnet-4-5-20250929-v1:0)
#   --region REGION       AWS region (default: us-east-1)
#   --force               Overwrite existing configuration
#   --dry-run             Show what would be done without making changes
#   --help                Show this help message
#

set -euo pipefail

# Default values
MODEL_ID="${MODEL_ID:-us.anthropic.claude-opus-4-5-20251101-v1:0}"
FALLBACK_MODEL_ID="${FALLBACK_MODEL_ID:-us.anthropic.claude-sonnet-4-5-20250929-v1:0}"
AWS_REGION="${AWS_REGION:-us-east-1}"
OPENCLAW_DIR="${OPENCLAW_DIR:-$HOME/.openclaw}"
FORCE=false
DRY_RUN=false

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1" >&2; }

# Help message
show_help() {
    cat << EOF
OpenClaw Bedrock Configuration Script

Configure OpenClaw to use AWS Bedrock with inference profile model IDs.

USAGE:
    $0 [OPTIONS]

OPTIONS:
    --model MODEL_ID      Primary model inference profile ID
                          Default: us.anthropic.claude-opus-4-5-20251101-v1:0

    --fallback MODEL_ID   Fallback model inference profile ID
                          Default: us.anthropic.claude-sonnet-4-5-20250929-v1:0

    --region REGION       AWS region for Bedrock API
                          Default: us-east-1

    --force               Overwrite existing models configuration

    --dry-run             Show what would be done without making changes

    --help                Show this help message

AVAILABLE MODELS:
    Claude Opus 4.5:    us.anthropic.claude-opus-4-5-20251101-v1:0
    Claude Sonnet 4.5:  us.anthropic.claude-sonnet-4-5-20250929-v1:0
    Claude Sonnet 4:    us.anthropic.claude-sonnet-4-20250514-v1:0
    Claude Opus 4.5 (Global): global.anthropic.claude-opus-4-5-20251101-v1:0

ENVIRONMENT VARIABLES:
    AWS_ACCESS_KEY_ID       AWS access key (required if not using IAM role)
    AWS_SECRET_ACCESS_KEY   AWS secret key (required if not using IAM role)
    AWS_REGION              AWS region (can also use --region)
    OPENCLAW_DIR            OpenClaw configuration directory

EXAMPLES:
    # Basic setup with defaults (Claude Opus 4.5)
    $0

    # Use Claude Sonnet as primary model
    $0 --model us.anthropic.claude-sonnet-4-5-20250929-v1:0

    # Use global inference profile
    $0 --model global.anthropic.claude-opus-4-5-20251101-v1:0

    # Different region
    $0 --region us-west-2

    # Preview changes
    $0 --dry-run

EOF
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --model)
            MODEL_ID="$2"
            shift 2
            ;;
        --fallback)
            FALLBACK_MODEL_ID="$2"
            shift 2
            ;;
        --region)
            AWS_REGION="$2"
            shift 2
            ;;
        --force)
            FORCE=true
            shift
            ;;
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --help|-h)
            show_help
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
done

# Check prerequisites
check_prerequisites() {
    log_info "Checking prerequisites..."

    # Check if OpenClaw is installed
    if ! command -v openclaw &> /dev/null; then
        log_error "OpenClaw is not installed. Install with: npm install -g openclaw"
        exit 1
    fi

    # Check if jq is available (for JSON manipulation)
    if ! command -v jq &> /dev/null; then
        log_warn "jq not found. Installing may be required for complex configurations."
    fi

    # Check AWS credentials
    if [[ -z "${AWS_ACCESS_KEY_ID:-}" ]] && [[ -z "${AWS_PROFILE:-}" ]]; then
        # Check if we're on EC2 with an instance profile
        if curl -s --connect-timeout 1 http://169.254.169.254/latest/meta-data/iam/security-credentials/ &> /dev/null; then
            log_info "Using EC2 instance profile for AWS credentials"
        else
            log_warn "No AWS credentials found. Set AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY"
        fi
    fi

    # Verify Bedrock access
    log_info "Verifying Bedrock access..."
    if aws bedrock list-inference-profiles --region "$AWS_REGION" --query "inferenceProfileSummaries[0].inferenceProfileId" --output text &> /dev/null; then
        log_success "Bedrock access verified"
    else
        log_warn "Could not verify Bedrock access. Continuing anyway..."
    fi

    log_success "Prerequisites check passed"
}

# Test model access
test_model_access() {
    log_info "Testing model access: $MODEL_ID"

    local test_result
    test_result=$(aws bedrock-runtime converse \
        --model-id "$MODEL_ID" \
        --region "$AWS_REGION" \
        --messages '[{"role":"user","content":[{"text":"test"}]}]' \
        --query "output.message.content[0].text" \
        --output text 2>&1) || true

    if [[ -n "$test_result" ]] && [[ "$test_result" != *"error"* ]] && [[ "$test_result" != *"Error"* ]]; then
        log_success "Model access verified: $MODEL_ID"
        return 0
    else
        log_warn "Could not verify model access. Error: $test_result"
        return 1
    fi
}

# Create models configuration
create_models_config() {
    cat << EOF
{
  "providers": {
    "amazon-bedrock": {
      "baseUrl": "https://bedrock-runtime.${AWS_REGION}.amazonaws.com",
      "api": "bedrock-converse-stream",
      "auth": "aws-sdk",
      "models": [
        {
          "id": "${MODEL_ID}",
          "name": "Primary Model (Inference Profile)",
          "reasoning": false,
          "input": ["text", "image"],
          "cost": {"input": 0, "output": 0, "cacheRead": 0, "cacheWrite": 0},
          "contextWindow": 200000,
          "maxTokens": 32000
        },
        {
          "id": "${FALLBACK_MODEL_ID}",
          "name": "Fallback Model (Inference Profile)",
          "reasoning": false,
          "input": ["text", "image"],
          "cost": {"input": 0, "output": 0, "cacheRead": 0, "cacheWrite": 0},
          "contextWindow": 200000,
          "maxTokens": 8192
        }
      ]
    }
  }
}
EOF
}

# Update OpenClaw configuration
update_config() {
    local config_file="$OPENCLAW_DIR/openclaw.json"

    if [[ ! -f "$config_file" ]]; then
        log_error "OpenClaw config not found at $config_file"
        log_info "Run 'openclaw setup' first to initialize OpenClaw"
        exit 1
    fi

    # Backup existing config
    local backup_file="${config_file}.bak.$(date +%Y%m%d_%H%M%S)"
    if [[ "$DRY_RUN" == false ]]; then
        cp "$config_file" "$backup_file"
        log_info "Backed up config to: $backup_file"
    fi

    # Check if models section already exists
    if grep -q '"models"' "$config_file" && grep -q '"providers"' "$config_file" && [[ "$FORCE" == false ]]; then
        log_warn "Models configuration already exists. Use --force to overwrite."
        exit 1
    fi

    # Create updated configuration using jq if available, otherwise use sed
    if command -v jq &> /dev/null; then
        local models_config
        models_config=$(create_models_config)

        local new_config
        new_config=$(jq --argjson models "$models_config" \
            --arg model "amazon-bedrock/$MODEL_ID" \
            --arg fallback "amazon-bedrock/$FALLBACK_MODEL_ID" '
            .models = $models |
            .agents.defaults.model.primary = $model |
            .agents.defaults.model.fallbacks = [$fallback] |
            .agents.defaults.models[$model] = {} |
            .agents.defaults.models[$fallback] = {}
        ' "$config_file")

        if [[ "$DRY_RUN" == true ]]; then
            log_info "Would update $config_file with:"
            echo "$new_config" | head -50
            echo "..."
        else
            echo "$new_config" > "$config_file"
            log_success "Updated $config_file"
        fi
    else
        log_warn "jq not found, using fallback method"
        # Fallback: Create a Python script to update JSON
        python3 << PYTHON_EOF
import json
import sys

config_file = "$config_file"
model_id = "$MODEL_ID"
fallback_id = "$FALLBACK_MODEL_ID"
aws_region = "$AWS_REGION"
dry_run = "$DRY_RUN" == "true"

with open(config_file, 'r') as f:
    config = json.load(f)

# Add models section
config['models'] = {
    'providers': {
        'amazon-bedrock': {
            'baseUrl': f'https://bedrock-runtime.{aws_region}.amazonaws.com',
            'api': 'bedrock-converse-stream',
            'auth': 'aws-sdk',
            'models': [
                {
                    'id': model_id,
                    'name': 'Primary Model (Inference Profile)',
                    'reasoning': False,
                    'input': ['text', 'image'],
                    'cost': {'input': 0, 'output': 0, 'cacheRead': 0, 'cacheWrite': 0},
                    'contextWindow': 200000,
                    'maxTokens': 32000
                },
                {
                    'id': fallback_id,
                    'name': 'Fallback Model (Inference Profile)',
                    'reasoning': False,
                    'input': ['text', 'image'],
                    'cost': {'input': 0, 'output': 0, 'cacheRead': 0, 'cacheWrite': 0},
                    'contextWindow': 200000,
                    'maxTokens': 8192
                }
            ]
        }
    }
}

# Update agents.defaults.model
if 'agents' not in config:
    config['agents'] = {'defaults': {}}
if 'defaults' not in config['agents']:
    config['agents']['defaults'] = {}

config['agents']['defaults']['model'] = {
    'primary': f'amazon-bedrock/{model_id}',
    'fallbacks': [f'amazon-bedrock/{fallback_id}']
}
config['agents']['defaults']['models'] = {
    f'amazon-bedrock/{model_id}': {},
    f'amazon-bedrock/{fallback_id}': {}
}

if dry_run:
    print(json.dumps(config, indent=2)[:2000])
    print("...")
else:
    with open(config_file, 'w') as f:
        json.dump(config, f, indent=2)
    print(f"Updated {config_file}")
PYTHON_EOF
    fi
}

# Create environment file
create_env_file() {
    local env_file="$OPENCLAW_DIR/.env"

    if [[ "$DRY_RUN" == true ]]; then
        log_info "Would create/update $env_file with:"
        cat << EOF
# AWS Bedrock Configuration
export AWS_REGION=$AWS_REGION
export AWS_DEFAULT_REGION=$AWS_REGION
export CLAUDE_CODE_USE_BEDROCK=1
export CLAUDE_CODE_MAX_OUTPUT_TOKENS=32000
export MAX_THINKING_TOKENS=16000
EOF
        return
    fi

    cat > "$env_file" << EOF
# AWS Bedrock Configuration (generated by configure-bedrock.sh)
export AWS_REGION=$AWS_REGION
export AWS_DEFAULT_REGION=$AWS_REGION
export CLAUDE_CODE_USE_BEDROCK=1
export CLAUDE_CODE_MAX_OUTPUT_TOKENS=32000
export MAX_THINKING_TOKENS=16000

# Add your AWS credentials if not using IAM role:
# export AWS_ACCESS_KEY_ID=your_access_key
# export AWS_SECRET_ACCESS_KEY=your_secret_key
EOF

    log_success "Created environment file: $env_file"
    log_info "Source it with: source $env_file"
}

# Verify configuration
verify_config() {
    log_info "Verifying OpenClaw configuration..."

    if [[ "$DRY_RUN" == true ]]; then
        log_info "Skipping verification in dry-run mode"
        return
    fi

    # Source env file
    source "$OPENCLAW_DIR/.env" 2>/dev/null || true

    # Check models
    local models_output
    models_output=$(openclaw models 2>&1) || true

    if echo "$models_output" | grep -q "$MODEL_ID"; then
        log_success "Model configuration verified: $MODEL_ID"
    else
        log_warn "Model not found in configuration. You may need to restart OpenClaw."
    fi

    echo ""
    echo "$models_output"
}

# Main
main() {
    echo ""
    echo "========================================"
    echo "  OpenClaw Bedrock Configuration"
    echo "========================================"
    echo ""
    echo "Primary Model:  $MODEL_ID"
    echo "Fallback Model: $FALLBACK_MODEL_ID"
    echo "AWS Region:     $AWS_REGION"
    echo "Config Dir:     $OPENCLAW_DIR"
    echo ""

    if [[ "$DRY_RUN" == true ]]; then
        log_warn "Running in dry-run mode - no changes will be made"
        echo ""
    fi

    check_prerequisites

    # Optionally test model access
    if [[ -n "${AWS_ACCESS_KEY_ID:-}" ]] || curl -s --connect-timeout 1 http://169.254.169.254/latest/meta-data/ &> /dev/null; then
        test_model_access || true
    fi

    update_config
    create_env_file
    verify_config

    echo ""
    echo "========================================"
    log_success "Configuration complete!"
    echo "========================================"
    echo ""
    echo "Next steps:"
    echo "  1. Source the environment: source $OPENCLAW_DIR/.env"
    echo "  2. Test the agent: openclaw agent --local --session-id test --message 'Hello'"
    echo "  3. Start the gateway: openclaw gateway"
    echo ""
}

main "$@"
