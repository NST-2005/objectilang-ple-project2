module objectilang::RunnerJson

import AST;
import Parser;
import CSTtoAST;
import Generador;
import TypeChecker;
import Message;
import IO;
import Exception;
import ParseTree;
import lang::json::IO;
import util::Eval;
import List;
import String;

private str resultadoValor(value valor) = "<valor>";

private list[str] ejecutar(Program programa) {
        programa = bottom-up visit (programa) {
        case callExp(identifier("print"), list[Expression] args)
            => callExp(identifier("objlCapturar"), args)
        case callExp(identifier("println"), list[Expression] args)
            => callExp(identifier("objlCapturarLinea"), args)
    };
    if (program(list[Declaration] antes,
               mainMethod(block(list[Statement] instrucciones)),
               list[Declaration] despues) := programa) {

    RascalRuntime entorno = createRascalRuntime();
    entorno.eval(#value, "import IO;");
    entorno.eval(#value, "import Node;");
    entorno.eval(#value, "import String;");

    entorno.eval(#value, "list[str] objlSalida = [];");
    entorno.eval(#value,
        "void objlCapturar(list[value] argumentos) {
            '    objlSalida += [\"\<valor\>\" | value valor \<- argumentos];
                '}");
    entorno.eval(#value,
        "void objlCapturarLinea(list[value] argumentos) {
        '    objlCapturar(argumentos);
        '}");

    list[Declaration] declaraciones = antes + despues;
    map[str, ObjectDecl] objetos = (objeto.name: objeto |
        Declaration declaracion <- declaraciones, declObject(ObjectDecl objeto) := declaracion);
    map[str, str] familias = familiasVariantes(programa, objetos);

    for (str nombre <- familias, familias[nombre] == nombre) {
        entorno.eval(#value, "data <nombre>(list[tuple[str, value]] _objlOverrides = []);");
    }
    for (str nombre <- familias, familias[nombre] != nombre) {
        entorno.eval(#value, "alias <nombre> = <familias[nombre]>;");
    }
    for (Declaration declaracion <- declaraciones) {
        if (declObject(ObjectDecl objeto) := declaracion) {
            entorno.eval(#value, generarObjeto(objeto, objetos, familias));
        }
    }

    list[MethodAssign] metodos = [
        metodo | Declaration declaracion <- declaraciones,
        declMethod(MethodAssign metodo) := declaracion
    ];
    for (str nombre <- objetos, MethodAssign metodo <- metodosDeObjeto(nombre, objetos, metodos)) {
        entorno.eval(#value, generarMetodoEnObjeto(metodo, objetos[nombre], objetos, familias));
    }
    entorno.eval(#value,
        "int objlPotencia(int base, int exponente) {
        '    if (exponente \< 0) throw \"La potencia entera requiere un exponente no negativo.\";
        '    if (exponente == 0) return 1;
        '    int mitad = objlPotencia(base, exponente / 2);
        '    int cuadrado = mitad * mitad;
        '    return exponente % 2 == 0 ? cuadrado : base * cuadrado;
        '}");

    list[str] resultadoFinal = [];
    int cantidad = size(instrucciones);
    for (int indice <- [0..cantidad]) {
        Statement instruccion = instrucciones[indice];
        if (stmtExp(Expression expresion) := instruccion) {
            Result[value] resultado = entorno.eval(#value, generarExpresion(expresion) + ";");
            if (indice == cantidad - 1, result(value valor) := resultado) {
                resultadoFinal = [resultadoValor(valor)];
            }
        } else {
            entorno.eval(#value, generarDeclaracion(instruccion));
        }
    }
    if (result(list[str] mensajes) := entorno.eval(#list[str], "objlSalida;")) {
        return mensajes + resultadoFinal;
    }
    return resultadoFinal;
    }
    return ["La ejecución de objetos y métodos no pudo iniciar."];
}

private map[str, str] describir(declObject(ObjectDecl objeto)) =
    ("kind": "object", "name": objeto.name);

private map[str, str] describir(declMethod(MethodAssign metodo)) =
    ("kind": "method", "name": "<metodo.objectName>.<metodo.methodName>");

private loc archivoDe(str ruta) {
    if (startsWith(ruta, "/")) return |file:///| + ruta;
    if (/^[A-Za-z]:/ := ruta || startsWith(ruta, "\\\\")) {
        return |file:///| + replaceAll(ruta, "\\", "/");
    }
    return |cwd:///| + ruta;
}

private map[str, value] diagnostico(str fase, str mensaje, loc sitio) =
    ("phase": fase, "message": mensaje, "location": sitio);

private map[str, value] procesar(list[str] args) {
    map[str, str] fases = (
        "read": "notRun", "parse": "notRun", "ast": "notRun",
        "typeCheck": "notRun", "execution": "notRun"
    );
    map[str, value] datos = (
        "success": false, "module": "Objectilang", "parseOk": false,
        "typeCheckOk": false, "semanticOk": false, "typeErrors": [],
        "semanticErrors": [], "output": [], "error": "", "codigoFormateado": "",
        "resumen": "", "astRepresentation": "", "declarations": [],
        "declarationDetails": [], "diagnostics": [], "phases": fases
    );

    map[str, value] fallo(str fase, str mensaje, list[map[str, value]] errores) {
        fases[fase] = "failed";
        return datos + ("error": mensaje, "diagnostics": errores, "phases": fases);
    }

    if (isEmpty(args)) {
        return fallo("read", "No se recibió la ruta del archivo .ol.", []);
    }

    loc archivo = archivoDe(args[0]);
    str fuente;
    try {
        fuente = readFile(archivo);
        fases["read"] = "ok";
    }
    catch e: {
        str mensaje = "No se pudo leer el archivo: <e>";
        return fallo("read", mensaje, [diagnostico("read", mensaje, archivo)]);
    }

    Tree arbol;
    try {
        arbol = parseObjectilang(fuente, archivo);
        fases["parse"] = "ok";
        datos["parseOk"] = true;
    }
    catch ParseError(loc sitio): {
        str mensaje = "Error de parsing: <ParseError(sitio)>";
        return fallo("parse", mensaje, [diagnostico("parse", mensaje, sitio)]);
    }
    catch e: {
        str mensaje = "Error de parsing: <e>";
        return fallo("parse", mensaje, [diagnostico("parse", mensaje, archivo)]);
    }

    Program programa;
    try {
        programa = convertirProgramaCST(arbol);
        fases["ast"] = "ok";
    }
    catch e: {
        str mensaje = "Error al construir el AST: <e>";
        return fallo("ast", mensaje, [diagnostico("ast", mensaje, archivo)]);
    }

    list[map[str, str]] declaraciones =
        [describir(d) | Declaration d <- programa.beforeMain + programa.afterMain];
    datos += (
        "ast": programa, "astRepresentation": "<programa>",
        "declarationDetails": declaraciones,
        "declarations": ["<d["kind"]> <d["name"]>" | map[str, str] d <- declaraciones]
    );

    list[map[str, value]] erroresTipo;
    try {
        TModel modelo = analizarPrograma(programa);
        erroresTipo = [
            diagnostico("typeCheck", mensaje, sitio)
            | Message::error(str mensaje, loc sitio) <- getMessages(modelo)
        ];
    }
    catch e: {
        str mensaje = "Error al verificar los tipos: <e>";
        return fallo("typeCheck", mensaje, [diagnostico("typeCheck", mensaje, archivo)]);
    }

    if (erroresTipo != []) {
        datos["typeErrors"] = [d["message"] | map[str, value] d <- erroresTipo];
        return fallo("typeCheck", "El programa contiene errores de tipos.", erroresTipo);
    }
    fases["typeCheck"] = "ok";
    datos += ("typeCheckOk": true, "semanticOk": true);

    try {
        datos["output"] = ejecutar(programa);
        fases["execution"] = "ok";
    }
    catch e: {
        str mensaje = "Error en ejecución: <e>";
        return fallo("execution", mensaje, [diagnostico("execution", mensaje, archivo)]);
    }
    return datos + ("success": true, "phases": fases);
}

void main(list[str] args) {
    map[str, value] datos = procesar(args);
    str texto = asJSON(datos, explicitConstructorNames = true, unpackedLocations = true,
        fileLocationsAsPathOnly = false);
    if (size(args) > 1) {
        if (!endsWith(args[1], ".json")) throw "Indica un archivo de salida con extensión .json.";
        writeFile(archivoDe(args[1]), texto);
    }
    println(texto);
}
