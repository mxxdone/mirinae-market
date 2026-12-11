FROM eclipse-temurin:21-jdk AS build
WORKDIR /src
COPY gradle gradle
COPY gradlew settings.gradle build.gradle gradle.properties ./
COPY src src
RUN sed -i 's/\r$//' gradlew && sh gradlew --no-daemon bootJar && cp build/libs/*SNAPSHOT.jar /app.jar
FROM eclipse-temurin:21-jre
RUN mkdir -p /uploads && chown 10001:10001 /uploads
COPY --from=build /app.jar /app.jar
USER 10001:10001
ENTRYPOINT ["java","-jar","/app.jar"]