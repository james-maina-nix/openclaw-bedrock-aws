# Pull Request: Add Bedrock Inference Profile Support

**Author:** James Mwaniki ([@jmwaniki](https://github.com/jmwaniki))

## Summary

This PR adds support for AWS Bedrock inference profiles, fixing the "Invocation of model ID X with on-demand throughput isn't supported" error that occurs when trying to use certain Bedrock models.

## Problem

AWS Bedrock requires **inference profile IDs** for on-demand model invocation:
- Foundation model ID: `anthropic.claude-opus-4-5-20251101-v1:0`
- Inference profile ID: `us.anthropic.claude-opus-4-5-20251101-v1:0`

The current implementation uses `ListFoundationModelsCommand` which returns foundation model IDs. When these IDs are used with the Bedrock Converse API, AWS returns:

```
ValidationException: Invocation of model ID anthropic.claude-opus-4-5-20251101-v1:0
with on-demand throughput isn't supported. Retry your request with the ID or ARN of
an inference profile that contains this model.
```

## Solution

1. **Discover inference profiles** using `ListInferenceProfilesCommand` before discovering foundation models
2. **Build a mapping** from foundation model IDs to inference profile IDs
3. **Prefer inference profile IDs** when available, with fallback to foundation model IDs

## Changes

### `src/agents/bedrock-discovery.ts`

- Added `discoverInferenceProfiles()` function that calls `ListInferenceProfilesCommand`
- Added `resolveInferenceProfileId()` helper to map foundation models to inference profiles
- Modified `discoverBedrockModels()` to:
  - First discover inference profiles
  - For each foundation model, check if an inference profile exists
  - If yes, add both the inference profile version (preferred) and foundation version
  - If no, add only the foundation model

### Model Naming

Models are named to indicate their type:
- `Claude Opus 4.5 (Inference Profile)` - Uses inference profile ID
- `Claude Opus 4.5 (Foundation)` - Uses foundation model ID (backwards compatibility)

## Testing

### Manual Testing

```bash
# Before patch - fails with ValidationException
openclaw agent --local --message "test"

# After patch - works correctly
openclaw agent --local --message "test"
```

### Unit Tests

```typescript
describe('discoverInferenceProfiles', () => {
  it('should map foundation models to inference profiles', async () => {
    const profiles = await discoverInferenceProfiles(mockClient, 'us-east-1');
    expect(profiles.get('anthropic.claude-opus-4-5-20251101-v1:0'))
      .toBe('us.anthropic.claude-opus-4-5-20251101-v1:0');
  });

  it('should prefer regional over global profiles', async () => {
    // Given both us. and global. profiles exist
    const profiles = await discoverInferenceProfiles(mockClient, 'us-east-1');
    // Should prefer us. profile
    expect(profiles.get('anthropic.claude-opus-4-5-20251101-v1:0'))
      .toMatch(/^us\./);
  });
});
```

## Backwards Compatibility

- Foundation model IDs still work for models that don't require inference profiles
- Both inference profile and foundation versions are added to the model list
- Existing configurations using foundation model IDs will continue to work

## AWS Documentation

- [Inference Profiles](https://docs.aws.amazon.com/bedrock/latest/userguide/inference-profiles.html)
- [Cross-region inference](https://docs.aws.amazon.com/bedrock/latest/userguide/cross-region-inference.html)

## Checklist

- [x] Code follows project style guidelines
- [x] Added error handling for inference profile discovery
- [x] Backwards compatible with existing configurations
- [x] Tested with Claude Opus 4.5 and Sonnet 4.5
- [ ] Unit tests added (need to mock AWS SDK)
- [ ] Documentation updated

## Related Issues

- Fixes #XXX (Bedrock models fail with ValidationException)
- Related to: AWS Bedrock on-demand throughput changes
