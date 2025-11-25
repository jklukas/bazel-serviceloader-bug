package com.example;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.ServiceLoader;
import java.util.Set;

/**
 * Demonstrates ServiceLoader discovering the same service multiple times
 * when --incompatible_compact_repo_mapping_manifest is enabled.
 * 
 * The issue: When Bazel uses wildcard repo mappings (+ext+*), the ClassLoader
 * may incorrectly resolve resources, causing ServiceLoader to find duplicates.
 */
public class ServiceConsumer {
    
    public static void main(String[] args) {
        System.out.println("=== ServiceLoader Duplicate Discovery Test ===");
        System.out.println("Testing with module extension-generated repos");
        System.out.println();
        
        // Check if we can read the repo mapping manifest
        try {
            var manifestUrl = ServiceConsumer.class.getClassLoader()
                .getResource("_repo_mapping");
            if (manifestUrl != null) {
                System.out.println("Repo mapping manifest found at: " + manifestUrl);
                // Read and print the manifest (helpful for debugging)
                try (var stream = manifestUrl.openStream();
                     var scanner = new java.util.Scanner(stream)) {
                    System.out.println("\nRepo mapping contents:");
                    while (scanner.hasNextLine()) {
                        String line = scanner.nextLine();
                        System.out.println("  " + line);
                        // Check for wildcard entries
                        if (line.contains("*")) {
                            System.out.println("    ^ WILDCARD ENTRY (compact mode)");
                        }
                    }
                }
                System.out.println();
            }
        } catch (Exception e) {
            System.out.println("Could not read repo mapping manifest: " + e.getMessage());
            System.out.println();
        }
        
        // Load services using ServiceLoader
        ServiceLoader<MyService> loader = ServiceLoader.load(
            MyService.class,
            ServiceConsumer.class.getClassLoader()
        );
        
        List<MyService> discoveredServices = new ArrayList<>();
        Set<String> serviceClassNames = new HashSet<>();
        Set<Integer> serviceIdentities = new HashSet<>();
        
        System.out.println("Discovering MyService implementations...");
        for (MyService service : loader) {
            discoveredServices.add(service);
            String className = service.getClass().getName();
            int identity = System.identityHashCode(service);
            
            serviceClassNames.add(className);
            serviceIdentities.add(identity);
            
            System.out.println("  - Found: " + className);
            System.out.println("    Identity: " + identity);
            System.out.println("    Name: " + service.getName());
            System.out.println();
        }
        
        System.out.println("=== Results ===");
        System.out.println("Total service instances: " + discoveredServices.size());
        System.out.println("Unique class names: " + serviceClassNames.size());
        System.out.println("Unique identities: " + serviceIdentities.size());
        System.out.println();
        
        // We expect 2 services (one from each repo), but NOT duplicates of the same class
        boolean hasDuplicateClasses = discoveredServices.size() > serviceClassNames.size();
        boolean hasDuplicateInstances = discoveredServices.size() > serviceIdentities.size();
        
        if (hasDuplicateClasses) {
            System.err.println("❌ FAILURE: Duplicate service classes discovered!");
            System.err.println("Expected: " + serviceClassNames.size() + 
                             " unique class(es), Got: " + discoveredServices.size() + 
                             " total instance(s)");
            System.err.println();
            System.err.println("This indicates that ServiceLoader found the same service");
            System.err.println("implementation multiple times, likely due to the compact");
            System.err.println("repo mapping manifest using wildcard patterns.");
            System.exit(1);
        }
        
        if (hasDuplicateInstances) {
            System.err.println("⚠️  WARNING: Same class discovered multiple times");
            System.err.println("(different instances of the same class)");
        }
        
        // In this test, we expect exactly 1 unique service implementation
        // (MyServiceImpl) discovered once, even though it's in 2 different repos
        if (serviceClassNames.size() != 1) {
            System.err.println("⚠️  WARNING: Expected 1 unique service class, got " + 
                             serviceClassNames.size());
        }
        
        System.out.println("✅ SUCCESS: No duplicate class discoveries");
        System.out.println("(ServiceLoader found " + discoveredServices.size() + 
                         " service(s) as expected)");
        System.exit(0);
    }
}

