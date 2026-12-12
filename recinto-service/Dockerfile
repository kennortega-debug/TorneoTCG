# syntax=docker/dockerfile:1.7
FROM maven:3.9.9-eclipse-temurin-21 AS build
WORKDIR /workspace
COPY pom.xml .
RUN --mount=type=cache,id=torneotcg-maven-recinto-service,target=/root/.m2/repository,sharing=locked \
    for attempt in 1 2 3 4 5; do \
      if mvn -B -ntp dependency:go-offline; then break; fi; \
      if [ "$attempt" -eq 5 ]; then exit 1; fi; \
      sleep $((attempt * 15)); \
    done
COPY src ./src
RUN --mount=type=cache,id=torneotcg-maven-recinto-service,target=/root/.m2/repository,sharing=locked \
    for attempt in 1 2 3 4 5; do \
      if mvn -B -ntp clean verify; then exit 0; else result=$?; fi; \
      if [ "$attempt" -eq 5 ]; then exit "$result"; fi; \
      sleep $((attempt * 15)); \
    done

FROM eclipse-temurin:21-jre
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 10001 app \
    && useradd --system --uid 10001 --gid app --home-dir /app app
WORKDIR /app
COPY --from=build --chown=10001:10001 /workspace/target/*.jar /app/app.jar
USER 10001:10001
EXPOSE 8081
ENV JAVA_TOOL_OPTIONS="-XX:+UseContainerSupport -XX:MaxRAMPercentage=70.0"
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
