# syntax=docker/dockerfile:1.7
FROM maven:3.9.9-eclipse-temurin-21 AS build
WORKDIR /workspace
COPY pom.xml .
RUN mkdir -p /root/.m2 && printf '%s\n' \
    '<settings xmlns="http://maven.apache.org/SETTINGS/1.2.0" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="http://maven.apache.org/SETTINGS/1.2.0 https://maven.apache.org/xsd/settings-1.2.0.xsd">' \
    '  <mirrors><mirror><id>google-maven-central</id><mirrorOf>central</mirrorOf><url>https://maven-central.storage-download.googleapis.com/maven2/</url></mirror></mirrors>' \
    '</settings>' > /root/.m2/settings.xml
RUN for attempt in 1 2 3 4 5 6; do \
      if mvn -B -ntp -s /root/.m2/settings.xml -Dmaven.wagon.http.retryHandler.count=3 dependency:go-offline; then exit 0; fi; \
      if [ "$attempt" -eq 6 ]; then echo "Maven dependency resolution failed after 6 attempts." >&2; exit 1; fi; \
      delay=$((attempt * 20)); echo "Maven dependency resolution failed; retrying in ${delay}s (attempt ${attempt}/6)."; sleep "$delay"; \
    done
COPY src ./src
RUN for attempt in 1 2 3 4 5 6; do \
      if mvn -B -ntp -s /root/.m2/settings.xml -Dmaven.wagon.http.retryHandler.count=3 clean verify; then exit 0; else result=$?; fi; \
      if [ "$attempt" -eq 6 ]; then echo "Maven clean verify failed after 6 attempts." >&2; exit "$result"; fi; \
      delay=$((attempt * 20)); echo "Maven build failed; retrying in ${delay}s (attempt ${attempt}/6)."; sleep "$delay"; \
    done

# Refresh the runtime base packages so security fixes (including glibc) are
# applied at image-build time instead of relying on the base tag's age.
FROM eclipse-temurin:21-jre
RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && apt-get install -y --no-install-recommends curl ca-certificates \
    && dpkg-query -W -f='${Package} ${Version}\n' libc-bin libc6 libc-gconv-modules-extra locales \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 10001 app \
    && useradd --system --uid 10001 --gid app --home-dir /app app
WORKDIR /app
COPY --from=build --chown=10001:10001 /workspace/target/*.jar /app/app.jar
USER 10001:10001
EXPOSE 8080
ENV JAVA_TOOL_OPTIONS="-XX:+UseContainerSupport -XX:MaxRAMPercentage=70.0"
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
