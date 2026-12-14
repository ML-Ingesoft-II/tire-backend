# Tire — Backend (v1.0.0)

[![CI](https://github.com/ML-Ingesoft-II/tire-backend/actions/workflows/ci.yml/badge.svg)](https://github.com/ML-Ingesoft-II/tire-backend/actions/workflows/ci.yml)

**Tire** es un sistema que previene accidentes viales causados por **microsueños** en
conductores de transporte de carga y particulares. Detecta episodios de fatiga en
tiempo real, calcula un nivel de alerta y notifica a un despachador cuando una
situación se vuelve crítica.

Este repositorio contiene el **único backend** del sistema, que conecta:

- Una **App Móvil** (React Native) usada por el rol **CONDUCTOR**.
- Un **Panel Web** (`web-dashboard`, Next.js 14) usado por el rol **DESPACHADOR**.

El backend está construido en **Java 17 + Spring Boot 3.2.5** bajo **Arquitectura
Hexagonal (Puertos y Adaptadores)** estricta.

---

## Integrantes del equipo

- Deivid Farid Ardila Herrera
- Ángel David Beltrán García
- Óscar Iván Ulises Gutiérrez Palacios
- Juan Camilo Vergara Tao
- Julián Esteban Cadena Rojas

---

## Diagrama de contenedores

```mermaid
flowchart LR
    app["App del conductor<br/>(React Native + Expo)"]
    panel["Panel del despachador<br/>(Next.js 14, proxy /api/*)"]
    api["tire-backend<br/>(Spring Boot, puerto 8080)"]
    db[("PostgreSQL 17<br/>volumen datos-db")]
    clima["Open-Meteo<br/>(clima)"]

    app -- "HTTP/JSON + JWT" --> api
    panel -- "HTTP/JSON + JWT" --> api
    api -- "JDBC" --> db
    api -- "HTTPS" --> clima
```

`docker compose up --build` levanta `api`, `db` (PostgreSQL 17 con los datos semilla por defecto) y Adminer. El cliente web ([`web-dashboard`](https://github.com/ML-Ingesoft-II/web-dashboard)) corre aparte, como en el Prototipo 2, apuntando a `http://localhost:8080` (o `http://<IP del PC>:8080`), y la app móvil del conductor se conecta como cliente consumidor del mismo contrato OpenAPI.

---

## Arquitectura Hexagonal

El código se organiza en tres capas concéntricas. La **regla de oro** es que el
paquete `domain` es **Java puro**: no importa anotaciones de Spring, JPA ni
Jackson. Las dependencias siempre apuntan hacia adentro (infraestructura →
aplicación → dominio).

### Mapa de paquetes

| Paquete | Capa | Responsabilidad |
|---|---|---|
| `com.unal.tire.domain.model` | Dominio | Entidades y agregado raíz (`Viaje`, `Conductor`, `Usuario`, `EventoFatiga`, `AlertaCritica`). |
| `com.unal.tire.domain.valueobject` | Dominio | Objetos de valor y enums (`Ubicacion`, `CondicionClimatica`, `RolUsuario`, `EstadoViaje`, `NivelAlerta`). |
| `com.unal.tire.domain.state` | Dominio | Patrón **State** del nivel de alerta (`EstadoAlertaState` y estados concretos). |
| `com.unal.tire.domain.exception` | Dominio | Excepciones puras de negocio (`ReglaNegocioException`, `ConflictoEstadoException`, `RecursoNoEncontradoException`, `AccesoDenegadoDominioException`). |
| `com.unal.tire.application.port.in` | Aplicación | Puertos de entrada (casos de uso) y comandos. |
| `com.unal.tire.application.port.out` | Aplicación | Puertos de salida (persistencia, autenticación, clima). |
| `com.unal.tire.application.service` | Aplicación | Implementación de los casos de uso (orquestación). |
| `com.unal.tire.infrastructure.adapter.in.rest` | Infraestructura | Controladores REST y DTOs (adaptadores de entrada). |
| `com.unal.tire.infrastructure.adapter.out.persistence` | Infraestructura | Entidades JPA, repositorios Spring Data y adaptadores de persistencia. |
| `com.unal.tire.infrastructure.adapter.out.external` | Infraestructura | Adaptador **Open-Meteo** para clima en ruta. |
| `com.unal.tire.infrastructure.security` | Infraestructura | Adaptador JWT/BCrypt, filtro, manejadores 401/403. |
| `com.unal.tire.infrastructure.config` | Infraestructura | `SecurityConfig` y `OpenApiConfig`. |

### Principios SOLID aplicados

- **S (Responsabilidad única):** cada caso de uso (`AutenticacionService`,
  `GestionConductoresService`, `GestionViajesService`, `GestionAlertasService`)
  cubre un objetivo acotado.
- **O (Abierto/Cerrado):** el nivel de alerta se extiende añadiendo nuevos estados
  (patrón State) sin modificar el agregado `Viaje`.
- **L (Sustitución de Liskov):** cualquier `EstadoAlertaState` es intercambiable
  donde se espera la interfaz.
- **I (Segregación de interfaces):** puertos pequeños y específicos
  (`UsuarioRepositoryPort`, `ConductorRepositoryPort`, `ConsultorClimaPort`, …).
- **D (Inversión de dependencias):** la capa de aplicación depende de **puertos**
  (interfaces), nunca de implementaciones concretas de infraestructura.

### Patrones de diseño (GoF)

- **State** (`com.unal.tire.domain.state`): modela las transiciones del nivel de
  alerta `NORMAL → PRECAUCION → CRITICO`. El agregado `Viaje` rehidrata el estado
  con `FabricaEstadoAlerta.desdeNivel(...)` y delega la transición al estado actual.
- **Adapter** (`com.unal.tire.infrastructure.security.JwtBcrypAuthAdapter`): adapta
  `BCryptPasswordEncoder` y la librería JJWT al puerto de dominio
  `ProveedorAutenticacionPort`. El mismo patrón se aplica en `OpenMeteoClimaAdapter`,
  que adapta la API externa de Open-Meteo al puerto `ConsultorClimaPort`.

---

## Stack tecnológico

- Java 17, Spring Boot 3.2.5 (Web, Validation, Security, Data JPA)
- PostgreSQL 17 (producción/desarrollo) · H2 en modo PostgreSQL (tests y ejecución aislada)
- JWT con JJWT 0.12.5 · BCrypt
- springdoc-openapi (Swagger UI) 2.5.0
- Errores bajo estándar **RFC 9457** (`application/problem+json`)

---

## Puesta en marcha en local

### Opción recomendada: todo con Docker Compose (sin instalar Java ni PostgreSQL)

**Requisitos:** Docker y Docker Compose.

1. Clona el repositorio y entra a la carpeta del proyecto:

```bash
git clone https://github.com/ML-Ingesoft-II/tire-backend.git
cd tire-backend
```

2. Crea el archivo `.env` a partir de la plantilla:

```bash
cp .env.example .env
```

| Variable | Descripción | Valor por defecto |
|---|---|---|
| `DB_NAME` | Nombre de la base de datos PostgreSQL | `tire_db` |
| `DB_USER` | Usuario de la base de datos | `usuario_ejemplo` |
| `DB_PASSWORD` | Contraseña de la base de datos | `clave_ficticia_cambiar` |
| `JWT_SECRET` | Secreto HMAC-SHA (mín. 32 caracteres) para firmar los JWT | *(valor ficticio en `.env.example`)* |
| `JWT_EXPIRATION_MS` | Vigencia del token en milisegundos | `3600000` (1 h) |
| `CORS_ALLOWED_ORIGINS` | Orígenes permitidos (CSV) | `http://localhost:5173,http://localhost:3000` |
| `SPRING_PROFILES_ACTIVE` | Perfiles de Spring (`postgres,seed` siembra datos de ejemplo al iniciar; `postgres` conserva los datos) | `postgres,seed` |

> **Seguridad:** `.env` está en `.gitignore`. Nunca subas secretos reales al repositorio.
> En producción genera un `JWT_SECRET` propio y robusto (mínimo 32 bytes).

3. Levanta PostgreSQL, la API y Adminer con un solo comando:

```bash
docker compose up -d --build
```

- **Backend API:** `http://localhost:8080`
- **Endpoint de salud:** `http://localhost:8080/api/v1/salud`
- **Swagger UI:** `http://localhost:8080/swagger-ui.html`
- **Adminer (gestor web de BD):** `http://localhost:8081` (sistema `PostgreSQL`, servidor `db`, base `tire_db`, usuario y contraseña de `.env`)

Para ver los registros de la API o detener los servicios:

```bash
docker compose logs -f api
docker compose down          # detiene contenedores conservando los datos en el volumen
```

> **Datos de ejemplo al iniciar:** por defecto `compose.yaml` y `.env.example` usan `SPRING_PROFILES_ACTIVE=postgres,seed`, por lo que `SeedDataRunner` carga automáticamente la flota **Transportes Andinos**, la despachadora **Laura Gómez** (`laura.gomez@tandinos.co` / `Password123`) y 24 conductores (como `apineda@tandinos.co` / `Pineda2337`). El perfil `seed` usa `ddl-auto=create-drop`, así que recrea el esquema en cada arranque; para conservar datos entre reinicios cambia `SPRING_PROFILES_ACTIVE=postgres` en `.env`.

4. *(Opcional)* Levantar el cliente web ([`web-dashboard`](https://github.com/ML-Ingesoft-II/web-dashboard)) apuntando al backend de Compose:

```bash
git clone https://github.com/ML-Ingesoft-II/web-dashboard.git
cd web-dashboard
cp .env.example .env.local
npm ci
npm run dev
```

El panel queda disponible en `http://localhost:3000` (inicia sesión como despachador con `laura.gomez@tandinos.co` / `Password123`, o verifica el rechazo `403` intentando entrar con un conductor como `apineda@tandinos.co` / `Pineda2337`).

---

### Opción alternativa: desarrollo local con Maven

#### Requisitos

- JDK 17
- Docker y Docker Compose (para PostgreSQL)
- (Opcional) Maven; el repositorio incluye el wrapper `./mvnw`.

#### 1. Levantar solo PostgreSQL con Docker Compose

```bash
cp .env.example .env
docker compose up -d db
```

#### 2. Ejecutar el backend

```bash
DATABASE_USERNAME=usuario_ejemplo DATABASE_PASSWORD=clave_ficticia_cambiar ./mvnw spring-boot:run
```

El servicio queda disponible en `http://localhost:8080`.

> El esquema se crea/actualiza automáticamente (`spring.jpa.hibernate.ddl-auto=update`).

#### 3. Cargar datos de ejemplo (seeder)

Para poblar la base con datos de demostración —la flota **Transportes Andinos**,
la despachadora **Laura Gómez**, 24 conductores con sus viajes en curso, eventos
de fatiga e incidentes del turno— arranca el backend con el perfil `seed`:

```bash
SPRING_PROFILES_ACTIVE=seed ./mvnw spring-boot:run
```

Qué hace este perfil:

- Ejecuta `SeedDataRunner` (un `CommandLineRunner` anotado con `@Profile("seed")`),
  que reproduce el escenario del panel del despachador del Prototipo 1.
- Es **idempotente**: si la flota de ejemplo ya existe, no vuelve a sembrar.
- **Recrea el esquema desde cero** (`ddl-auto=create-drop`, definido en
  `application-seed.yml`), por lo que **borra los datos existentes** en cada
  arranque con este perfil. Úsalo solo en desarrollo.

Credenciales del despachador sembrado (para el panel web):

| Campo | Valor |
|---|---|
| Correo | `laura.gomez@tandinos.co` |
| Contraseña | `Password123` |

Los conductores se crean con su contraseña inicial (primer apellido + últimos 4
dígitos del documento) y `debeCambiarPassword=true`.

Para arrancar **sin** sembrar (datos reales, esquema conservado), ejecuta el
backend sin el perfil: `./mvnw spring-boot:run`.

> También puedes activar el perfil con una variable de JVM:
> `./mvnw spring-boot:run -Dspring-boot.run.profiles=seed`.

### Alternativa: imagen Docker independiente (H2 en memoria)

El `Dockerfile` es multi-stage (build con Maven + JDK 17, runtime con JRE 17
Alpine y usuario sin privilegios `tire`). Por defecto usa el perfil `h2` cuando
se ejecuta de forma aislada:

```bash
docker build -t tire-backend:1.0.0 .
docker run -d -p 8080:8080 --name api -e JWT_SECRET=clave_secreta_de_prueba_minimo_32_caracteres tire-backend:1.0.0
curl -i http://localhost:8080/api/v1/salud
```

### Ejecutar en modo depuración (breakpoints)

Para seguir una petición de punta a punta con el depurador (por ejemplo, validar
el flujo de login o una creación mientras el cliente hace la llamada), arranca el
backend con el agente de depuración de la JVM (JDWP) escuchando en el puerto `5005`:

```bash
# Linux o macOS
./mvnw spring-boot:run -Dspring-boot.run.jvmArguments="-agentlib:jdwp=transport=dt_socket,server=y,suspend=n,address=*:5005"

# Windows
.\mvnw.cmd spring-boot:run "-Dspring-boot.run.jvmArguments=-agentlib:jdwp=transport=dt_socket,server=y,suspend=n,address=*:5005"
```

Puedes combinarlo con el perfil `seed` añadiendo `-Dspring-boot.run.profiles=seed`.

Luego conéctate con tu IDE a `localhost:5005` mediante **Remote JVM Debug**:

- **IntelliJ IDEA:** *Run → Edit Configurations → + → Remote JVM Debug*, host
  `localhost`, puerto `5005`, y pulsa *Debug*.
- **VS Code** (extensión *Extension Pack for Java*): usa una configuración de
  tipo `java` con `"request": "attach"`, `"hostName": "localhost"` y
  `"port": 5005` en `.vscode/launch.json`.

Con el proceso adjunto, pon breakpoints en el filtro JWT
(`JwtAuthenticationFilter`), los controladores REST
(`infrastructure.adapter.in.rest`) y los casos de uso
(`application.service`) para observar las variables y la pila de llamadas en cada
capa. Un breakpoint **condicional** útil es detenerse solo cuando la respuesta es
`401`/`403`; un **logpoint** (breakpoint que registra un mensaje sin detener) sirve
para trazar el valor de un DTO sin interrumpir el flujo.

> Para **depurar una prueba de integración**, ejecuta la clase
> `TireBackendIntegrationTest` en modo *Debug* desde el IDE (no requiere JDWP
> remoto: el IDE lanza la JVM de la prueba ya en modo depuración) y coloca el
> breakpoint en el código de producción que la prueba ejercita.

---

## Capturas del flujo principal

Evidencia del cliente web (`web-dashboard`) conectado al backend con los datos semilla:

| Inicio de sesión (`DESPACHADOR`) | Acceso denegado `403` (`CONDUCTOR`) |
|---|---|
| ![Login despachador](docs/capturas/p01-login.png) | ![Acceso denegado 403](docs/capturas/p06-403.png) |

| Estado de la flota y alerta crítica (HU-23 / HU-20) | Listado de conductores (HU-05 / HU-06) |
|---|---|
| ![Estado de la flota](docs/capturas/p02-flota.png) | ![Listado de conductores](docs/capturas/p03-conductores.png) |

| Registro de conductor (HU-05) | Conductor registrado en la flota |
|---|---|
| ![Registro de conductor](docs/capturas/p04-registro.png) | ![Conductor creado](docs/capturas/p05-exito.png) |

---

## Documentación de la API

- **Especificación OpenAPI 3.0.3:** [`openapi.yaml`](./openapi.yaml)
  (también servida en `http://localhost:8080/openapi.yaml`).
- **Swagger UI:** <http://localhost:8080/swagger-ui.html>

En Swagger UI usa el botón **Authorize** e introduce el token (`bearerAuth`, formato
JWT) obtenido de `POST /auth/sesion` para probar los endpoints protegidos.

### Resumen de rutas

| Método | Ruta | Rol | Descripción |
|---|---|---|---|
| GET | `/api/v1/salud` | Público | Verificar disponibilidad del servicio (`200 OK`) |
| POST | `/auth/registro` | Público | Registrar usuario (conductor particular) |
| POST | `/auth/sesion` | Público | Iniciar sesión (devuelve `accessToken` y `refreshToken`) |
| POST | `/auth/renovar` | Público | Renovar tokens con `refreshToken` |
| PUT | `/auth/contrasena` | Autenticado | Cambiar contraseña |
| POST | `/auth/recuperacion` | Público | Solicitar recuperación de contraseña (HU-04) |
| POST | `/auth/recuperacion/confirmar` | Público | Confirmar nueva contraseña con token |
| POST | `/conductores` | DESPACHADOR | Registrar conductor de la flota |
| GET | `/conductores` | DESPACHADOR | Listar conductores (paginado, con búsqueda `q`) |
| GET | `/conductores/{id}` | DESPACHADOR | Consultar detalle de conductor |
| PATCH | `/conductores/{id}` | DESPACHADOR | Actualizar datos del conductor |
| DELETE | `/conductores/{id}` | DESPACHADOR | Desactivar conductor (soft-delete) |
| POST | `/viajes` | CONDUCTOR | Iniciar viaje |
| GET | `/viajes` | CONDUCTOR o DESPACHADOR | Listar viajes (paginado) |
| GET | `/viajes/activo` | CONDUCTOR | Consultar viaje en curso del conductor |
| GET | `/viajes/{id}` | CONDUCTOR o DESPACHADOR | Consultar detalle de viaje |
| PATCH | `/viajes/{id}/finalizar` | CONDUCTOR | Finalizar viaje |
| POST | `/viajes/{id}/telemetria` | CONDUCTOR | Registrar telemetría (+ clima en ruta) |
| POST | `/viajes/{id}/eventos` | CONDUCTOR | Registrar evento de fatiga |
| PATCH | `/viajes/{id}/confirmar-alerta` | CONDUCTOR | Confirmar alarma en cabina |
| GET | `/flota/estado` | DESPACHADOR | Estado en tiempo real de la flota |
| GET | `/alertas` | DESPACHADOR | Alertas críticas abiertas |
| GET | `/alertas/{id}` | DESPACHADOR | Detalle de alerta e historial del viaje |
| PATCH | `/alertas/{id}/atender` | DESPACHADOR | Atender alerta crítica con notas |
| GET | `/eventos` | DESPACHADOR | Historial de eventos y alertas (paginado) |

---

## Pruebas y Cobertura

### Pruebas automatizadas (JUnit 5 + Mockito + MockMvc)

Los tests usan **H2 en modo PostgreSQL** (`application-test.yml`), por lo que
corren en cualquier máquina **sin necesidad de Docker ni PostgreSQL encendidos**:

```bash
# En Linux o macOS
./mvnw clean test

# En Windows
.\mvnw.cmd clean test
```

La suite cuenta con **106 pruebas automatizadas** organizadas en tres capas:
1. **47 Pruebas unitarias de dominio puro** (`src/test/java/com/unal/tire/domain/`): verifican agregados (`Viaje`, `PerfilConductor`, `Flota`, `Usuario`), entidades (`EventoFatiga`, `AlertaCritica`), Value Objects (`Ubicacion`), y la máquina de estados GoF State del nivel de alerta (`NORMAL → PRECAUCION → CRITICO`).
2. **43 Pruebas unitarias de aplicación con dobles Mockito** (`src/test/java/com/unal/tire/application/service/`): verifican la orquestación, reglas de negocio e interacción con los puertos en `GestionConductoresServiceTest`, `AutenticacionServiceTest`, `GestionViajesServiceTest` y `GestionAlertasServiceTest`.
3. **16 Pruebas de integración de la API** (`src/test/java/com/unal/tire/TireBackendIntegrationTest.java`): prueban los endpoints REST mediante `MockMvc` con seguridad JWT, validaciones RFC 9457 (códigos 200, 201, 204, 400, 401, 403, 404, 409), paginación, endpoint de salud y flujos completos.

### Historias del flujo principal y sus pruebas

| Historia | Prueba |
|---|---|
| HU-02 Iniciar sesión (dos roles y caso `403`) | `AutenticacionServiceTest.iniciarSesion_credencialesValidasConFlota_emiteParDeTokensYRetornaRespuesta` · `TireBackendIntegrationTest.loginDespachadorDevuelveDatosDeFlota` · `TireBackendIntegrationTest.conductorCreandoConductorDevuelve403` |
| HU-05 y HU-06 Gestión de conductores de la flota (registrar, listar, editar y desactivar) | `GestionConductoresServiceTest.crear_conductorValido_persisteUsuarioYPerfilYRetornaVista` · `TireBackendIntegrationTest.crearConductorValidoDevuelve201` · `TireBackendIntegrationTest.actualizarYDesactivarConductorConTokenDespachador` |
| HU-09 Iniciar viaje | `GestionViajesServiceTest.iniciarViaje_datosValidosConClima_persisteViajeYRetornaAgregado` |
| HU-15 Escalamiento de microsueño sin respuesta a alerta crítica | `TireBackendIntegrationTest.cicloViajeMicrosuenoSinRespuestaEscalaACritico` |
| HU-16 Confirmar alerta en cabina | `GestionViajesServiceTest.confirmarAlerta_viajeExistente_bajaNivelAlertaYPersiste` |
| HU-23 Estado en tiempo real de la flota | `GestionAlertasServiceTest.obtenerEstadoFlota_conductoresEnViajeYSinViaje_calculaConteosYOrdenaPorGravedad` · `TireBackendIntegrationTest.estadoFlotaDevuelveConteosParaDespachador` |
| HU-20 y HU-24 Alerta crítica en el panel, atención e historial | `GestionAlertasServiceTest.atenderAlerta_alertaAbierta_marcaAtendidaConDespachadorYPersiste` · `TireBackendIntegrationTest.flujoAlertasCriticasGeneracionConsultaYAtencion` · `TireBackendIntegrationTest.historialEventosConFiltrosYPaginacionDevuelve200` |

### Integración continua

El workflow [`ci.yml`](.github/workflows/ci.yml) corre en cada pull request y en cada push a `main`:
instala las dependencias, ejecuta `./mvnw verify` (pruebas y reporte JaCoCo), sube la cobertura como
artefacto (`cobertura-jacoco`) y construye la imagen de Docker sin publicarla. `main` está protegida:
solo se integra por pull request y con el check en verde.

Al crear una etiqueta `v*`, el workflow [`imagen.yml`](.github/workflows/imagen.yml) publica la imagen
en GitHub Container Registry y crea la release.

### Reporte de Cobertura JaCoCo

El plugin `jacoco-maven-plugin` está integrado en el ciclo de construcción y genera automáticamente el reporte HTML al ejecutar:

```bash
./mvnw test
```

Para consultar el reporte interactivo:
- **Ruta del reporte HTML:** `target/site/jacoco/index.html`
- Para abrirlo en el navegador:
  - Linux: `xdg-open target/site/jacoco/index.html`
  - macOS: `open target/site/jacoco/index.html`
  - Windows: `start target/site/jacoco/index.html`

**Métricas alcanzadas en el Prototipo 2:**
- Cobertura de líneas combinada Dominio + Aplicación: **87.75 %** (meta requerida: $\ge 70\ \%$).
  - Capa Dominio: **80.05 %** de líneas (353 de 441 líneas).
  - Capa Aplicación: **95.05 %** de líneas (442 de 465 líneas).

### Pruebas manuales (Postman Collection Runner)

En la carpeta `postman/` encontrarás:

- `Tire-Prototipo1.postman_collection.json` — 17 peticiones secuenciales con
  scripts `pm.test(...)`.
- `Tire-Local.postman_environment.json` — entorno con `baseUrl` y las variables de
  token/IDs que la colección rellena automáticamente.

Pasos:

1. Levanta todo el entorno con Docker Compose (`docker compose up -d --build`) o levanta PostgreSQL (`docker compose up -d db`) junto con el backend (`./mvnw spring-boot:run`).
2. Importa la colección y el entorno en Postman.
3. Selecciona el entorno **Tire - Local**.
4. Abre el **Collection Runner**, elige la colección en orden y ejecuta.

La colección encadena los tokens y los IDs entre peticiones, validando los códigos
`201/200/400/401/403/409` y reglas de negocio como HU-09 y la escalada a `CRITICO`.

---

## HTTPS / TLS en producción

El backend **no termina TLS por sí mismo**; se despliega detrás de un **reverse
proxy** gestionado que ofrece HTTPS automático:

- **Render** y **Railway** exponen el servicio tras su balanceador con certificado
  TLS administrado. El tráfico externo viaja cifrado (`https://…`) hasta el proxy, y
  este reenvía la petición al contenedor por HTTP interno.
- Configura las variables de entorno (`DATABASE_URL`, `JWT_SECRET`,
  `CORS_ALLOWED_ORIGINS`, etc.) en el panel del proveedor; **no** las incluyas en la
  imagen.
- En `CORS_ALLOWED_ORIGINS` registra el dominio HTTPS real del Panel Web y de la App.
- Como la aplicación corre detrás de proxy, respeta las cabeceras `X-Forwarded-*`
  (puedes habilitar `server.forward-headers-strategy=framework` si necesitas que
  Spring reconstruya la URL original para enlaces absolutos).

Con este esquema, los clientes solo hablan HTTPS y el certificado lo renueva el
proveedor, sin gestionar llaves TLS dentro del backend.

---

## Licencia

Proyecto académico — Universidad Nacional de Colombia. Uso educativo (MIT).
