# Objectilang PLE Project 2

Proyecto Objectilang desarrollado por Natalia Salazar Tena y Juan Diego Montañez.

## Aplicacion Kotlin

La interfaz grafica se encuentra en `rascal-project/kotlin-app`.

### Requisitos

- Java 11 o superior. Java 17 recomendado.
- Gradle incluido mediante el wrapper del proyecto.
- JAR estable de Rascal: `rascal-project/rascal-shell-stable.jar`.

No es necesario instalar Gradle globalmente.

### Ejecucion

Desde la raiz del repositorio:

```powershell
cd rascal-project/kotlin-app
.\gradlew.bat run
```

1. Pulse **Buscar** y seleccione un archivo `.ol`.
2. Pulse **Correr**.
3. La interfaz mostrara el estado de parsing, tipos y semantica, el AST, las declaraciones y la salida.

### Compilacion y pruebas

```powershell
cd rascal-project/kotlin-app
.\gradlew.bat test build
```

El proyecto Rascal se compila desde `rascal-project`:

```powershell
cd rascal-project
mvn test
```

## Ejecucion directa de Rascal

El modulo JSON se puede ejecutar directamente:

```powershell
cd rascal-project
java "-Dfile.encoding=UTF-8" "-Drascal.projectPath=<ruta>/src/main/rascal" -jar rascal-shell-stable.jar objectilang::RunnerJson "<ruta>/Pruebas-p3/suma.ol"
```

La aplicacion utiliza `objectilang::RunnerJson` fuera del hilo de la interfaz mediante `Dispatchers.IO`. El boton **Correr** permanece deshabilitado mientras hay una ejecucion activa.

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
