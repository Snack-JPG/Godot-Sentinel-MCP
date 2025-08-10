#!/bin/bash

# Sentinel CI Runner
# Runs headless tests in CI environment

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="${GODOT_PROJECT_ROOT:-$(dirname "$SCRIPT_DIR")/game}"

if [ ! -d "$PROJECT_ROOT" ]; then
    echo "❌ Project root not found: $PROJECT_ROOT"
    echo "Set GODOT_PROJECT_ROOT environment variable"
    exit 1
fi

if [ ! -f "$PROJECT_ROOT/project.godot" ]; then
    echo "❌ Not a Godot project: $PROJECT_ROOT"
    exit 1
fi

echo "🤖 Running Sentinel CI tests..."
echo "📁 Project: $PROJECT_ROOT"
echo "🔧 Environment: ${CI:-local}"

cd "$PROJECT_ROOT"

# Ensure gdUnit4 is available
if [ ! -d "addons/gdUnit4" ]; then
    echo "❌ gdUnit4 not found. Tests cannot run."
    exit 1
fi

# Check if Godot is available
if ! command -v godot &> /dev/null; then
    echo "❌ Godot not found in PATH"
    echo "Install Godot 4.3+ or add it to PATH"
    exit 1
fi

# Check Godot version
GODOT_VERSION=$(godot --version 2>/dev/null || echo "unknown")
echo "🎮 Godot version: $GODOT_VERSION"

# Run tests with CI-friendly output
echo "🧪 Executing tests..."

# Run gdUnit4 in headless mode with CI optimizations
godot --headless \
      --no-header \
      --quiet \
      -s res://addons/gdUnit4/bin/gdUnit4.gd \
      -gexit 2>&1 | tee ci_test_output.log

TEST_EXIT_CODE=${PIPESTATUS[0]}

# Parse test results
TOTAL_TESTS=$(grep -o "Running [0-9]* tests" ci_test_output.log | grep -o "[0-9]*" | head -1 || echo "0")
PASSED_TESTS=$(grep -o "[0-9]* passed" ci_test_output.log | grep -o "[0-9]*" | head -1 || echo "0")
FAILED_TESTS=$(grep -o "[0-9]* failed" ci_test_output.log | grep -o "[0-9]*" | head -1 || echo "0")

echo ""
echo "📊 Test Results Summary:"
echo "   Total:  $TOTAL_TESTS"
echo "   Passed: $PASSED_TESTS"
echo "   Failed: $FAILED_TESTS"

# Generate JUnit XML report if jq is available (for CI integration)
if command -v jq &> /dev/null; then
    echo "📄 Generating JUnit report..."
    cat > test-results.xml << EOF
<?xml version="1.0" encoding="UTF-8"?>
<testsuites>
    <testsuite name="GodotTests" tests="$TOTAL_TESTS" failures="$FAILED_TESTS" errors="0" time="0">
        <!-- Test details would be parsed from gdUnit4 output -->
    </testsuite>
</testsuites>
EOF
fi

# Clean up
rm -f ci_test_output.log

if [ $TEST_EXIT_CODE -eq 0 ]; then
    echo "✅ All CI tests passed!"
else
    echo "❌ CI tests failed (exit code: $TEST_EXIT_CODE)"
fi

exit $TEST_EXIT_CODE