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
