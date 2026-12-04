# Objectilang — Proyecto 4

Proyecto Objectilang desarrollado por Natalia Salazar Tena y Juan Diego Montañez.

## Aplicación Kotlin

La interfaz gráfica se encuentra en `rascal-project/kotlin-app`.

### Requisitos

- Java 21. La aplicación se verificó en macOS con esta versión.
- Gradle 8.10.2 incluido mediante el Gradle Wrapper.
- JAR estable de Rascal: `rascal-project/rascal-shell-stable.jar`.

No es necesario instalar Gradle globalmente.

### Ejecución en macOS

Con Java 21 instalado, ejecuta desde la raíz del repositorio:

```bash
export JAVA_HOME=$(/usr/libexec/java_home -v 21)
export PATH="$JAVA_HOME/bin:$PATH"
cd rascal-project/kotlin-app
bash gradlew run
```

### Ejecución en Windows

Con Java 21 configurado, ejecuta desde la raíz del repositorio en PowerShell:

```powershell
cd rascal-project/kotlin-app
.\gradlew.bat run
```

### Uso de la interfaz

1. Haz clic en **Buscar** y selecciona un archivo `.ol` de `rascal-project/Pruebas-p3`. También puedes escribir `suma.ol` en la barra.
2. Pulsa **Correr**. Para `suma.ol`, debe aparecer **Parse: OK** y `5` en **Output**.

### Compilación y pruebas

```powershell
cd rascal-project/kotlin-app
.\gradlew.bat test build
```

El proyecto Rascal se compila desde `rascal-project`:

```powershell
cd rascal-project
mvn test
```

## Ejecución directa de Rascal

Desde la raíz del repositorio, ejecuta el módulo para guardar el resultado en `rascal-project/resultado.json`:

```powershell
cd rascal-project
java -jar rascal-shell-stable.jar objectilang::RunnerJson Pruebas-p3/suma.ol resultado.json
```

La aplicación utiliza `objectilang::RunnerJson` fuera del hilo de la interfaz mediante `Dispatchers.IO`. El botón **Correr** permanece deshabilitado mientras hay una ejecución activa.

Desde `rascal-project` en macOS o Linux se puede indicar una ruta de salida opcional:

```bash
java -jar rascal-shell-stable.jar objectilang::RunnerJson Pruebas-p3/genericos.ol /tmp/objectilang.json
```

La aplicación Kotlin usa `VeriLangService.kt` para pedir al runner un archivo JSON temporal.
Espera a que Rascal termine, lee el archivo y muestra el resultado. Los mensajes del
proceso se guardan aparte para poder explicar un fallo de ejecución. En Objectilang
la lista de declaraciones reúne los objetos y métodos definidos en el archivo.
Los campos `parseOk`, `typeCheckOk`, `semanticOk`, `astRepresentation` y
`declarations` siguen disponibles. El JSON también incluye estos campos:

- `phases` indica si la lectura, el análisis sintáctico, la conversión a AST, la
  verificación de tipos y la ejecución terminaron en `ok`, `failed` o `notRun`.
- `ast` contiene los nodos completos con su campo `_constructor`. Se incluye
  desde que se construye, incluso si falla la verificación de tipos.
- `declarationDetails` contiene los campos `kind` y `name` de los objetos y métodos.
- `diagnostics` incluye la fase, el mensaje y la ubicación. Cuando Rascal conoce
  la posición, `location.begin` y `location.end` contienen la línea y columna
  (líneas desde 1, columnas desde 0).

Los resultados de ejemplo están en [valido.json](rascal-project/Pruebas-p3/resultados-json/valido.json)
y [error-sintaxis.json](rascal-project/Pruebas-p3/resultados-json/error-sintaxis.json).
