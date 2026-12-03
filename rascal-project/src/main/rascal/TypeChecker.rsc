module TypeChecker

import AST;
import List;
import ParseTree;
import String;
import Message;
import Node;

extend analysis::typepal::TypePal;

data AType = objectilangType(TypeRef reference) | invalidObjectilangType();
data IdRole = variableObjectilang(loc ambito) | objectObjectilang() | genericObjectilang() | primitiveObjectilang();

str prettyRole(variableObjectilang(_)) = "variable";
str prettyRole(objectObjectilang()) = "objeto";
str prettyRole(genericObjectilang()) = "parámetro de tipo";
str prettyRole(primitiveObjectilang()) = "tipo primitivo";

private AType convertirTipo(TypeRef referencia) =
    objectilangType(unsetRec(referencia));

str prettyAType(objectilangType(TypeRef referencia)) = mostrarTipo(referencia);

private str mostrarTipo(typeRef(str nombre, [])) = nombre;
private default str mostrarTipo(typeRef(str nombre, list[TypeRef] args)) =
    "<nombre>[<intercalate(", ", [mostrarTipo(arg) | TypeRef arg <- args])>]";

private bool subtipoObjectilang(AType sub, AType sup, map[str, ObjectDecl] objetos) =
    (objectilangType(TypeRef a) := sub && objectilangType(TypeRef b) := sup)
        ? esSubtipo(a, b, objetos)
        : (sub == invalidObjectilangType() || sup == invalidObjectilangType());

private data Contexto = contexto(Collector collector, Tree(loc, str) ancla,
    map[str, ObjectDecl] objetos, list[MethodAssign] metodos, IdRole variables);

private Tree ocurrencia(loc origen, str texto) =
    appl(prod(lex("ObjectilangAnchor"), [], {}), [char(cp) | int cp <- chars(texto)], src = origen);


private TypeRef tipo(str nombre) = typeRef(nombre, []);
private TypeRef unit() = tipo("Unit");
private TypeRef rango() = tipo("$Range");
private set[str] primitivos = {"Int", "Bool", "Char", "String", "Unit"};

private bool iguales(TypeRef izquierdo, TypeRef derecho) {
    if (typeRef(str nombreIzquierdo, list[TypeRef] argsIzquierdos) := izquierdo
        && typeRef(str nombreDerecho, list[TypeRef] argsDerechos) := derecho) {
        if (nombreIzquierdo != nombreDerecho
            || size(argsIzquierdos) != size(argsDerechos)) {
            return false;
        }
        for (int indice <- [0..size(argsIzquierdos)]) {
            if (!iguales(argsIzquierdos[indice], argsDerechos[indice])) {
                return false;
            }
        }
        return true;
    }
    return false;
}

private bool hereda(
    str sub,
    str sup,
    map[str, ObjectDecl] objetos,
    set[str] visitados
) {
    if (sub == sup) {
        return true;
    }
    if (sub notin objetos || sub in visitados) {
        return false;
    }
    for (str padre <- objetos[sub].parents) {
        if (hereda(padre, sup, objetos, visitados + {sub})) {
            return true;
        }
    }
    return false;
}

public bool esSubtipo(
    TypeRef sub,
    TypeRef sup,
    map[str, ObjectDecl] objetos
) {
    if (iguales(sub, sup)) {
        return true;
    }
    if (typeRef(str nombreSub, list[TypeRef] argsSub) := sub
        && typeRef(str nombreSup, list[TypeRef] argsSup) := sup) {
        if (nombreSub == nombreSup && nombreSub in objetos) {
            ObjectDecl declarado = objetos[nombreSub];
            if (size(argsSub) != size(argsSup)
                || size(argsSub) != size(declarado.typeParams)) {
                return false;
            }
            for (int indice <- [0..size(argsSub)]) {
                Variance varianza = declarado.typeParams[indice].variance;
                if (covariant() := varianza
                    && !esSubtipo(argsSub[indice], argsSup[indice], objetos)) {
                    return false;
                }
                if (contravariant() := varianza
                    && !esSubtipo(argsSup[indice], argsSub[indice], objetos)) {
                    return false;
                }
                if (invariant() := varianza
                    && !iguales(argsSub[indice], argsSup[indice])) {
                    return false;
                }
            }
            return true;
        }
        return hereda(nombreSub, nombreSup, objetos, {});
    }
    return false;
}

