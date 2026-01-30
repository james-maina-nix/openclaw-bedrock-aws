# Troubleshooting Guide

## Common Issues

### 1. "Unknown model" Error

**Symptom:**
```
Error: Unknown model: amazon-bedrock/us.anthropic.claude-opus-4-5-20251101-v1:0
```

**Cause:** OpenClaw's model registry doesn't include the inference profile model ID.

**Solution:**
```bash
# Run the configuration script
./configure-bedrock.sh --force

# Or manually add the model to ~/.openclaw/openclaw.json
```

### 2. "Invocation of model ID X with on-demand throughput isn't supported"

**Symptom:**
```
ValidationException: Invocation of model ID anthropic.claude-opus-4-5-20251101-v1:0
with on-demand throughput isn't supported.
```

**Cause:** Using foundation model ID instead of inference profile ID.

**Solution:**
Use inference profile IDs (with `us.` or `global.` prefix):
```
# Wrong
anthropic.claude-opus-4-5-20251101-v1:0

# Correct
us.anthropic.claude-opus-4-5-20251101-v1:0
```

### 3. "Missing auth" Warning

**Symptom:**
```
Missing auth
- amazon-bedrock Run `openclaw configure` or set an API key env var.
```

**Cause:** OpenClaw doesn't detect AWS credentials in its auth profile system.

**Solution:** This warning can be safely ignored if:
- AWS credentials are set via environment variables (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`)
- Running on EC2 with an IAM instance profile

Verify credentials work:
```bash
aws sts get-caller-identity
```

### 4. "Access Denied" or "UnauthorizedException"

**Symptom:**
```
AccessDeniedException: You don't have access to the model with the specified model ID.
```

**Cause:** Model access not enabled in AWS Bedrock console.

**Solution:**
1. Go to AWS Console → Amazon Bedrock → Model access
2. Click "Manage model access"
3. Enable access to Claude models
4. Wait for approval (usually instant for Claude)

### 5. "Could not load credentials"

**Symptom:**
```
CredentialsError: Could not load credentials from any providers
```

**Cause:** AWS credentials not configured.

**Solution:**

**Option A: Environment variables**
```bash
export AWS_ACCESS_KEY_ID=your_access_key
export AWS_SECRET_ACCESS_KEY=your_secret_key
export AWS_REGION=us-east-1
```

**Option B: AWS CLI configuration**
```bash
aws configure
```

**Option C: IAM instance profile (on EC2)**
Attach a role with Bedrock permissions to your EC2 instance.

### 6. Models.json keeps reverting

**Symptom:** Changes to `~/.openclaw/agents/main/agent/models.json` are overwritten.

**Cause:** OpenClaw regenerates this file from its internal model discovery.

**Solution:** Add models to `~/.openclaw/openclaw.json` under `models.providers` instead. This is the "explicit" configuration that gets merged with discovered models.

### 7. Timeout Errors

**Symptom:**
```
TimeoutError: Request timed out after 30000ms
```

**Cause:** Network issues or slow Bedrock response.

**Solution:**
```bash
# Check network connectivity to Bedrock
curl -I https://bedrock-runtime.us-east-1.amazonaws.com

# Increase timeout in OpenClaw
openclaw config set agents.defaults.timeout 120000
```

### 8. Region Mismatch

**Symptom:** Model works in one region but not another.

**Cause:** Inference profiles are region-specific.

**Solution:**
1. Use `global.` prefix for cross-region inference:
   ```
   global.anthropic.claude-opus-4-5-20251101-v1:0
   ```
2. Or ensure your AWS_REGION matches the model's region:
   ```bash
   export AWS_REGION=us-east-1
   ```

### 9. CloudFormation Stack Fails

**Symptom:** Stack creation fails with "Resource handler returned message"

**Common causes:**
- Invalid key pair name
- Insufficient IAM permissions
- VPC/subnet configuration issues

**Solution:**
```bash
# Check stack events for details
aws cloudformation describe-stack-events --stack-name openclaw-bedrock

# Common fixes:
# - Ensure key pair exists in the region
# - Check IAM permissions for creating roles
# - Verify VPC has internet access
```

### 10. Gateway Not Starting

**Symptom:** `openclaw gateway` fails to start.

**Cause:** Port already in use or configuration error.

**Solution:**
```bash
# Check if port is in use
lsof -i :18789

# Kill existing process
pkill -f "openclaw-gateway"

# Start with different port
openclaw gateway --port 18790
```

## Diagnostic Commands

```bash
# Check OpenClaw version
openclaw --version

# View model configuration
openclaw models

# List all available models
openclaw models list --all

# Check AWS credentials
aws sts get-caller-identity

# List available Bedrock models
aws bedrock list-foundation-models --region us-east-1

# List inference profiles
aws bedrock list-inference-profiles --region us-east-1

# Test Bedrock API directly
aws bedrock-runtime converse \
  --model-id us.anthropic.claude-opus-4-5-20251101-v1:0 \
  --region us-east-1 \
  --messages '[{"role":"user","content":[{"text":"test"}]}]'

# View OpenClaw logs
openclaw logs --tail 100

# Run health check
openclaw doctor
```

## Getting Help

1. Check this troubleshooting guide
2. Search [OpenClaw GitHub Issues](https://github.com/openclaw/openclaw/issues)
3. Open a new issue with:
   - OpenClaw version (`openclaw --version`)
   - Error message (full output)
   - Steps to reproduce
   - Configuration (sanitized)
