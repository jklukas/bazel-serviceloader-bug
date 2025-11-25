# Proposed Fixes

## Option 1: Expand Wildcards Before Resource Resolution ⭐ RECOMMENDED

**Change**: Modify runtime code that reads `_repo_mapping` to expand wildcards before constructing Java classpath.

**Implementation**:
```java
// Pseudo-code for runtime fix
Map<String, String> repoMapping = readRepoMappingManifest();
List<String> allConcreteRepos = getAllRepositories();

for (String repoPattern : runfilesRepos) {
  if (repoPattern.contains("*")) {
    // Expand +ext+* to concrete repos
    String prefix = repoPattern.substring(0, repoPattern.lastIndexOf('*'));
    List<String> matches = allConcreteRepos.stream()
        .filter(repo -> repo.startsWith(prefix))
        .collect(toList());
    
    for (String concreteRepo : matches) {
      Path jarPath = resolveRepoToJar(concreteRepo);
      if (!classpath.contains(jarPath)) {
        classpath.add(jarPath);
      }
    }
  } else {
    classpath.add(resolveRepoToJar(repoPattern));
  }
}
```

**Pros**:
- ✅ Preserves compact manifest (performance benefit)
- ✅ Fixes ClassLoader ambiguity (correctness)
- ✅ Minimal code change (just expansion logic)
- ✅ Doesn't complicate manifest generation
- ✅ Fixes all resource-loading scenarios

**Cons**:
- Requires finding and modifying runtime ClassLoader setup code
- Need to maintain expansion logic

**Files to modify**:
- Java runfiles library OR
- `java_binary` rule implementation OR
- Bazel's Java launcher

## Option 2: Deduplicate Physical Classpath Entries

**Change**: When constructing Java classpath, track physical JAR paths and skip duplicates.

**Implementation**:
```java
Set<Path> addedJars = new HashSet<>();

for (String repo : repos) {
  Path physicalJar = resolveRepoToJar(repo);
  if (!addedJars.contains(physicalJar)) {
    classpath.add(physicalJar);
    addedJars.add(physicalJar);
  }
}
```

**Pros**:
- ✅ Prevents actual duplication on classpath
- ✅ Defensive against other duplication bugs
- ✅ Simple to implement

**Cons**:
- ❌ May hide legitimate cases where same JAR should appear twice
- ❌ Doesn't fix conceptual ambiguity
- ❌ Band-aid over root cause

## Option 3: Disable Compact Mode for ServiceLoader JARs

**Change**: Detect `META-INF/services/*` in JARs and don't merge those repos.

**Implementation** in `RepoMappingManifestAction.shouldMerge()`:
```java
private static boolean shouldMerge(
    Entry<RepositoryName, RepositoryMapping> first,
    Entry<RepositoryName, RepositoryMapping> second) {
  
  if (!first.getValue().entries().equals(second.getValue().entries())) {
    return false;
  }
  if (!haveSamePrefix(first.getKey().getName(), second.getKey().getName())) {
    return false;
  }
  
  // NEW: Don't merge repos with ServiceLoader files
  if (hasServiceLoaderFiles(first.getKey()) || 
      hasServiceLoaderFiles(second.getKey())) {
    return false;
  }
  
  return true;
}

private static boolean hasServiceLoaderFiles(RepositoryName repo) {
  // Check if repo's JAR contains META-INF/services/* files
  Path jar = getJarForRepo(repo);
  try (JarFile jarFile = new JarFile(jar.toFile())) {
    return jarFile.stream()
        .anyMatch(entry -> entry.getName().startsWith("META-INF/services/"));
  }
}
```

**Pros**:
- ✅ Surgical fix for specific issue
- ✅ Preserves optimization for other cases
- ✅ Safe and conservative

**Cons**:
- ❌ Adds complexity to manifest generation
- ❌ Requires scanning JARs (performance cost)
- ❌ Doesn't fix other resource types (properties, XML, etc.)
- ❌ May still have edge cases

## Option 4: Separate Manifests for Name vs Resource Resolution

**Change**: Create two manifest files with different purposes.

**Implementation**:
```
# _repo_mapping (compact, for @-references in code)
+ext+*,ext,+ext+lib1

# _repo_classpath (non-compact, for ClassLoader)
+ext+lib1 → /path/to/lib1.jar
+ext+lib2 → /path/to/lib2.jar
```

**Pros**:
- ✅ Clean separation of concerns
- ✅ Each optimized for its purpose
- ✅ No ambiguity

**Cons**:
- ❌ Doubles manifest files
- ❌ More complex system
- ❌ Requires changes to multiple components

## Option 5: Flag-Based Workaround (Not a Real Fix)

**Change**: Document issue and provide flag to disable.

**Implementation**:
```bash
# Add to .bazelrc for affected projects
build --noincompatible_compact_repo_mapping_manifest
```

**Pros**:
- ✅ Immediate workaround
- ✅ No code changes
- ✅ User opt-in when safe

**Cons**:
- ❌ Not a fix, just a workaround
- ❌ Loses performance benefit
- ❌ Users may not know they need it

## Comparison Matrix

| Option | Fixes Root Cause | Preserves Perf | Complexity | Completeness |
|--------|------------------|----------------|------------|--------------|
| 1. Expand Wildcards | ✅ Yes | ✅ Yes | Low | ✅ All cases |
| 2. Dedup Physical | ❌ No | ✅ Yes | Very Low | ⚠️  Partial |
| 3. Disable for Services | ⚠️  Partial | ⚠️  Partial | Medium | ❌ ServiceLoader only |
| 4. Separate Manifests | ✅ Yes | ✅ Yes | High | ✅ All cases |
| 5. Disable Flag | ❌ No | ❌ No | Zero | ✅ All cases |

## Recommendation

**Primary**: Option 1 (Expand Wildcards at Runtime)
- Best balance of correctness, performance, and complexity
- Fixes root cause without complicating manifest generation
- Future-proof for other resource-loading scenarios

**Fallback**: Option 3 (Disable for ServiceLoader)
- If Option 1 is too complex or risky
- Fixes immediate high-impact issue
- Can be enhanced later to cover more cases

**Avoid**: Options 2, 4, 5
- Option 2 doesn't fix root cause
- Option 4 too complex for benefit
- Option 5 not a real fix

