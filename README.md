# Bazel ServiceLoader Duplicate Discovery Bug

**Bug Report for**: https://github.com/bazelbuild/bazel/issues

## Summary

The `--incompatible_compact_repo_mapping_manifest` flag (enabled by default in Bazel 8.4.2) causes Java's `ServiceLoader` to discover the same service implementation multiple times. This breaks production deployments using ServiceLoader for component discovery.

## Issue

When module extensions generate multiple repositories with identical service implementations, the compact repo mapping format uses wildcard patterns (`+ext+*`) instead of individual entries. This creates ambiguity in Java's ClassLoader resource resolution, causing `META-INF/services` files to be discovered multiple times.

**Error**:
```
java.lang.IllegalArgumentException: Component with id 'xxx' already exists
```

## Environment

- **Bazel Version**: 8.4.2+
- **Flag**: `--incompatible_compact_repo_mapping_manifest` (enabled by default)
- **Affected**: Java code using `ServiceLoader`, `ClassLoader.getResources()`, or similar resource loading mechanisms
- **Platform**: All platforms (reproduced on Linux/AWS)

## Reproduction

This repository contains a minimal reproduction using Bazel module extensions.

### Quick Start

```bash
# Test WITH the problematic flag (should demonstrate the issue)
bazel run --incompatible_compact_repo_mapping_manifest //:consumer

# Test WITHOUT the flag (should work correctly)
bazel run --incompatible_compact_repo_mapping_manifest=false //:consumer
```

### What This Tests

1. **Module Extension**: `service_libs.bzl` generates two repositories (`service_lib1`, `service_lib2`)
2. **Identical Services**: Each repo contains the same `META-INF/services/com.example.MyService` file
3. **ServiceLoader Discovery**: Consumer uses `ServiceLoader.load()` to discover services
4. **Expected**: Discovers service once (or once per repo, but no duplicates of the same physical resource)
5. **Actual with flag**: May discover the same service multiple times due to wildcard pattern ambiguity

## Root Cause

### The Optimization

From `src/main/java/com/google/devtools/build/lib/analysis/RepoMappingManifestAction.java`:

```java
if (emitCompactRepoMapping) {
  // Merge repos with identical mappings into wildcard pattern
  String source = groupSize == 1 ? firstRepoName : replaceLastSegmentWithAsterisk(firstRepoName);
  // +ext+lib1, +ext+lib2 → +ext+*
}
```

**Purpose**: Reduce manifest size from O(N²) to O(N) for module extensions generating N repos.

**Problem**: The wildcard `+ext+*` creates ambiguity when Java's ClassLoader resolves resources.

### Why It Breaks

The repo_mapping manifest serves two purposes:
1. **Name resolution**: Mapping apparent names to canonical names ✅ Works
2. **Resource resolution**: ClassLoader finding physical JARs/resources ❌ Broken

With wildcard patterns:
- `+ext+*` could match multiple physical repos
- ClassLoader may load the same resource multiple times with different logical paths
- ServiceLoader discovers duplicates

### Evidence

**Without compact flag** (working):
```
+service_libs+service_lib1,service_libs,+service_libs+service_lib1
+service_libs+service_lib2,service_libs,+service_libs+service_lib2
```

**With compact flag** (broken):
```
+service_libs+*,service_libs,+service_libs+service_lib1
```

The wildcard makes it ambiguous which physical JAR(s) to load.

## Impact

### Real-World Scenario

This broke our production Spark deployment when we upgraded from Bazel 8.2.0 to 8.4.2:

- **Job**: Spark data processing pipeline
- **Component Discovery**: Uses ServiceLoader to find data transformation components
- **Error**: `IllegalArgumentException: Component with id '__gdc2a3c49-7edc-41b3-8afb-916b501d29a4' already exists`
- **Frequency**: Every deployment since enabling the flag
- **Workaround**: Disabled the flag (`--noincompatible_compact_repo_mapping_manifest`)

### Affected Code Patterns

Any Java code using:
- `ServiceLoader.load()`
- `ClassLoader.getResources()`
- `ClassLoader.findResources()`
- Resource-based plugin discovery
- Properties file loading from classpath

## Proposed Fixes

### Option 1: Expand Wildcards Before ClassLoader (Recommended)

Modify the runtime code that reads `_repo_mapping` to expand wildcards before constructing the Java classpath:

```java
// Instead of: classpath = [+ext+*]
// Expand to: classpath = [+ext+lib1, +ext+lib2]
```

**Pros**: Preserves compact manifest, fixes ClassLoader ambiguity
**Cons**: Requires runtime expansion logic

### Option 2: Disable Compact Mode for JARs with ServiceLoader Files

Detect `META-INF/services/*` files and don't merge those repos:

```java
if (repoContainsServiceLoaderFiles(repo)) {
  return false; // Don't merge
}
```

**Pros**: Surgical fix for specific issue
**Cons**: Doesn't fix other resource-loading scenarios

### Option 3: Separate Manifests for Name vs Resource Resolution

Create two files:
- `_repo_mapping` (compact, for name resolution)
- `_repo_classpath` (non-compact, for resource resolution)

**Pros**: Clean separation of concerns
**Cons**: More complex, requires changes to multiple systems

## Tests

Added comprehensive tests to Bazel repository:

**File**: `src/test/java/com/google/devtools/build/lib/analysis/RunfilesRepoMappingManifestTest.java`

**Tests**:
1. `compactRepoMapping_causesServiceLoaderAmbiguity()` - Demonstrates wildcard generation
2. `nonCompactRepoMapping_avoidsServiceLoaderAmbiguity()` - Shows correct behavior

These tests verify the manifest format but don't execute Java code. This repository provides actual runtime reproduction.

## Related Issues

- Flag introduced: https://github.com/bazelbuild/bazel/pull/26420
- Enables compact repo mapping for performance
- Default enabled in Bazel 8.4.2+

## Workaround

Until fixed, disable the flag:

```bash
# In .bazelrc
build --noincompatible_compact_repo_mapping_manifest

# Or via command line
bazel build --noincompatible_compact_repo_mapping_manifest ...
```

## Files in This Repository

- `MODULE.bazel` - Module definition using extension
- `service_libs.bzl` - Extension generating service repos
- `BUILD.bazel` - Binary consuming both service libraries
- `ServiceConsumer.java` - Demonstrates ServiceLoader discovery
- `test.sh` - Quick test script
- `compare.sh` - Compare behavior with/without flag

## Additional Resources

- **Source Analysis**: See `BAZEL_SOURCE_ANALYSIS.md` for deep dive into Bazel source code
- **Fix Proposals**: See `PROPOSED_FIXES.md` for detailed fix options
- **Analysis**: See `ANALYSIS.md` for why this is a bug vs working as intended

## Contact

This issue affects production deployments. Happy to provide additional debugging information, test patches, or help with implementation of a fix.

