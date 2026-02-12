# Contributing to Save to KB

Thank you for your interest in contributing to Save to KB! This document provides guidelines for contributing to the project.

## Code of Conduct

Be respectful, constructive, and professional in all interactions.

## How to Contribute

### Reporting Bugs

If you find a bug, please create an issue with:
- Clear description of the problem
- Steps to reproduce
- Expected vs actual behavior
- iOS version and device type
- Screenshots if applicable

### Suggesting Features

Feature requests are welcome! Please:
- Check if the feature has already been requested
- Clearly describe the use case
- Explain why it would benefit users
- Consider implementation complexity

### Pull Requests

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Make your changes
4. Write or update tests if applicable
5. Follow the existing code style
6. Commit with clear messages
7. Push to your fork
8. Open a Pull Request

## Development Guidelines

### Code Style

- Follow Swift API Design Guidelines
- Use meaningful variable names
- Add comments for complex logic
- Keep functions focused and small
- Use SwiftLint (if configured)

### Commit Messages

Use conventional commits format:
```
feat: Add semantic search highlighting
fix: Resolve OCR crash on large images
docs: Update setup instructions
refactor: Simplify SyncManager logic
```

### Testing

- Test on multiple iOS versions (17.0+)
- Test both iPhone and iPad layouts
- Verify ShareExtension works from various apps
- Check memory usage (especially in ShareExtension)

## Areas for Contribution

### High Priority
- [ ] Performance optimizations
- [ ] Accessibility improvements
- [ ] Bug fixes
- [ ] Documentation improvements

### Medium Priority
- [ ] UI/UX enhancements
- [ ] New capture methods
- [ ] Additional export formats
- [ ] Localization

### Nice to Have
- [ ] iPad-specific layouts
- [ ] Apple Watch companion
- [ ] Siri shortcuts
- [ ] Widgets

## Questions?

Feel free to open an issue for discussion before starting work on major changes.

## License

By contributing, you agree that your contributions will be licensed under the same terms as the project.
