object Caja

Caja.mostrar = method(): Int {
    println("desde el metodo")
    7
}

method main {
    val caja = new Caja;
    println("desde main");
        val numero = {
        println("desde el bloque")
        42
    };
    val resultado = caja.mostrar()
}

