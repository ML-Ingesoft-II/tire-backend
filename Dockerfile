# ---- Etapa 1: construir con el JDK completo y Maven ----
FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /app

# Cachear dependencias primero
COPY pom.xml .
RUN mvn -B dependency:go-offline

# Compilar y empaquetar la aplicacion (las pruebas ya corren en CI)
COPY src ./src
RUN mvn -B clean package -DskipTests

# ---- Etapa 2: ejecutar solo con el JRE ----
FROM eclipse-temurin:17-jre-alpine AS runtime
WORKDIR /app

# Crear usuario sin privilegios (no ejecutar como root)
RUN addgroup -S tire && adduser -S -u 1001 tire -G tire

COPY --from=build /app/target/*.jar app.jar
RUN chown tire:tire app.jar

USER tire
EXPOSE 8080

# Perfil por defecto para ejecucion aislada; compose.yaml lo sobreescribe a "postgres"
ENV SPRING_PROFILES_ACTIVE=h2

ENTRYPOINT ["java", "-jar", "app.jar"]
