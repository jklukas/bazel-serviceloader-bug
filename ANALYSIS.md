# Is This a Bug or Working As Intended?

## TL;DR

**This is a bug.** The compact repo mapping format is semantically correct for repository name resolution, but breaks resource resolution in Java's ClassLoader.

## The Feature's Design

### Intent
Reduce `_repo_mapping` manifest size from O(N²) to O(N) for module extensions generating N repositories.

### Method
Merge repositories with identical mappings using wildcards:
- **Before**: `+ext+lib1,foo,+ext+lib1` + `+ext+lib2,foo,+ext+lib1` + `+ext+lib3,foo,+ext+lib1`
- **After**: `+ext+*,foo,+ext+lib1`

### Why It Seems Correct

All repos from a module extension have **identical repository mappings**:

```python
# From extension generating lib1, lib2, lib3
# Each sees the same mapping:
@foo → +ext+lib1
@bar → +ext+lib2
@baz → +ext+lib3

# So +ext+* correctly represents all of them
# for NAME RESOLUTION purposes
```

## Why It's Actually Broken

### Two Purposes, One File

The `_repo_mapping` manifest serves **two distinct purposes**:

#### Purpose 1: Repository Name Resolution ✅ Works
**Use case**: Resolving `@foo` to canonical name `+ext+lib1`
**Wildcard impact**: None - the target mapping is explicit

#### Purpose 2: Resource/Classpath Resolution ❌ Broken
**Use case**: ClassLoader finding `META-INF/services/MyService`
**Wildcard impact**: Creates ambiguity - which physical JAR does `+ext+*` refer to?

### The Concrete Problem

```
Repos from extension:
  +ext+lib1 → /cache/abc123/lib1.jar (contains MyService)
  +ext+lib2 → /cache/def456/lib2.jar (contains MyService)
  +ext+lib3 → /cache/ghi789/lib3.jar (contains MyService)

With wildcard "+ext+*":
  Q: Which JAR(s) should ClassLoader load for "+ext+*"?
  A: AMBIGUOUS! Could be lib1.jar, lib2.jar, lib3.jar, or all?

Result:
  ClassLoader loads multiple JARs with same logical path prefix
  → getResources() returns duplicates
  → ServiceLoader discovers MyService 3 times
  → IllegalArgumentException: Component already exists
```

## Could You Argue It's Correct?

### Hypothetical Valid Use Case

If repos were truly **interchangeable** (symlinks to same JAR, or identical content), then:
- `+ext+lib1.jar` === `+ext+lib2.jar` === `+ext+lib3.jar`
- Wildcard would be unambiguous
- Loading any would be equivalent

### Reality

- Different repos = different build outputs
- Different JARs = different classes/resources
- Not interchangeable
- Wildcard is ambiguous

### Verdict

The assumption that **"same mapping = interchangeable"** is:
- ✅ Valid for name resolution (mapping is about names)
- ❌ Invalid for resource resolution (different physical artifacts)

## Precedent: Other Build Systems

### Maven
- Each artifact gets unique classpath entry
- No merging or wildcards
- Duplicate JARs caught by dependency resolution

### Gradle
- Module deduplication at dependency resolution time
- Not at runtime classpath assembly
- Physical JARs always distinct on classpath

### Buck
- Similar runfiles concept to Bazel
- No wildcard merging
- Explicit paths for each dependency

**Conclusion**: Bazel's optimization is unique and aggressive. Other systems don't risk this ambiguity.

## Performance vs Correctness

### Performance Benefit

For N repos from extension:
- **Without compact**: N² entries in manifest
- **With compact**: N entries in manifest

**Reality check**:
- Typical extension: ~10-20 repos
- N=20: 400 entries vs 20 entries
- Is this worth breaking ServiceLoader?

### Correctness Cost

- ❌ Breaks production deployments
- ❌ Hard to debug (non-deterministic)
- ❌ Affects any resource-based loading
- ❌ Requires workarounds in user code

### Trade-off Analysis

**The optimization optimizes the wrong thing**:
- Manifest size is rarely a bottleneck
- Classpath assembly is done once per execution
- Breaking ServiceLoader blocks deployments

## Arguments For "Working As Intended"

**Argument**: "The wildcard correctly represents identical mappings"
**Counter**: Correct for name resolution, not resource resolution

**Argument**: "Users shouldn't rely on resource discovery order"
**Counter**: ServiceLoader is Java standard, discovery must be deterministic

**Argument**: "This is just an optimization, semantics unchanged"
**Counter**: Optimization changed observable behavior (duplicate discovery)

**Argument**: "Users can disable the flag if it breaks their code"
**Counter**: Flag is default-enabled, breaks existing working code

## Arguments For "This Is A Bug"

**Argument**: "Breaks Java standard library (ServiceLoader)"
**Evidence**: Production deployments failing

**Argument**: "Optimization has hidden semantic change"
**Evidence**: Same code, different behavior with/without flag

**Argument**: "Ambiguity in resource resolution"
**Evidence**: ClassLoader can't determine which physical JAR to use

**Argument**: "No precedent in other build systems"
**Evidence**: Maven, Gradle, Buck don't risk this

## Conclusion

**This is a bug that should be fixed.**

**Reasoning**:
1. Breaks Java standard library (ServiceLoader)
2. Creates ambiguity in resource resolution
3. Optimization assumes false equivalence (same mapping ≠ same artifacts)
4. No precedent in other build systems
5. Performance benefit minimal compared to correctness cost

**The fix**: Expand wildcards at runtime before ClassLoader sees them, preserving the compact manifest but fixing the ambiguity.

**Priority**: High - breaks production deployments with workaround (disable flag) but loses performance benefit.

