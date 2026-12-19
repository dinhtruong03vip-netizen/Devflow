FROM eclipse-temurin:27-jdk AS build
WORKDIR /build
COPY pom.xml mvnw ./
COPY .mvn/ .mvn/
COPY src/main/ src/main/
RUN sed -i 's/\r$//' mvnw .mvn/wrapper/maven-wrapper.properties \
    && sh mvnw -B -ntp -Dmaven.test.skip=true package

FROM eclipse-temurin:27-jdk
WORKDIR /app
COPY --from=build /build/target/*.jar /app/devflow.jar
USER 10001:10001
ENV SPRING_PROFILES_ACTIVE=render
EXPOSE 10000
ENTRYPOINT ["java", "-XX:MaxRAMPercentage=45", "-XX:+UseSerialGC", "-jar", "/app/devflow.jar"]
