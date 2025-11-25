"""Module extension that generates multiple repos with identical services."""

def _service_lib_impl(ctx):
    """Creates a repo with a Java library containing a ServiceLoader service."""
    ctx.file("REPO.bazel", "")
    
    # Create the service interface
    ctx.file("src/main/java/com/example/MyService.java", """
package com.example;

public interface MyService {
    String getName();
    void doSomething();
}
""")
    
    # Create the service implementation
    # Note: All generated repos have the SAME implementation class name
    # This simulates the real-world scenario where the same component
    # is discovered from multiple repos
    ctx.file("src/main/java/com/example/MyServiceImpl.java", """
package com.example;

public class MyServiceImpl implements MyService {
    @Override
    public String getName() {
        return "MyServiceImpl from %s";
    }
    
    @Override
    public void doSomething() {
        System.out.println("MyServiceImpl is working from %s!");
    }
}
""" % (ctx.attr.repo_name, ctx.attr.repo_name))
    
    # Create the META-INF/services file for ServiceLoader
    ctx.file(
        "src/main/resources/META-INF/services/com.example.MyService",
        "com.example.MyServiceImpl\n"
    )
    
    # Create BUILD file
    ctx.file("BUILD.bazel", """
java_library(
    name = "service",
    srcs = glob(["src/main/java/**/*.java"]),
    resources = glob(["src/main/resources/**/*"]),
    visibility = ["//visibility:public"],
)
""")

_service_lib_repo = repository_rule(
    implementation = _service_lib_impl,
    attrs = {
        "repo_name": attr.string(mandatory = True),
    },
)

def _service_libs_extension_impl(module_ctx):
    """Extension that creates multiple service library repos."""
    # Create two repos with identical structure
    # This mimics the scenario where multiple external dependencies
    # provide the same service implementation
    _service_lib_repo(
        name = "service_lib1",
        repo_name = "service_lib1",
    )
    _service_lib_repo(
        name = "service_lib2",
        repo_name = "service_lib2",
    )

service_libs = module_extension(
    implementation = _service_libs_extension_impl,
)

