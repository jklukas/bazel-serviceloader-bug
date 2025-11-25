#!/bin/bash

set -e

echo "=== Module Extension Repo Mapping Test ==="
echo ""
echo "This test uses Bazel module extensions to generate multiple repos,"
echo "each providing the same ServiceLoader service."
echo ""
echo "With --incompatible_compact_repo_mapping_manifest, the repo mapping"
echo "uses wildcards (+ext+*) which may cause duplicate discoveries."
echo ""

echo "Building with --incompatible_compact_repo_mapping_manifest..."
echo ""

bazel run --incompatible_compact_repo_mapping_manifest //:consumer

echo ""
echo "Test completed!"

