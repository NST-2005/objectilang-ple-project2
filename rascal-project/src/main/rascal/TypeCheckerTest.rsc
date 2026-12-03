module TypeCheckerTest

import AST;
import CSTtoAST;
import Message;
import Parser;
import String;
import TypeChecker;

private Program programaDe(str fuente) =
    convertirProgramaCST(parseObjectilang(fuente, |memory:///typechecker.ol|));

test bool infiereUnGenericoYResuelveLaVariable() {
    Program programa = programaDe(
        "object Caja[T](val valor: T)
        'method main {
        '    val caja = new Caja(42);
        '    caja.valor
        '}");
    list[Statement] instrucciones = programa.mainMethod.body.statements;
    Statement declaracion = instrucciones[0];
    Expression acceso = instrucciones[1].expr;
    Expression receptor = acceso.receiver;
    TModel modelo = analizarPrograma(programa);
    return getMessages(modelo) == []
        && <receptor.src, declaracion.src> in getUseDef(modelo)
        && getFacts(modelo)[acceso.src] == objectilangType(typeRef("Int", []));
}

test bool informaTiposIncompatiblesEnLaExpresion() {
    Program programa = programaDe("method main { val numero: Int = \"texto\" }");
    Expression valor = programa.mainMethod.body.statements[0].initialValue;
    return any(error(str mensaje, loc sitio) <- getMessages(analizarPrograma(programa)),
        sitio == valor.src,
        contains(mensaje, "tipo incompatible en variable"));
}

test bool unaVariableNoEsVisibleEnSuInicializador() {
    Program programa = programaDe("method main { val a = a; a }");
    Expression inicial = programa.mainMethod.body.statements[0].initialValue;
    return any(error(str mensaje, loc sitio) <- getMessages(analizarPrograma(programa)),
        sitio == inicial.src,
        contains(mensaje, "`a`"));
}

test bool unOverrideUsaSuPropioAmbitoDeVariables() {
    Program programa = programaDe(
        "object Caja
        'Caja.leer = method(): Int
        'method main {
        '    val fuera = 1;
        '    new Caja { override leer(): Int = fuera }
        '}");
    return any(error(str mensaje, _) <- getMessages(analizarPrograma(programa)),
        contains(mensaje, "`fuera`"));
}
