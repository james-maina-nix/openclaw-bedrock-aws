# OpenClaw on AWS with Bedrock

Deploy OpenClaw with Amazon Bedrock for Claude Opus, Sonnet, and other foundation models - using AWS-native authentication and infrastructure.

## Why This Solution?

OpenClaw's built-in Bedrock discovery uses `ListFoundationModelsCommand`, which returns base model IDs (e.g., `anthropic.claude-opus-4-5-20251101-v1:0`). However, AWS Bedrock requires **inference profile IDs** (e.g., `us.anthropic.claude-opus-4-5-20251101-v1:0`) for on-demand model invocation.

This solution provides:
- Pre-configured inference profile model definitions
- CloudFormation templates for one-click AWS deployment
- Configuration scripts for existing OpenClaw installations
- IAM role-based authentication (no API keys needed)

## Quick Start

### Option 1: Configure Existing Installation

If you already have OpenClaw installed:

```bash
# Clone this repo
git clone https://github.com/YOUR_USERNAME/openclaw-bedrock-aws.git
cd openclaw-bedrock-aws

# Run the configuration script
./configure-bedrock.sh
```

### Option 2: Deploy on AWS (CloudFormation)

[![Launch Stack](https://s3.amazonaws.com/cloudformation-examples/cloudformation-launch-stack.png)](https://console.aws.amazon.com/cloudformation/home?region=us-east-1#/stacks/new?stackName=openclaw-bedrock&templateURL=https://YOUR_BUCKET.s3.amazonaws.com/openclaw-bedrock.yaml)

Or deploy manually:

```bash
aws cloudformation create-stack \
  --stack-name openclaw-bedrock \
  --template-body file://openclaw-bedrock.yaml \
  --capabilities CAPABILITY_IAM \
  --parameters \
    ParameterKey=ModelId,ParameterValue=us.anthropic.claude-opus-4-5-20251101-v1:0 \
    ParameterKey=InstanceType,ParameterValue=t4g.medium
```

## Supported Models

| Model | Inference Profile ID | Notes |
|-------|---------------------|-------|
| Claude Opus 4.5 | `us.anthropic.claude-opus-4-5-20251101-v1:0` | Most capable, recommended |
| Claude Sonnet 4.5 | `us.anthropic.claude-sonnet-4-5-20250929-v1:0` | Balanced performance/cost |
| Claude Opus 4.5 (Global) | `global.anthropic.claude-opus-4-5-20251101-v1:0` | Cross-region routing |
| Claude Sonnet 4 | `us.anthropic.claude-sonnet-4-20250514-v1:0` | Previous generation |

### Finding Available Models

List inference profiles in your region:

```bash
aws bedrock list-inference-profiles --region us-east-1 \
  --query "inferenceProfileSummaries[?contains(inferenceProfileId, 'anthropic')].inferenceProfileId"
```

## Manual Configuration

If you prefer to configure manually, add this to your `~/.openclaw/openclaw.json`:

```json
{
  "models": {
    "providers": {
      "amazon-bedrock": {
        "baseUrl": "https://bedrock-runtime.us-east-1.amazonaws.com",
        "api": "bedrock-converse-stream",
        "auth": "aws-sdk",
        "models": [
          {
            "id": "us.anthropic.claude-opus-4-5-20251101-v1:0",
            "name": "Claude Opus 4.5",
            "reasoning": false,
            "input": ["text", "image"],
            "cost": {"input": 0, "output": 0, "cacheRead": 0, "cacheWrite": 0},
            "contextWindow": 200000,
            "maxTokens": 32000
          },
          {
            "id": "us.anthropic.claude-sonnet-4-5-20250929-v1:0",
            "name": "Claude Sonnet 4.5",
            "reasoning": false,
            "input": ["text", "image"],
            "cost": {"input": 0, "output": 0, "cacheRead": 0, "cacheWrite": 0},
            "contextWindow": 200000,
            "maxTokens": 8192
          }
        ]
      }
    }
  },
  "agents": {
    "defaults": {
      "model": {
        "primary": "amazon-bedrock/us.anthropic.claude-opus-4-5-20251101-v1:0",
        "fallbacks": ["amazon-bedrock/us.anthropic.claude-sonnet-4-5-20250929-v1:0"]
      }
    }
  }
}
```

Set environment variables:

```bash
export AWS_ACCESS_KEY_ID=your_access_key
export AWS_SECRET_ACCESS_KEY=your_secret_key
export AWS_REGION=us-east-1
export CLAUDE_CODE_USE_BEDROCK=1
```

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                        AWS Cloud                            │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────────┐  │
│  │   EC2       │    │   Bedrock   │    │   CloudTrail    │  │
│  │  OpenClaw   │───▶│   Runtime   │───▶│   (Audit Logs)  │  │
│  │  Gateway    │    │             │    │                 │  │
│  └─────────────┘    └─────────────┘    └─────────────────┘  │
│        │                   │                                 │
│        │            ┌──────┴──────┐                         │
│        │            │ IAM Role    │                         │
│        └────────────│ (No API     │                         │
│                     │  Keys!)     │                         │
│                     └─────────────┘                         │
└─────────────────────────────────────────────────────────────┘
```

## Security

- **IAM Authentication**: Uses AWS SDK credentials, no API keys stored
- **VPC Endpoints**: Optional private networking (no internet exposure)
- **CloudTrail**: Full audit logging of all Bedrock API calls
- **Encryption**: All data encrypted in transit (TLS 1.2+)

## Cost Optimization

| Strategy | Savings |
|----------|---------|
| Use Graviton (ARM) instances | 20-40% vs x86 |
| Use Claude Sonnet instead of Opus | ~60% per token |
| AWS Savings Plans | 30-40% on EC2 |
| Spot Instances (non-production) | Up to 90% |

## Troubleshooting

### "Unknown model" Error

OpenClaw doesn't recognize the inference profile ID. Run:

```bash
./configure-bedrock.sh --force
```

### "Missing auth" Warning

This warning can be ignored if AWS credentials are set in environment variables. Verify with:

```bash
aws sts get-caller-identity
```

### Model Access Denied

Enable model access in AWS Console:
1. Go to Amazon Bedrock → Model access
2. Request access to Claude models
3. Wait for approval (usually instant)

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## License

This project is licensed under the MIT License - see [LICENSE](LICENSE) file.

## Author

**James Mwaniki** - [james.maina.smarttax@gmail.com](mailto:james.maina.smarttax@gmail.com)

This solution was developed to address the inference profile ID requirement in AWS Bedrock, enabling OpenClaw users to seamlessly use Claude and other foundation models on AWS infrastructure.

## Acknowledgments

- Inspired by [aws-samples/sample-Moltbot-on-AWS-with-Bedrock](https://github.com/aws-samples/sample-Moltbot-on-AWS-with-Bedrock)
- Built with assistance from Claude (Anthropic)
- Thanks to the OpenClaw team for creating a great AI assistant platform

## Related

- [OpenClaw Documentation](https://docs.openclaw.ai)
- [AWS Bedrock User Guide](https://docs.aws.amazon.com/bedrock/)
- [Anthropic Claude Documentation](https://docs.anthropic.com)
