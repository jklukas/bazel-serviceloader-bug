#!/bin/bash

echo "=============================================="
echo "Module Extension ServiceLoader Test"
echo "=============================================="
echo ""

# Clean previous builds
echo "Cleaning previous builds..."
bazel clean
echo ""

# Test 1: WITH the flag
echo "=========================================="
echo "TEST 1: With --incompatible_compact_repo_mapping_manifest"
echo "=========================================="
echo ""

if bazel run --incompatible_compact_repo_mapping_manifest //:consumer 2>&1; then
    TEST1_RESULT="✅ PASSED"
    TEST1_PASS=true
else
    TEST1_RESULT="❌ FAILED"
    TEST1_PASS=false
fi

echo ""
echo "TEST 1: $TEST1_RESULT"
echo ""

sleep 2

# Clean between tests
echo "Cleaning for next test..."
bazel clean
echo ""

# Test 2: WITHOUT the flag
echo "=========================================="
echo "TEST 2: Without --incompatible_compact_repo_mapping_manifest"
echo "=========================================="
echo ""

if bazel run --incompatible_compact_repo_mapping_manifest=false //:consumer 2>&1; then
    TEST2_RESULT="✅ PASSED"
    TEST2_PASS=true
else
    TEST2_RESULT="❌ FAILED"
    TEST2_PASS=false
fi

echo ""
echo "TEST 2: $TEST2_RESULT"
echo ""

# Summary
echo "=========================================="
echo "Summary"
echo "=========================================="
echo ""
echo "TEST 1 (with flag):     $TEST1_RESULT"
echo "TEST 2 (without flag):  $TEST2_RESULT"
echo ""

if [ "$TEST1_PASS" = false ] && [ "$TEST2_PASS" = true ]; then
    echo "🎯 CONFIRMED: --incompatible_compact_repo_mapping_manifest"
    echo "   causes ServiceLoader duplicate discoveries with module extensions"
    exit 1
elif [ "$TEST1_PASS" = true ] && [ "$TEST2_PASS" = true ]; then
    echo "✅ Both tests passed"
    exit 0
else
    echo "⚠️  Unexpected test results"
    exit 1
fi

