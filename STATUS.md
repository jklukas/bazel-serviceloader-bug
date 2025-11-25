# Current Status

## What's Working

✅ **Repository**: https://github.com/jklukas/bazel-serviceloader-bug

✅ **Build**: The reproduction builds successfully with Bazel 8.4.2

✅ **Compact Repo Mapping**: The `_repo_mapping` manifest correctly shows wildcard entries when using `--incompatible_compact_repo_mapping_manifest`:
```
+service_libs+*,service_lib1,+service_libs+service_lib1
+service_libs+*,service_lib2,+service_libs+service_lib2
```

✅ **Test Case**: A working Java test case using ServiceLoader with module extension-generated repos

## Current Behavior

When running with `--incompatible_compact_repo_mapping_manifest`:
- ServiceLoader discovers **1 service** (not duplicates)
- Both JARs are on the classpath (`libservice.jar` from service_lib1 and service_lib2)
- Both JARs contain identical `META-INF/services/com.example.MyService` files
- The JVM ClassLoader appears to deduplicate at the resource level

## Why This Might Not Reproduce the Bug Yet

The original Netflix issue showed duplicate component registration, but our simple case doesn't reproduce it. Possible reasons:

1. **Class Deduplication**: When both JARs have the SAME fully qualified class name (`com.example.MyServiceImpl`), the JVM might deduplicate before ServiceLoader sees them

2. **Spark-Specific Behavior**: The Netflix issue occurs in Spark jobs, which use a different ClassLoader hierarchy and classpath assembly mechanism

3. **Needs Different Setup**: The bug might require:
   - Different classes with the same service provider (different impl, same interface)
   - Multiple JAR versions on classpath
   - Specific ClassLoader configuration
   - Resource loading through `ClassLoader.getResources()` returning duplicates

4. **Already Fixed**: Bazel 8.4.2 might have addressed edge cases (though unlikely since the flag is new)

## Next Steps for Investigation

To better reproduce the original issue, consider:

1. **Make implementations distinguishable**: Have each repo generate a class with a different name but implementing the same interface

2. **Test resource enumeration**: Add code to check if `ClassLoader.getResources("META-INF/services/com.example.MyService")` returns 2 entries instead of 1

3. **Spark Integration**: Try reproducing in a Spark context with its specific ClassLoader

4. **Bazel Issue Report**: Submit this reproduction to Bazel team for their insights, even if it doesn't fully reproduce the bug yet

## Files for Submission

Ready to share with Bazel team:
- `README.md` - Complete reproduction instructions
- `ANALYSIS.md` - Detailed technical analysis
- `PROPOSED_FIXES.md` - Potential solutions
- `SUBMIT.md` - How to file the issue
- All source files for running the reproduction

## Original Issue Context

The Netflix deployment failure was:
```
java.lang.IllegalArgumentException: Component with id '__gdc2a3c49-7edc-41b3-8afb-916b501d29a4' already exists
```

This happened after updating to Bazel 8.4.2 and enabling `--incompatible_compact_repo_mapping_manifest`. The same component (`ViewingHistoryToRichActionEventsTransform`) was being registered twice with deterministic IDs, suggesting `PvrData.ComponentLoaderServiceImpl` was instantiated twice by ServiceLoader.

The defensive fix (adding explicit component IDs) was implemented in the Netflix codebase to work around the issue.