private TypeRef sustituir(TypeRef referencia, map[str, TypeRef] sustituciones) {
    if (typeRef(str nombre, list[TypeRef] argumentos) := referencia) {
        if (nombre in sustituciones && size(argumentos) == 0) {
            return sustituciones[nombre];
        }
        return typeRef(nombre, [sustituir(argumento, sustituciones)
            | TypeRef argumento <- argumentos]);
    }
    return referencia;
}

private map[str, TypeRef] argumentosDeTipo(TypeRef referencia, ObjectDecl declarado) =
    (declarado.typeParams[indice].name: referencia.typeArgs[indice]
        | int indice <- [0..min([size(referencia.typeArgs), size(declarado.typeParams)])]);

private map[str, TypeRef] argumentosDelMetodo(
    TypeRef receptor, MethodAssign declarado, map[str, ObjectDecl] objetos
) = receptor.name == declarado.objectName ? argumentosDeTipo(receptor, objetos[receptor.name]) : ();

private map[str, TypeRef] unificar(
    TypeRef formal,
    TypeRef actual,
    set[str] genericos
) {
    map[str, TypeRef] resultado = ();
    if (typeRef(str nombre, list[TypeRef] argumentos) := formal) {
        if (nombre in genericos && size(argumentos) == 0) {
            resultado[nombre] = actual;
            return resultado;
        }
        if (typeRef(str nombreActual, list[TypeRef] argsActual) := actual
            && nombre == nombreActual
            && size(argumentos) == size(argsActual)) {
            for (int indice <- [0..size(argumentos)]) {
                map[str, TypeRef] encontrados = unificar(argumentos[indice], argsActual[indice],
                    genericos);
                for (str nombreEncontrado <- encontrados) {
                    resultado[nombreEncontrado] = encontrados[nombreEncontrado];
                }
            }
        }
    }
    return resultado;
}

private list[ConstructorParam] parametrosConstructor(
    str nombre,
    map[str, ObjectDecl] objetos,
    set[str] visitados
) {
    if (nombre notin objetos || nombre in visitados) return [];
    list[ConstructorParam] resultado = [];
    for (str padre <- objetos[nombre].parents) {
        resultado += parametrosConstructor(padre, objetos, visitados + {nombre});
    }
    return resultado + objetos[nombre].constructorParams;
}

private list[TypeRef] campo(
    TypeRef receptor,
    str nombre,
    map[str, ObjectDecl] objetos,
    set[str] visitados
) {
    if (receptor.name notin objetos || receptor.name in visitados) return [];
    ObjectDecl declarado = objetos[receptor.name];
    map[str, TypeRef] sustituciones = argumentosDeTipo(receptor, declarado);
    for (ConstructorParam parametro <- declarado.constructorParams) {
        if (parametro.name == nombre) {
            return [sustituir(parametro.declaredType, sustituciones)];
        }
    }
    for (str padre <- declarado.parents) {
        list[TypeRef] heredados = campo(tipo(padre), nombre, objetos, visitados + {declarado.name});
        if (heredados != []) return heredados;
    }
    return [];
}

private list[MethodAssign] metodo(
    TypeRef receptor,
    str nombre,
    list[MethodAssign] metodos,
    map[str, ObjectDecl] objetos,
    set[str] visitados
) {
    if (receptor.name notin objetos || receptor.name in visitados) return [];
    ObjectDecl declarado = objetos[receptor.name];
    for (MethodAssign candidato <- metodos) {
        if (candidato.objectName == declarado.name && candidato.methodName == nombre) {
            return [candidato];
        }
    }
    for (str padre <- declarado.parents) {
        list[MethodAssign] heredados = metodo(tipo(padre), nombre, metodos, objetos,
            visitados + {declarado.name});
        if (heredados != []) return heredados;
    }
    return [];
}

