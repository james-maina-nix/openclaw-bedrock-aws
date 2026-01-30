# Contributing to OpenClaw Bedrock AWS

Thank you for your interest in contributing! This document provides guidelines for contributing to the project.

## Ways to Contribute

- **Bug Reports**: Found an issue? Open a GitHub issue with reproduction steps
- **Feature Requests**: Have an idea? Open an issue to discuss
- **Pull Requests**: Ready to contribute code? Follow the PR guidelines below
- **Documentation**: Help improve docs, examples, or tutorials

## Pull Request Guidelines

### Before Submitting

1. **Check existing issues/PRs** to avoid duplicates
2. **Test your changes** thoroughly
3. **Update documentation** if needed
4. **Follow code style** of the project

### PR Process

1. Fork the repository
2. Create a feature branch: `git checkout -b feature/my-feature`
3. Make your changes
4. Test thoroughly
5. Commit with clear messages
6. Push to your fork
7. Open a PR against `main`

### Commit Messages

Follow conventional commits:

```
feat: add inference profile support for Bedrock
fix: handle missing AWS credentials gracefully
docs: update README with new configuration options
test: add unit tests for model discovery
```

## Code Style

- Use consistent indentation (2 spaces for YAML, 4 for Python)
- Add comments for complex logic
- Keep functions focused and small
- Handle errors gracefully

## Testing

### CloudFormation Templates

```bash
# Validate template
aws cloudformation validate-template --template-body file://openclaw-bedrock.yaml

# Test deploy (use a test account)
aws cloudformation create-stack --stack-name test-openclaw ...
```

### Configuration Script

```bash
# Dry run
./configure-bedrock.sh --dry-run

# Test with mock
./configure-bedrock.sh --model test-model --dry-run
```

## Reporting Security Issues

Please do NOT open public issues for security vulnerabilities. Instead, email security concerns directly to the maintainers.

## Code of Conduct

Be respectful, inclusive, and constructive. We're all here to learn and build together.

## License

By contributing, you agree that your contributions will be licensed under the MIT License.
