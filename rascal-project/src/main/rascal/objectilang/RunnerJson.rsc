module objectilang::RunnerJson

import AST;
import Parser;
import CSTtoAST;
import Generador;
import TypeChecker;
import Message;
import IO;
import util::Eval;
import List;
import String;

str esc(str texto) =
    replaceAll(replaceAll(replaceAll(replaceAll(
        texto, "\\", "\\\\"), "\"", "\\\""), "\n", "\\n"), "\t", "\\t");

str jsonArr(list[str] elementos) =
    "[<intercalate(", ", [ "\"<esc(elemento)>\"" | str elemento <- elementos ])>]";

str jsonResult(
    bool success,
    str modulo,
    bool parseOk,
    bool typeCheckOk,
    bool semanticOk,
    list[str] typeErrors,
    list[str] semanticErrors,
    list[str] output,
    str error,
    str codigoFormateado,
    str resumen,
    str astRepresentation,
    list[str] declarations
) =
    "{\"success\":<success>,"
    + "\"module\":\"<esc(modulo)>\","
    + "\"parseOk\":<parseOk>,"
    + "\"typeCheckOk\":<typeCheckOk>,"
    + "\"semanticOk\":<semanticOk>,"
    + "\"typeErrors\":<jsonArr(typeErrors)>,"
    + "\"semanticErrors\":<jsonArr(semanticErrors)>,"
    + "\"output\":<jsonArr(output)>,"
    + "\"error\":\"<esc(error)>\","
    + "\"codigoFormateado\":\"<esc(codigoFormateado)>\","
    + "\"resumen\":\"<esc(resumen)>\","
    + "\"astRepresentation\":\"<esc(astRepresentation)>\","
    + "\"declarations\":<jsonArr(declarations)>}";

private str resultadoValor(value valor) = "<valor>";

private list[str] ejecutar(Program programa) {
    if (program(list[Declaration] antes,
               mainMethod(block(list[Statement] instrucciones)),
               list[Declaration] despues) := programa) {

    RascalRuntime entorno = createRascalRuntime();
    entorno.eval(#value, "import IO;");
    entorno.eval(#value, "import Node;");
    entorno.eval(#value, "import String;");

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

    list[str] salida = [];
    int cantidad = size(instrucciones);
    for (int indice <- [0..cantidad]) {
        Statement instruccion = instrucciones[indice];
        if (stmtExp(callExp(identifier("print"), list[Expression] argumentos)) := instruccion) {
            for (Expression argumento <- argumentos) {
                Result[value] resultado = entorno.eval(#value, generarExpresion(argumento) + ";");
                if (result(value valor) := resultado) salida += resultadoValor(valor);
            }
        } else if (stmtExp(callExp(identifier("println"), list[Expression] argumentos)) := instruccion) {
            for (Expression argumento <- argumentos) {
                Result[value] resultado = entorno.eval(#value, generarExpresion(argumento) + ";");
                if (result(value valor) := resultado) salida += resultadoValor(valor);
            }
        } else if (stmtExp(Expression expresion) := instruccion) {
            Result[value] resultado = entorno.eval(#value, generarExpresion(expresion) + ";");
            if (indice == cantidad - 1, result(value valor) := resultado) {
                salida += resultadoValor(valor);
            }
        } else {
            entorno.eval(#value, generarDeclaracion(instruccion));
        }
    }
    return salida;
    }
    return ["La ejecución de objetos y métodos no pudo iniciar."];
}

list[str] declaracionesDe(Program programa) =
    [
        "object <objeto.name>"
        | declObject(ObjectDecl objeto) <- programa.beforeMain + programa.afterMain
    ]
    + [
        "method <metodo.objectName>.<metodo.methodName>"
        | declMethod(MethodAssign metodo) <- programa.beforeMain + programa.afterMain
    ];

void main(list[str] args) {
    if (isEmpty(args)) {
        println(jsonResult(false, "Objectilang", false, false, false, [],
            [], [], "No se recibió la ruta del archivo .ol.", "", "", "", []));
        return;
    }

    loc archivo;
    if (startsWith(args[0], "/")) {
        archivo = |file:///| + args[0];
    } else if (contains(args[0], ":")) {
        archivo = |file:///| + replaceAll(args[0], "\\\\", "/");
    } else {
        archivo = |cwd:///| + args[0];
    }

    str fuente;
    try {
        fuente = readFile(archivo);
    } catch e: {
        println(jsonResult(false, "Objectilang", false, false, false, [],
            [], [], "No se pudo leer el archivo: <e>", "", "", "", []));
        return;
    }

    Program programa;
    try {
        programa = convertirProgramaCST(parseObjectilang(fuente, archivo));
    } catch e: {
        println(jsonResult(false, "Objectilang", false, false, false, [],
            [], [], "Error de parsing: <e>", "", "", "", []));
        return;
    }

    TModel modelo = analizarPrograma(programa);
    list[str] erroresTipo = [
        mensaje
        | error(str mensaje, loc _) <- getMessages(modelo)
    ];
    if (erroresTipo != []) {
        println(jsonResult(false, "Objectilang", true, false, false,
            erroresTipo, [], [], "El programa contiene errores de tipos.", "", "", "", []));
        return;
    }

    list[str] salida;
    try {
        salida = ejecutar(programa);
    } catch str mensaje: {
        println(jsonResult(false, "Objectilang", true, true, true,
            [], [], [], "Error en ejecución: <mensaje>", "", "", "", []));
        return;
    } catch e: {
        println(jsonResult(false, "Objectilang", true, true, true,
            [], [], [], "Error en ejecución: <e>", "", "", "", []));
        return;
    }

    println(jsonResult(true, "Objectilang", true, true, true,
        [], [], salida, "", "", "", "<programa>", declaracionesDe(programa)));
}