private Tree validarTipo(TypeRef referencia, Contexto ctx, bool construccion = false) {
    Tree actual = ctx.ancla(referencia.src, referencia.name);
    set[IdRole] roles = construccion
        ? {objectObjectilang()} : {objectObjectilang(), genericObjectilang(), primitiveObjectilang()};
    ctx.collector.use(actual, roles);
    int cantidad = size(referencia.typeArgs);
    int esperados = referencia.name in ctx.objetos
        ? size(ctx.objetos[referencia.name].typeParams) : 0;
    if (cantidad != esperados && !(construccion && cantidad == 0)) {
        ctx.collector.report(error(actual, "cantidad incorrecta de argumentos genéricos."));
    }
    for (TypeRef argumento <- referencia.typeArgs) validarTipo(argumento, ctx);
    return actual;
}

private void definirGenericos(ObjectDecl objeto, Contexto ctx, bool usarUbicacion) {
    for (TypeParam parametro <- objeto.typeParams) {
        Tree nombre = ctx.ancla(usarUbicacion ? parametro.src : |unknown:///|, parametro.name);
        ctx.collector.define(parametro.name, genericObjectilang(), nombre, defType(convertirTipo(tipo(parametro.name))));
    }
}

private void definirParametros(list[Parameter] parametros, Contexto ctx) {
    for (Parameter parametro <- parametros) {
        validarTipo(parametro.paramType, ctx);
        Tree nombre = ctx.ancla(parametro.src, parametro.name);
        ctx.collector.define(parametro.name, ctx.variables, nombre,
            defType(convertirTipo(parametro.paramType)));
    }
}

private Tree recolectarBloque(Block bloque, Contexto ctx) {
    Tree actual = ctx.ancla(bloque.src, "");
    Collector c = ctx.collector;
    Tree resultado = ctx.ancla(|unknown:///|, "");
    c.fact(resultado, convertirTipo(unit()));
    list[Tree] ambitos = [];
    for (Statement instruccion <- bloque.statements) {
        switch (instruccion) {
            case stmtExp(Expression expresion): resultado = recolectarExpresion(expresion, ctx);
            default: {
                Tree inicial = instruccion has initialValue
                    ? recolectarExpresion(instruccion.initialValue, ctx)
                    : recolectarBloque(instruccion.initialBlock, ctx);
                Tree nombre = ctx.ancla(instruccion.src, instruccion.name);
                c.enterScope(nombre);
                ambitos += [nombre];
                if (instruccion has declaredType) {
                    TypeRef declarado = instruccion.declaredType;
                    validarTipo(declarado, ctx);
                    AType esperado = convertirTipo(declarado);
                    c.requireSubType(inicial, esperado, error(inicial, "tipo incompatible en variable: %t, se esperaba %t.", inicial, esperado));
                    c.define(instruccion.name, ctx.variables, nombre, defType(esperado));
                }
                else {
                    c.define(instruccion.name, ctx.variables, nombre, defType(inicial));
                }
                resultado = ctx.ancla(|unknown:///|, "");
                c.fact(resultado, convertirTipo(unit()));
            }
        }
    }
    // Cada declaración es visible a partir de la siguiente instrucción.
    for (Tree ambito <- reverse(ambitos)) c.leaveScope(ambito);
    c.fact(actual, resultado);
    return actual;
}

private void comprobarFirma(
    MethodAssign declarado, TypeRef receptor, list[Tree] argumentos,
    Contexto ctx, Solver s
) {
    map[str, TypeRef] sustituciones = argumentosDelMetodo(receptor, declarado, ctx.objetos);
    for (int i <- index(argumentos)) {
        AType esperado = convertirTipo(sustituir(declarado.parameters[i].paramType, sustituciones));
        s.requireSubType(argumentos[i], esperado,
            error(argumentos[i], "argumento incompatible: %t, se esperaba %t.", argumentos[i], esperado));
    }
}

private void recolectarLlamada(Tree actual, Expression funcion, list[Expression] args, Contexto ctx) {
    Collector c = ctx.collector;
    list[Tree] argumentos = [recolectarExpresion(arg, ctx) | Expression arg <- args];
    switch (funcion) {
        case identifier("range"): {
            if (size(argumentos) != 2) c.report(error(actual, "range requiere exactamente dos argumentos."));
            for (Tree arg <- argumentos) exigirTipo(arg, "Int", "los argumentos de range deben ser Int.", c);
            c.fact(actual, convertirTipo(rango()));
        }
        case identifier("print"): c.fact(actual, convertirTipo(unit()));
        case identifier("println"): c.fact(actual, convertirTipo(unit()));
        case memberAccess(Expression receptor, str nombre): {
            Tree base = recolectarExpresion(receptor, ctx);
            c.calculate("llamada a método", actual, [base] + argumentos, AType(Solver s) {
                AType tipoBase = s.getType(base);
                if (tipoBase is invalidObjectilangType) return tipoBase;
                TypeRef referencia = tipoBase.reference;
                list[MethodAssign] candidatos = metodo(referencia, nombre, ctx.metodos, ctx.objetos, {});
                if (candidatos == []) return fallo(s, actual, "el objeto no tiene el método <nombre>.");
                MethodAssign declarado = candidatos[0];
                if (size(argumentos) != size(declarado.parameters)) {
                    return fallo(s, actual, "cantidad incorrecta de argumentos.");
                }
                comprobarFirma(declarado, referencia, argumentos, ctx, s);
                return convertirTipo(sustituir(declarado.returnType,
                    argumentosDelMetodo(referencia, declarado, ctx.objetos)));
            });
        }
        default: {
            c.report(error(actual, "solo se pueden invocar métodos de objetos y las funciones predefinidas."));
            c.fact(actual, invalidObjectilangType());
        }
    }
}

private AType fallo(Solver s, Tree actual, str mensaje) {
    s.report(error(actual, mensaje));
    return invalidObjectilangType();
}

private void recolectarConstructor(
    Tree actual, TypeRef referencia, list[Expression] args, list[OverrideDecl] overrides, Contexto ctx
) {
    Collector c = ctx.collector;
    Tree tipoConstruido = validarTipo(referencia, ctx, construccion = true);
    list[Tree] argumentos = [recolectarExpresion(arg, ctx) | Expression arg <- args];
    c.calculate("constructor", actual, [tipoConstruido] + argumentos, AType(Solver s) {
        ObjectDecl declarado = ctx.objetos[referencia.name];
        list[ConstructorParam] parametros = parametrosConstructor(referencia.name, ctx.objetos, {});
        if (size(argumentos) != size(parametros)) return fallo(s, actual, "cantidad incorrecta de argumentos.");
        TypeRef instancia = referencia;
        if (referencia.typeArgs == [] && declarado.typeParams != []) {
            set[str] genericos = {p.name | TypeParam p <- declarado.typeParams};
            map[str, TypeRef] inferidos = ();
            for (int i <- index(argumentos)) {
                AType tipoArg = s.getType(argumentos[i]);
                if (tipoArg is invalidObjectilangType) return tipoArg;
                inferidos += unificar(parametros[i].declaredType, tipoArg.reference, genericos);
            }
            for (str nombre <- genericos, nombre notin inferidos) {
                return fallo(s, actual, "no se pudo inferir el argumento genérico <nombre>.");
            }
            instancia = typeRef(referencia.name, [inferidos[p.name] | TypeParam p <- declarado.typeParams]);
        }
        map[str, TypeRef] sustituciones = argumentosDeTipo(instancia, declarado);
        for (int i <- index(argumentos)) {
            AType esperado = convertirTipo(sustituir(parametros[i].declaredType, sustituciones));
            s.requireSubType(argumentos[i], esperado,
                error(argumentos[i], "argumento incompatible en constructor: %t, se esperaba %t.", argumentos[i], esperado));
        }
        return convertirTipo(instancia);
    });
    for (OverrideDecl reemplazo <- overrides) recolectarOverride(reemplazo, actual, ctx);
}

private void recolectarOverride(OverrideDecl reemplazo, Tree instancia, Contexto ctx) {
    Collector c = ctx.collector;
    Tree actual = ctx.ancla(reemplazo.src, reemplazo.methodName);
    // El override tiene parámetros propios y puede usar los tipos genéricos del contexto.
    Contexto local = ctx[variables = variableObjectilang(actual.src)];
    c.enterScope(actual);
    definirParametros(reemplazo.parameters, local);
    validarTipo(reemplazo.returnType, local);
    c.define("este", local.variables, ctx.ancla(|unknown:///|, "este"), defType(instancia));
    Tree cuerpo = reemplazo has body
        ? recolectarBloque(reemplazo.body, local) : recolectarExpresion(reemplazo.expr, local);
    c.leaveScope(actual);
    AType retorno = convertirTipo(reemplazo.returnType);
    c.requireSubType(cuerpo, retorno, error(cuerpo, "retorno incompatible en override: %t, se esperaba %t.", cuerpo, retorno));
    c.require("firma de override", actual, [instancia], void(Solver s) {
        AType tipoInstancia = s.getType(instancia);
        if (tipoInstancia is invalidObjectilangType) return;
        TypeRef receptor = tipoInstancia.reference;
        list[MethodAssign] candidatos = metodo(receptor, reemplazo.methodName, ctx.metodos, ctx.objetos, {});
        if (candidatos == []) {
            s.report(error(actual, "el objeto no tiene el método <reemplazo.methodName>."));
            return;
        }
        MethodAssign declarado = candidatos[0];
        if (size(reemplazo.parameters) != size(declarado.parameters)) {
            s.report(error(actual, "override con cantidad incorrecta de parámetros."));
            return;
        }
        map[str, TypeRef] sustituciones = argumentosDelMetodo(receptor, declarado, ctx.objetos);
        s.requireSubType(retorno, convertirTipo(sustituir(declarado.returnType, sustituciones)),
            error(actual, "el retorno del override debe ser compatible con el método original."));
        for (int i <- index(reemplazo.parameters)) {
            Parameter parametro = reemplazo.parameters[i];
            s.requireSubType(convertirTipo(sustituir(declarado.parameters[i].paramType, sustituciones)),
                convertirTipo(parametro.paramType),
                error(actual, "el parámetro <parametro.name> del override debe aceptar los argumentos del método original."));
        }
    });
}

private void exigirTipo(Tree actual, str nombre, str mensaje, Collector c) {
    c.requireEqual(actual, convertirTipo(tipo(nombre)), error(actual, "<mensaje> Se encontró %t.", actual));
}

private void recolectarFor(Tree actual, Pattern patron, Expression fuente, Expression cuerpo, Contexto ctx) {
    Collector c = ctx.collector;
    Tree origen = recolectarExpresion(fuente, ctx);
    exigirTipo(origen, "$Range", "la fuente del ciclo debe ser un rango.", c);
    if (patternId(str nombre) := patron) {
        Tree variable = ctx.ancla(patron.src, nombre);
        c.enterScope(variable);
        c.define(nombre, ctx.variables, variable, defType(convertirTipo(tipo("Int"))));
        recolectarExpresion(cuerpo, ctx);
        c.leaveScope(variable);
    }
    else {
        c.report(error(actual, "un rango produce enteros, no tuplas."));
    }
    c.fact(actual, convertirTipo(unit()));
}

private Tree recolectarExpresion(Expression expresion, Contexto ctx) {
    Collector c = ctx.collector;
    Tree actual = ctx.ancla(expresion.src, expresion is identifier ? expresion.name : "");
    switch (expresion) {
        case integerLiteral(_): c.fact(actual, convertirTipo(tipo("Int")));
        case booleanLiteral(_): c.fact(actual, convertirTipo(tipo("Bool")));
        case charLiteral(_): c.fact(actual, convertirTipo(tipo("Char")));
        case stringLiteral(_): c.fact(actual, convertirTipo(tipo("String")));
        case interpolatedStringExp(InterpolatedString texto): {
            for (stringInterpolation(Expression parte) <- texto.parts) recolectarExpresion(parte, ctx);
            c.fact(actual, convertirTipo(tipo("String")));
        }
        case identifier(_): c.use(actual, {ctx.variables});
        case objectCreation(TypeRef referencia, list[Expression] args, list[OverrideDecl] overrides):
            recolectarConstructor(actual, referencia, args, overrides, ctx);
        case callExp(Expression funcion, list[Expression] args): recolectarLlamada(actual, funcion, args, ctx);
        case memberAccess(memberAccess(Expression receptor, "getClass"), "getSimpleName"): {
            Tree base = recolectarExpresion(receptor, ctx);
            c.require("getClass", actual, [base], void(Solver s) {
                if (objectilangType(TypeRef referencia) := s.getType(base), referencia.name notin ctx.objetos) {
                    s.report(error(actual, "getClass requiere un objeto."));
                }
            });
            c.fact(actual, convertirTipo(tipo("String")));
        }
        case memberAccess(Expression receptor, str nombre): {
            Tree base = recolectarExpresion(receptor, ctx);
            c.calculate("acceso a campo", actual, [base], AType(Solver s) {
                AType tipoBase = s.getType(base);
                if (tipoBase is invalidObjectilangType) return tipoBase;
                TypeRef referencia = tipoBase.reference;
                list[TypeRef] campos = campo(referencia, nombre, ctx.objetos, {});
                if (campos == []) return fallo(s, actual, "el objeto no tiene el campo <nombre>.");
                return convertirTipo(campos[0]);
            });
        }
        case ifExp(Expression condicion, Expression verdadero, Expression falso): {
            exigirTipo(recolectarExpresion(condicion, ctx), "Bool", "la condición requiere Bool.", c);
            Tree a = recolectarExpresion(verdadero, ctx);
            Tree b = recolectarExpresion(falso, ctx);
            c.calculate("tipo del condicional", actual, [a, b], AType(Solver s) {
                AType izquierda = s.getType(a);
                AType derecha = s.getType(b);
                if (s.subtype(izquierda, derecha)) return derecha;
                if (s.subtype(derecha, izquierda)) return izquierda;
                return fallo(s, actual, "las ramas del condicional no son compatibles.");
            });
        }
        case forInExp(Pattern patron, Expression fuente, Expression cuerpo):
            recolectarFor(actual, patron, fuente, cuerpo, ctx);
        case forArrowExp(Pattern patron, Expression fuente, Expression cuerpo):
            recolectarFor(actual, patron, fuente, cuerpo, ctx);
        default: recolectarOperador(expresion, actual, ctx);
    }
    return actual;
}

private void recolectarOperador(Expression expresion, Tree actual, Contexto ctx) {
    Collector c = ctx.collector;
    if (expresion is arrowExp || expresion is fatArrowExp) {
        c.report(error(actual, "expresión no soportada."));
        c.fact(actual, invalidObjectilangType());
        return;
    }
    if (expresion has operand) {
        str esperado = expresion is negExp ? "Bool" : "Int";
        exigirTipo(recolectarExpresion(expresion.operand, ctx), esperado, "el operador requiere <esperado>.", c);
        c.fact(actual, convertirTipo(tipo(esperado)));
        return;
    }
    Tree a = recolectarExpresion(expresion.left, ctx);
    Tree b = recolectarExpresion(expresion.right, ctx);
    if (expresion is eqExp || expresion is neExp) {
        c.requireComparable(a, b, error(actual, "los operandos no son comparables: %t y %t.", a, b));
        c.fact(actual, convertirTipo(tipo("Bool")));
        return;
    }
    bool logico = expresion is andExp || expresion is orExp;
    bool compara = expresion is ltExp || expresion is gtExp || expresion is leExp || expresion is geExp;
    str esperado = logico ? "Bool" : "Int";
    for (Tree operando <- [a, b]) exigirTipo(operando, esperado, "el operador requiere <esperado>.", c);
    c.fact(actual, convertirTipo(tipo(logico || compara ? "Bool" : "Int")));
}

public TModel analizarPrograma(Program programa) {
    list[Declaration] declaraciones = programa.beforeMain + programa.afterMain;
    map[str, ObjectDecl] objetos = (objeto.name: objeto |
        declObject(ObjectDecl objeto) <- declaraciones);
    list[MethodAssign] metodos = [metodo | declMethod(MethodAssign metodo) <- declaraciones];
    int siguiente = 0;
    Tree ancla(loc origen, str texto) {
        if (origen != |unknown:///|) return ocurrencia(origen, texto);
        siguiente += 1;
        return ocurrencia(|objectilang-ast:///|(siguiente, 1), texto);
    }
    Tree raiz = ancla(programa.src, "");
    TypePalConfig config = tconfig(isSubType = bool(AType sub, AType sup) {
        return subtipoObjectilang(sub, sup, objetos);
    });
    Collector c = newCollector("Objectilang", raiz, config);
    Contexto ctx = contexto(c, ancla, objetos, metodos, variableObjectilang(raiz.src));
    for (str nombre <- primitivos) {
        c.define(nombre, primitiveObjectilang(), ancla(|unknown:///|, nombre), defType(convertirTipo(tipo(nombre))));
    }
    for (str nombre <- objetos) {
        ObjectDecl objeto = objetos[nombre];
        Tree ubicacion = ancla(objeto.src, nombre);
        c.define(nombre, objectObjectilang(), ubicacion, defType(convertirTipo(tipo(nombre))));
        c.enterScope(ubicacion);
        definirGenericos(objeto, ctx, true);
        for (int i <- index(objeto.parents)) {
            str padre = objeto.parents[i];
            loc origen = i < size(objeto.parentSources) ? objeto.parentSources[i] : |unknown:///|;
            c.use(ancla(origen, padre), {objectObjectilang()});
            if (hereda(padre, nombre, objetos, {})) {
                c.report(error(ubicacion, "la herencia de objetos contiene un ciclo."));
            }
        }
        for (ConstructorParam parametro <- objeto.constructorParams) validarTipo(parametro.declaredType, ctx);
        c.leaveScope(ubicacion);
    }
    for (MethodAssign declarado <- metodos) {
        Tree ubicacion = ancla(declarado.src, declarado.objectName);
        c.use(ancla(declarado.ownerSource, declarado.objectName), {objectObjectilang()});
        c.enterScope(ubicacion);
        if (declarado.objectName in objetos) {
            ObjectDecl objeto = objetos[declarado.objectName];
            definirGenericos(objeto, ctx, false);
            TypeRef receptor = typeRef(objeto.name, [tipo(p.name) | TypeParam p <- objeto.typeParams]);
            c.define("este", ctx.variables, ancla(|unknown:///|, "este"), defType(convertirTipo(receptor)));
        }
        definirParametros(declarado.parameters, ctx);
        validarTipo(declarado.returnType, ctx);
        if (declarado is methodAssign) {
            Tree cuerpo = recolectarBloque(declarado.body, ctx);
            AType retorno = convertirTipo(declarado.returnType);
            c.requireSubType(cuerpo, retorno, error(cuerpo, "retorno incompatible en método: %t, se esperaba %t.", cuerpo, retorno));
        }
        c.leaveScope(ubicacion);
    }
    recolectarBloque(programa.mainMethod.body, ctx);
    return newSolver(raiz, c.run()).run();
}

public void comprobarPrograma(Program programa) {
    list[Message] errores = [mensaje | Message mensaje <- getMessages(analizarPrograma(programa)), mensaje is error];
    if (errores != []) {
        throw "Error de tipos:\n<intercalate("\n", ["<m.at>: <m.msg>" | Message m <- errores])>";
    }
}
