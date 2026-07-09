allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

// -------------------------------------------------------------------
// compileSdk override for library subprojects.
// Older plugin releases hard-code compileSdk = 34; their transitive
// deps require 36 which breaks `CheckAarMetadata`. Force every
// Android library plugin to compile against 36+. The override MUST
// be registered BEFORE the `evaluationDependsOn(":app")` block or
// Gradle refuses to attach the afterEvaluate callback (pitfalls §7).
// -------------------------------------------------------------------
subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)

    afterEvaluate {
        extensions
            .findByType(com.android.build.gradle.LibraryExtension::class.java)
            ?.apply {
                if ((compileSdk ?: 0) < 36) {
                    compileSdk = 36
                }
            }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
