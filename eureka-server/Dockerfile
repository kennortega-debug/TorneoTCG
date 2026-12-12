FROM maven:3.10.0-eclipse-temurin-27 AS build
WORKDIR /workspace
COPY pom.xml .
COPY src ./src
RUN mvn -B -ntp clean package -DskipTests

FROM eclipse-temurin:21-jre
# Actualiza la capa del sistema operativo de la imagen FINAL (la que analiza Trivy).
# No se relaja la política: el build falla si glibc sigue por debajo de la versión corregida.
RUN apt-get update \
    && apt-get upgrade -y --with-new-pkgs --no-install-recommends \
    && apt-get install -y --no-install-recommends curl ca-certificates \
    && glibc_version="$(dpkg-query -W -f='\${Version}' libc6)" \
    && echo "glibc instalada: ${glibc_version}" \
    && dpkg --compare-versions "${glibc_version}" ge "2.43-2ubuntu2.8" \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 10001 app \
    && useradd --system --uid 10001 --gid app --home-dir /app app
WORKDIR /app
COPY --from=build --chown=10001:10001 /workspace/target/*.jar /app/app.jar
USER 10001:10001
EXPOSE 8761
ENV JAVA_TOOL_OPTIONS="-XX:+UseContainerSupport -XX:MaxRAMPercentage=70.0"
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
