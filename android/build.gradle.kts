allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Keep the normal Flutter output path, but allow isolated local builds when
// an existing build directory is locked by another Windows user/process.
val buildRoot = providers.gradleProperty("elementaryBuildDir").orElse("../../build").get()
val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir(buildRoot)
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
