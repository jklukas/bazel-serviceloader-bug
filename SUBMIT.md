# How to Submit This Bug Report

## Repository Created ✅

This repository is now ready to share with the Bazel team!

**Location**: `~/bazel-serviceloader-bug/`
**Commit**: Initial commit with all reproduction files
**Status**: Clean git repository, ready to push

## Option 1: Push to GitHub (Recommended)

### Step 1: Create GitHub Repository

1. Go to https://github.com/new
2. Repository name: `bazel-serviceloader-bug` (or similar)
3. Description: "Reproduction of ServiceLoader duplicate discovery bug in Bazel 8.4.2+"
4. **Public** repository
5. **Don't** initialize with README (we already have one)
6. Click "Create repository"

### Step 2: Push This Repository

```bash
cd ~/bazel-serviceloader-bug

# Add your GitHub repository as remote
git remote add origin https://github.com/YOUR_USERNAME/bazel-serviceloader-bug.git

# Push
git push -u origin main
```

### Step 3: File GitHub Issue

1. Go to https://github.com/bazelbuild/bazel/issues/new
2. Title: `--incompatible_compact_repo_mapping_manifest causes ServiceLoader duplicate discoveries`
3. Body: Use content from `README.md`
4. Add link: "Full reproduction: https://github.com/YOUR_USERNAME/bazel-serviceloader-bug"
5. Labels: `bug`, `P1`, `team-Rules-Java`, `untriaged`
6. Submit!

## Option 2: Create Archive

If you don't want to use GitHub:

```bash
cd ~
tar -czf bazel-serviceloader-bug.tar.gz bazel-serviceloader-bug/
```

Then attach `bazel-serviceloader-bug.tar.gz` to Bazel GitHub issue.

## What to Include in Issue Report

### Title
```
--incompatible_compact_repo_mapping_manifest causes ServiceLoader duplicate discoveries
```

### Description Template

```markdown
## Summary

The `--incompatible_compact_repo_mapping_manifest` flag (default enabled in Bazel 8.4.2+) 
causes Java's ServiceLoader to discover the same service implementation multiple times, 
breaking production deployments.

## Reproduction

I've created a minimal reproduction repository: [link to your repo]

The repo includes:
- ✅ Working minimal example using module extensions
- ✅ Test scripts to demonstrate the issue
- ✅ Comprehensive source code analysis pointing to exact lines in Bazel
- ✅ Proposed fixes with trade-off analysis
- ✅ Tests added to Bazel's test suite

### Quick Start

```bash
git clone [your repo URL]
cd bazel-serviceloader-bug

# Demonstrates the issue
bazel run --incompatible_compact_repo_mapping_manifest //:consumer

# Shows correct behavior
bazel run --incompatible_compact_repo_mapping_manifest=false //:consumer
```

## Root Cause

**File**: `src/main/java/com/google/devtools/build/lib/analysis/RepoMappingManifestAction.java`
**Lines**: 204-226

The compact format uses wildcards (`+ext+*`) to merge repos with identical mappings.
This is semantically correct for repository NAME resolution but creates ambiguity 
in RESOURCE resolution, causing ClassLoader to discover duplicates.

See `BAZEL_SOURCE_ANALYSIS.md` in reproduction repo for detailed analysis.

## Impact

This broke our production Spark deployment:
- **Error**: `IllegalArgumentException: Component with id 'xxx' already exists`
- **Frequency**: Every deployment since upgrading to Bazel 8.4.2
- **Workaround**: `--noincompatible_compact_repo_mapping_manifest` (loses performance benefit)

Affects any Java code using:
- ServiceLoader
- ClassLoader.getResources()
- Resource-based plugin discovery

## Proposed Fix

Expand wildcards at runtime before ClassLoader sees them:

```java
// In runtime ClassLoader setup
if (repoPattern.contains("*")) {
  List<String> concrete = expandWildcard(repoPattern);
  for (String repo : concrete) {
    classpath.add(resolveRepoToJar(repo));
  }
}
```

This preserves the compact manifest (performance) while fixing ClassLoader 
ambiguity (correctness).

See `PROPOSED_FIXES.md` for detailed analysis of 5 different fix options.

## Tests

I've added comprehensive tests to Bazel's test suite:

**File**: `src/test/java/com/google/devtools/build/lib/analysis/RunfilesRepoMappingManifestTest.java`

**Tests**:
- `compactRepoMapping_causesServiceLoaderAmbiguity()`
- `nonCompactRepoMapping_avoidsServiceLoaderAmbiguity()`

These verify the manifest format and demonstrate the issue.

## Additional Materials

In the reproduction repository:
- `README.md` - Overview and quick start
- `BAZEL_SOURCE_ANALYSIS.md` - Exact locations in Bazel source
- `PROPOSED_FIXES.md` - 5 fix options with pros/cons
- `ANALYSIS.md` - Why this is a bug vs working as intended
- Working test code demonstrating the issue

Happy to provide additional debugging information or help implement a fix!
```

## After Submitting

1. **Share the issue link** with your team
2. **Monitor for responses** - Bazel team typically responds within 1-3 days
3. **Test proposed fixes** if they provide a patch
4. **Update your team** on progress

## Your Defensive Fix

Remember, you've already implemented a defensive fix in your production code 
(`AllInteractionTransformer.scala`) by adding explicit component IDs. This 
workaround will keep production running while waiting for Bazel fix.

## Timeline Expectations

- **Issue acknowledged**: 1-3 days
- **Fix development**: 1-2 weeks (depending on complexity)
- **Fix in release**: Next Bazel release (typically monthly)
- **Workaround**: Use `--noincompatible_compact_repo_mapping_manifest` flag

## Summary

You now have:
- ✅ Clean git repository ready to share
- ✅ Comprehensive documentation
- ✅ Working reproduction case
- ✅ Tests added to Bazel repository
- ✅ Defensive fix in production code
- ✅ Multiple proposed solutions

Everything is ready for submission! 🚀

