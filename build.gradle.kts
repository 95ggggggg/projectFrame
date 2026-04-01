plugins {
    id("java")
}

group = "org.jyhan"
version = "1.0-SNAPSHOT"

repositories {
    mavenCentral()
}

dependencies {
    testImplementation(platform("org.junit:junit-bom:6.0.0"))
    testImplementation("org.junit.jupiter:junit-jupiter")
    testRuntimeOnly("org.junit.platform:junit-platform-launcher")
}

java {
    sourceCompatibility = JavaVersion.VERSION_21
    targetCompatibility = JavaVersion.VERSION_21
}

tasks.jar {
    manifest {
        attributes["Main-Class"] = "org.jyhan.projectframe.ProjectFrameApplication"
    }
    archiveFileName = "projectFrame.jar"
}

tasks.test {
    useJUnitPlatform()
}
