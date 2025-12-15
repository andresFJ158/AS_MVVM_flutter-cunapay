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

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

// Parchear el plugin light_sensor antes de que se evalúen los proyectos
gradle.beforeProject {
    val userHome = System.getProperty("user.home")
    val lightSensorPath = "$userHome\\AppData\\Local\\Pub\\Cache\\hosted\\pub.dev\\light_sensor-3.0.1\\android\\build.gradle"
    val file = java.io.File(lightSensorPath)
    if (file.exists()) {
        var content = file.readText()
        if (content.contains("compileSdkVersion 30")) {
            content = content.replace("compileSdkVersion 30", "compileSdkVersion 36")
            file.writeText(content)
            println("Parcheado light_sensor: compileSdkVersion actualizado a 36")
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
